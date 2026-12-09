"""Puck: single-instance Seerr approval bot."""
import asyncio
import logging
import os
import re
import sqlite3
from pathlib import Path

import aiohttp
import discord

LOG = logging.getLogger("puck")
MENTIONS = discord.AllowedMentions.none()
PENDING = 1
STATUS = {1: "Pending approval", 2: "Approved", 3: "Declined"}


def positive_id(value):
    if not re.fullmatch(r"[1-9][0-9]{0,19}", str(value)):
        raise ValueError("Invalid numeric ID")
    return int(value)


def authorized(user_id, guild_id, channel_id, admins, guild, channel):
    return user_id in admins and guild_id == guild and channel_id == channel


def decision_allowed(enabled, status, action):
    return enabled and status == PENDING and action in ("approve", "decline")


class Store:
    def __init__(self, path):
        self.db = sqlite3.connect(path)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.execute("""CREATE TABLE IF NOT EXISTS requests (
            id INTEGER PRIMARY KEY, message_id TEXT, status INTEGER,
            actor TEXT, created TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)""")
        self.db.commit()

    def rows(self):
        return self.db.execute(
            "SELECT id,message_id,status,actor FROM requests"
        ).fetchall()

    def reserve(self, rid):
        with self.db:
            return self.db.execute(
                "INSERT OR IGNORE INTO requests(id,status) VALUES (?,1)", (rid,)
            ).rowcount == 1

    def update(self, rid, message_id, status, actor=None):
        with self.db:
            self.db.execute(
                "UPDATE requests SET message_id=?,status=?,actor=? WHERE id=?",
                (str(message_id) if message_id else None, status, actor, rid),
            )


class SeerrError(Exception):
    def __init__(self, status):
        self.status = status
        super().__init__(f"Seerr HTTP {status}")


class Seerr:
    def __init__(self, session, url):
        self.session = session
        self.url = url.rstrip("/") + "/api/v1"

    async def call(self, method, path, **kwargs):
        async with self.session.request(
            method, self.url + path, allow_redirects=False, **kwargs
        ) as response:
            if response.status != 200 and response.status != 201:
                raise SeerrError(response.status)
            return await response.json()

    async def pending(self):
        result = {}
        for skip in range(0, 10000, 50):
            page = await self.call("GET", "/request",
                                   params={"filter": "pending", "take": 50, "skip": skip})
            entries = page["results"]
            for req in entries:
                if req["status"] == PENDING:
                    result[positive_id(req["id"])] = req
            if len(entries) < 50:
                return result
        raise RuntimeError("Pending pagination exceeded safety limit")

    async def get(self, rid):
        return await self.call("GET", f"/request/{rid}")

    async def decide(self, rid, action):
        if action not in ("approve", "decline"):
            raise ValueError("Invalid action")
        return await self.call("POST", f"/request/{rid}/{action}")

    async def details(self, req):
        media = req.get("media") or {}
        kind = media.get("mediaType") or req.get("type")
        tmdb = media.get("tmdbId")
        if kind in ("movie", "tv") and tmdb:
            return await self.call("GET", f"/{kind}/{positive_id(tmdb)}")
        return {}


class ApprovalView(discord.ui.View):
    def __init__(self, bot, rid, enabled):
        super().__init__(timeout=None)
        for action, label, style in (
            ("approve", "Approve", discord.ButtonStyle.success),
            ("decline", "Reject", discord.ButtonStyle.danger),
        ):
            button = discord.ui.Button(label=label, style=style,
                                       custom_id=f"puck:{rid}:{action}", disabled=not enabled)
            async def callback(interaction, action=action):
                await bot.handle(interaction, rid, action)
            button.callback = callback
            self.add_item(button)


class Puck(discord.Client):
    def __init__(self):
        super().__init__(intents=discord.Intents.guilds(), allowed_mentions=MENTIONS)
        self.guild_id = positive_id(os.environ["DISCORD_GUILD_ID"])
        self.channel_id = positive_id(os.environ["DISCORD_REQUEST_CHANNEL_ID"])
        self.admins = {positive_id(v.strip()) for v in os.environ["DISCORD_ADMIN_USER_IDS"].split(",")}
        self.enabled = os.getenv("PUCK_ENABLE_ACTIONS", "false").lower() == "true"
        self.interval = int(os.getenv("POLL_INTERVAL", "30"))
        if not 15 <= self.interval <= 3600:
            raise ValueError("POLL_INTERVAL must be 15–3600 seconds")
        self.public = os.getenv("SEERR_PUBLIC_URL", "").rstrip("/")
        self.store = Store("/data/puck.sqlite3")
        self.lock = asyncio.Lock()
        self.worker = None

    async def setup_hook(self):
        self.session = aiohttp.ClientSession(
            headers={"X-Api-Key": os.environ["SEERR_API_KEY"]},
            timeout=aiohttp.ClientTimeout(total=20),
        )
        self.seerr = Seerr(self.session, os.environ["SEERR_URL"])
        for rid, message_id, status, _ in self.store.rows():
            if message_id and status == PENDING:
                self.add_view(ApprovalView(self, rid, self.enabled), message_id=int(message_id))
        self.worker = asyncio.create_task(self.poll())

    async def close(self):
        if self.worker:
            self.worker.cancel()
            await asyncio.gather(self.worker, return_exceptions=True)
        if hasattr(self, "session"):
            await self.session.close()
        self.store.db.close()
        await super().close()

    async def channel(self):
        channel = self.get_channel(self.channel_id) or await self.fetch_channel(self.channel_id)
        if not isinstance(channel, discord.TextChannel) or channel.guild.id != self.guild_id:
            raise RuntimeError("Configured request channel is not in configured server")
        return channel

    async def embed(self, req, actor=None):
        media = req.get("media") or {}
        kind = media.get("mediaType") or req.get("type")
        tmdb = media.get("tmdbId")
        try:
            detail = await self.seerr.details(req)
        except Exception:
            detail = {}
        title = detail.get("title") or detail.get("name") or f"Media request #{req['id']}"
        requester = req.get("requestedBy") or {}
        name = requester.get("displayName") or requester.get("username") or "Unknown"
        status = STATUS.get(req["status"], "No longer pending")
        color = {1: 0xE6AE42, 2: 0x248046, 3: 0xDA373C}.get(req["status"], 0x64748B)
        e = discord.Embed(title=str(title)[:256], color=color)
        e.add_field(name="Requested by", value=str(name)[:1024])
        e.add_field(name="Status", value=status)
        e.add_field(name="Quality", value="4K" if req.get("is4k") else "Standard")
        seasons = req.get("seasons") or []
        if seasons:
            e.add_field(name="Seasons", value=", ".join(str(s.get("seasonNumber", "?")) for s in seasons)[:1024])
        if actor:
            e.add_field(name="Handled by", value=str(actor)[:1024])
        if req["status"] == PENDING and not self.enabled:
            e.description = "Preview mode: approvals disabled."
        poster = detail.get("posterPath")
        if isinstance(poster, str) and poster.startswith("/") and not poster.startswith("//"):
            e.set_thumbnail(url="https://image.tmdb.org/t/p/w342" + poster)
        if self.public.startswith("https://") and kind in ("movie", "tv") and tmdb:
            e.url = f"{self.public}/{kind}/{positive_id(tmdb)}"
        e.set_footer(text=f"Puck request #{req['id']}")
        return e

    async def render(self, channel, message_id, req, actor=None):
        message = await channel.fetch_message(int(message_id))
        if message.author.id != self.user.id:
            raise RuntimeError("Stored message does not belong to Puck")
        view = ApprovalView(self, int(req["id"]), self.enabled) if req["status"] == PENDING else None
        await message.edit(embed=await self.embed(req, actor), view=view, allowed_mentions=MENTIONS)

    async def recover(self, channel, rid):
        # A reservation without a message ID may indicate an interrupted send.
        # Never blindly repost: recover only an exact marker from our own message.
        async for message in channel.history(limit=500):
            if message.author.id == self.user.id and any(
                e.footer.text == f"Puck request #{rid}" for e in message.embeds
            ):
                return message
        LOG.warning("Request %s has unresolved delivery reservation; see README", rid)
        return None

    async def reconcile(self):
        channel = await self.channel()
        pending = await self.seerr.pending()
        rows = {r[0]: r for r in self.store.rows()}
        for rid, req in pending.items():
            if rid not in rows:
                if not self.store.reserve(rid):
                    continue
                message = await channel.send(
                    embed=await self.embed(req), view=ApprovalView(self, rid, self.enabled),
                    allowed_mentions=MENTIONS,
                )
                self.store.update(rid, message.id, PENDING)
            else:
                _, mid, status, actor = rows[rid]
                if not mid:
                    message = await self.recover(channel, rid)
                    if message:
                        self.store.update(rid, message.id, PENDING)
                        await self.render(channel, message.id, req)
                elif status != PENDING:
                    await self.render(channel, mid, req)
                    self.store.update(rid, mid, PENDING)
                else:
                    # Also refresh preview/action mode after a configuration change.
                    try:
                        message = await channel.fetch_message(int(mid))
                        buttons = [child for row in message.components for child in row.children]
                        if len(buttons) != 2 or any(b.disabled == self.enabled for b in buttons):
                            await self.render(channel, mid, req, actor)
                    except discord.NotFound:
                        LOG.warning("Request %s message missing; not automatically reposting", rid)
        for rid, mid, status, actor in rows.values():
            if rid in pending or status != PENDING or not mid:
                continue
            try:
                req = await self.seerr.get(rid)
            except SeerrError as exc:
                if exc.status != 404:
                    raise
                req = {"id": rid, "status": 0}
            if req["status"] == PENDING:
                continue
            try:
                await self.render(channel, mid, req, actor)
            except discord.NotFound:
                pass
            self.store.update(rid, mid, req["status"], actor)

    async def poll(self):
        await self.wait_until_ready()
        while not self.is_closed():
            try:
                if self.is_ready():
                    async with self.lock:
                        await self.reconcile()
                    Path("/tmp/puck-ready").touch()
            except Exception as exc:
                LOG.warning("Reconciliation failed (%s); will retry", type(exc).__name__)
            await asyncio.sleep(self.interval)

    async def handle(self, interaction, rid, action):
        if not authorized(interaction.user.id, interaction.guild_id, interaction.channel_id,
                          self.admins, self.guild_id, self.channel_id):
            await interaction.response.send_message("You are not authorized.", ephemeral=True)
            return
        await interaction.response.defer(ephemeral=True, thinking=True)
        async with self.lock:
            try:
                row = next((r for r in self.store.rows() if r[0] == rid), None)
                if not row or not interaction.message or row[1] != str(interaction.message.id):
                    await interaction.followup.send("Unknown request message.", ephemeral=True)
                    return
                req = await self.seerr.get(rid)
                if not decision_allowed(self.enabled, req["status"], action):
                    await interaction.followup.send("Request is no longer pending or actions are disabled.", ephemeral=True)
                    return
                # Never automatically retry a mutating request after an uncertain response.
                await self.seerr.decide(rid, action)
                req = await self.seerr.get(rid)
                expected = 2 if action == "approve" else 3
                if req["status"] != expected:
                    raise RuntimeError("Decision status not confirmed")
                actor = str(interaction.user.id)
                await self.render(await self.channel(), row[1], req, actor)
                self.store.update(rid, row[1], req["status"], actor)
                await interaction.followup.send(f"Request #{rid}: {STATUS[expected]}.", ephemeral=True)
            except Exception as exc:
                LOG.warning("Decision for request %s not fully confirmed (%s)", rid, type(exc).__name__)
                await interaction.followup.send(
                    "Could not confirm the update. Check Seerr before trying again; Puck will reconcile.",
                    ephemeral=True,
                )


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
    Puck().run(os.environ["DISCORD_TOKEN"], log_handler=None)
