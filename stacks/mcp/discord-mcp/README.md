# Discord MCP

Deploy this standalone Compose stack in Komodo using `stacks/mcp/discord-mcp/docker-compose.yaml`. The upstream [pydiscord-mcp-server](https://github.com/elmokulc/pydiscord-mcp-server) build context is pinned to commit `9111f13916f072310806488631aec65ee1e3ff7c`. The upstream image runs as non-root and includes a readiness health check.

## Discord setup

1. Create a dedicated bot application at https://discord.com/developers/applications.
2. Invite it to the intended guild using the bot scope. Start with View Channels and Read Message History. For channel/category setup add Manage Channels; for role setup add Manage Roles (only below the bot's highest role); for webhook creation add Manage Webhooks. Add Send Messages and Embed Links as needed. Do not grant Administrator.
3. Enable developer mode in Discord and copy the server ID.
4. In Komodo, set DISCORD_TOKEN (secret) and DISCORD_GUILD_ID. The same guild ID is enforced as the allowlist. Never commit the token.
5. Deploy with build enabled. Check container health and logs, without publishing secrets.

## Agent Gateway

Internal Streamable HTTP endpoint: `http://discord-mcp:8085/mcp`. No published ports or Traefik router. Configure a separate target named discord-mcp and restrict it to explicitly authorized principals. Do not add it to a general MCP access allowlist without an explicit authorization policy. Start with an explicit read-tool allowlist; enable administrative tools only for the authorized administrator. Proposed scopes: discord:read and discord:control. Verify tool discovery with list_guilds after gateway configuration. Preserve existing gateway targets and authentication. Gateway configuration is not changed by this stack.

Upstream provides no MCP authentication. Other containers on proxy_net can reach this endpoint directly, bypassing gateway OAuth; treat that network as trusted or move this backend and the gateway onto a dedicated network before granting powerful Discord permissions. No DMs or privileged intents are enabled by default.

Readiness test on the Docker host:
```sh
docker exec discord-mcp python -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8085/health/ready', timeout=3).read().decode())"
```

This stack is for Discord server administration, not automated Seerr/Maintainerr approval button handling. That requires a separate persistent bot workflow.
