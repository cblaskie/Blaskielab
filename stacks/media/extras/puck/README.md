# Puck

Private Discord bot for Seerr request approval. Polls the Seerr API and posts one interactive card per pending request in the configured Discord channel. The initial release supports Seerr only; Maintainerr is a future integration.

## Deploy with Komodo

- Merge the PR after reviewing validation and build results.
- Create the host directory on Unraid: `install -d -o 99 -g 100 -m 0750 /mnt/user/appdata/puck`
- Create a Git-backed stack named puck using this repository and Compose path `stacks/media/extras/puck/docker-compose.yaml`. Enable local image builds. The existing external media_net network provides access to Seerr and must have outbound internet access for Discord.
- Set the following in the stack Environment section (replace placeholders with real values; do not commit them):

```dotenv
TZ=America/New_York
DISCORD_TOKEN=
DISCORD_GUILD_ID=
DISCORD_REQUEST_CHANNEL_ID=
DISCORD_ADMIN_USER_IDS=
SEERR_URL=http://seerr:5055
SEERR_API_KEY=
SEERR_PUBLIC_URL=https://requests.theblaskies.com
POLL_INTERVAL=30
PUCK_ENABLE_ACTIONS=false
```

Use comma-separated Discord user IDs for the approval allowlist. Use the Puck bot token, not Oberon's token. Seerr URL is the base URL, without /api/v1. The bot needs View Channel, Send Messages, Embed Links and Read Message History in the target channel; no administrator or privileged intents are needed. No slash commands are registered in this release.

## Rollout

1. Deploy one instance only. Check container health and logs. Preview mode posts pending requests with disabled buttons; it cannot approve or decline requests.
2. Compare the posted requests with the Seerr UI. Check a container restart does not create duplicate cards.
3. Set PUCK_ENABLE_ACTIONS=true and redeploy. Test with one deliberately submitted pending request and confirm the outcome in Seerr. Check unauthorized users cannot act.
4. Test a request declined or approved in the web UI and confirm the card updates. Do not disable existing webhooks until the new workflow is verified. Existing Seerr webhook notifications may duplicate Puck cards during rollout.

Puck checks the configured guild, channel, user allowlist, stored message ID and fresh Seerr request status before writing. It serializes decisions and polling within a single process, and verifies status after writing. It cannot guarantee an atomic decision if an external Seerr user acts concurrently. Do not operate multiple replicas. No exposed ports or MCP/Traefik changes are needed.

## Recovery and limitations

The SQLite database under /data tracks requests and Discord message IDs. Back up the volume with the container stopped, including SQLite WAL files if present. Never wipe the database as part of a normal redeploy. Puck reserves a request before sending its card. If interrupted, it searches the latest 500 messages for its own exact request marker, and does not blindly repost if none is found. A missing or unresolved card requires operator review; after stopping Puck, confirming no existing Puck message and verifying the request is still pending, the operator may remove that request's row from the database and restart. Do not remove rows for other requests. Puck will not automatically repost manually deleted cards.

Health indicates recent successful reconciliation, not guaranteed future availability or successful write permissions. If an API mutation times out, Puck does not automatically repeat the POST. Check Seerr before taking another action. Existing messages are reconciled on subsequent polls. Seerr's native webhook remains independent.

To roll back, stop Puck; existing notifications and Seerr UI remain available. Any already-approved or declined requests remain changed in Seerr.

## Validation

Run `bash scripts/validate-compose.sh` at the repository root. Build with `docker build stacks/media/extras/puck` to execute the included unit tests. Live Discord and Seerr integration tests require an operator-controlled deployment and are not part of Compose validation.
