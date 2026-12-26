# Unraid MCP

Read-only MCP access to Vault through the official Unraid GraphQL API. The stack uses the shared `proxy_net` network and is not published through Traefik. Agent Gateway integration is a separate deployment step.

## Komodo

Create a Stack using the existing Blaskielab Git repository and select:

- Branch: `main` (after merge)
- Compose file: `stacks/mcp/unraid-mcp/docker-compose.yaml`
- Stack name: `unraid-mcp`
- Server: Vault

Set these environment variables in Komodo (do not commit credentials):

```dotenv
UNRAID_URL=https://<certificate-matching-unraid-hostname>/graphql
UNRAID_API_KEY=<read-only Unraid API key>
UNRAID_MCP_TOKEN=<random bearer token>
UNRAID_CA_CERT=
```

Use the actual final HTTPS endpoint, reachable from a container on `proxy_net`. Avoid endpoints that redirect to login or require an interactive forward-auth session. If Unraid uses a private CA, supply its trusted PEM certificate or bundle as a single line with literal escaped `\n` separators in `UNRAID_CA_CERT`. Leave it blank if the certificate chain is publicly trusted. TLS verification stays enabled.

Create a dedicated key in Unraid's API key management UI with the VIEWER role, or use the Unraid terminal:

```bash
unraid-api apikey --create --name "Blaskielab MCP read only" --roles VIEWER --json
openssl rand -hex 32
```

Keep both outputs private. The MCP bearer token is different from the Unraid API key.

## Validate after deployment

```bash
docker ps --filter name=unraid-mcp
docker logs --tail 100 unraid-mcp
```

The upstream image includes a health check for the HTTP listener. Healthy status does not prove the upstream Unraid API is reachable or authorized.

For a local MCP protocol test, run on Vault:

```bash
docker exec unraid-mcp /nodejs/bin/node -e '
const headers = {
  "Authorization": "Bearer " + process.env.MCP_AUTH_TOKEN,
  "Content-Type": "application/json",
  "Accept": "application/json, text/event-stream"
};
fetch("http://127.0.0.1:3000/mcp", {
  method: "POST", headers,
  body: JSON.stringify({jsonrpc:"2.0",id:1,method:"initialize",params:{
    protocolVersion:"2025-03-26",capabilities:{},
    clientInfo:{name:"local-test",version:"1"}
  }})
}).then(async r => {console.log("HTTP",r.status);console.log(await r.text());if(!r.ok)process.exitCode=1;}).catch(e=>{console.error(e.message);process.exitCode=1;});
'
```

## Gateway

Internal MCP endpoint: `http://unraid-mcp:3000/mcp`.

Configure Agent Gateway to send the same MCP bearer token via backend authentication and authorize the Unraid target only for intended identities. Do not publish a separate Traefik route. After gateway integration, verify tool discovery and run a read-only system or array query to validate end-to-end API access.

No Docker socket, host filesystem, or mutation tools are enabled by this stack.

Upstream: https://github.com/lemanjo/unraid-mcp/tree/v1.1.1
