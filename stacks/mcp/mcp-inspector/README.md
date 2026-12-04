# MCP Inspector

Temporary MCP diagnostic UI alongside Agent Gateway, managed as a separate Komodo stack so stopping it does not interrupt the gateway.

## Deployment

- Stack directory: `stacks/mcp/mcp-inspector`; Compose file: `docker-compose.yaml`.
- Set `MCP_INSPECTOR_DOMAIN=inspector.theblaskies.com` in Komodo (also the default).
- Use private DNS pointing to Traefik (LAN/Tailscale); do not publish a public DNS record or deliberately expose this debugging service to the internet.
- Confirm the existing `pocketid-auth@file` middleware is loaded and restrict its portal to trusted administrators before deploying. If the shared portal allows family/non-admin users, configure a dedicated admin-only ForwardAuth portal/middleware first; do not weaken authentication.
- Deploy and verify from a logged-out browser that the root, /api/config and /oauth/callback require authentication. Then sign in and test the UI. No host ports are published.
- The image generates its own API token; no additional Komodo secret is needed. Do not disable native auth or share startup logs. The UI delivers its token to authorized browsers, so it is not a substitute for ForwardAuth. Other containers on proxy_net can reach the service directly; only trusted containers should share that network. Stop Inspector when not in use.

## MCP tests

Use Streamable HTTP, starting with tools/list (no write calls).

| Target | URL | Authentication |
| --- | --- | --- |
| Agent Gateway | https://agentgateway.theblaskies.com/mcp | Pocket ID OAuth |
| Onshape direct | https://fs-mcp.labs.onshape.app/mcp | Onshape OAuth |
| UniFi direct | http://unifi-mcp:3000/mcp | Existing UniFi bearer token |

For a pre-registered OAuth client, register `https://inspector.theblaskies.com/oauth/callback` with the appropriate authorization server. Dynamic registration may do this automatically. The callback follows the browser origin. Do not reuse the Agent Gateway dashboard callback. Inspector login does not automatically authenticate upstream MCP connections or renew Agent Gateway's credentials.

This configuration exposes only the v2 UI/API listener on port 6274. MCP Apps sandbox and dedicated-origin rendering are intentionally not exposed. OAuth credentials are explicitly stored in memory (`MCP_INSPECTOR_SECRET_STORE: memory`); no OS keychain or persistent volume is required. This is fixed in Compose, so no additional Komodo environment variable is needed. Reauthenticate after restart. The image runs as its supplied non-root node user. No Docker socket or host filesystem mounts are provided.

Reference: https://github.com/modelcontextprotocol/inspector/blob/main/docs/docker.md
