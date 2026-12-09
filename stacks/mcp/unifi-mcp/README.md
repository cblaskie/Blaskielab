# UniFi MCP

UniFi Network MCP server (read-only by default) for AgentGateway. No published ports or Traefik router.

## Komodo

- Repository: cblaskie/Blaskielab
- Branch: main
- Run directory: stacks/mcp/unifi-mcp
- Compose file: docker-compose.yaml
- Copy example.env into the stack environment and supply the API key and raw token privately.

Create a UniFi API key in the console's Integrations settings. Generate the MCP token with `openssl rand -hex 32`.

Before deployment, create the appdata directory and place the verified UniFi console certificate or issuing CA PEM at `/mnt/user/appdata/unifi-mcp/unifi-console.pem`. For a self-signed console, the presented certificate can be retrieved with:

```sh
mkdir -p /mnt/user/appdata/unifi-mcp
openssl s_client -connect 10.69.1.2:443 -servername unifi.local </dev/null 2>/dev/null | openssl x509 -out /mnt/user/appdata/unifi-mcp/unifi-console.pem
openssl x509 -in /mnt/user/appdata/unifi-mcp/unifi-console.pem -noout -subject -ext subjectAltName -fingerprint -sha256
chmod 644 /mnt/user/appdata/unifi-mcp/unifi-console.pem
```

Verify the fingerprint against a trusted source before deployment. Adjust the console host and certificate name if needed.

## Permissions

The default settings preserve read-only access:

```dotenv
UNIFI_PROFILE=network
UNIFI_READ_ONLY=true
UNIFI_DRY_RUN=true
UNIFI_MCP_ROLE=viewer
```

For controlled device-management testing, configure the gateway to require the control permission and restrict write tools before changing the role or read-only setting. Verify the installed image supports the selected profile, role, and dry-run behavior. The proposed test settings are `UNIFI_PROFILE=devices`, `UNIFI_READ_ONLY=false`, `UNIFI_DRY_RUN=true`, and `UNIFI_MCP_ROLE=operator`. Keep dry-run enabled until authorization and preview behavior are verified. Do not treat dry-run as an authorization boundary. Prefer a separate control backend to preserve read access for viewers.

Keep UNIFI_MCP_TOKEN as the raw secret; Compose supplies the role prefix. Do not commit credentials.

## AgentGateway

After deployment, inspect `docker logs unifi-mcp --tail 50`. The internal MCP URL is `http://unifi-mcp:3000/mcp`. Configure AgentGateway to authenticate to this backend using the raw UNIFI_MCP_TOKEN as a bearer token and restrict access to authorized users. AgentGateway configuration is intentionally not changed by this stack.

Upstream: https://github.com/enuno/unifi-mcp-server
