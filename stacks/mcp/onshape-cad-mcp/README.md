# Onshape CAD MCP

Jarvis Onshape MCP via Supergateway Streamable HTTP. Separate from the official hosted FeatureScript MCP. This is an initial integration, not a tested deployment.

## Komodo

- Repository: cblaskie/Blaskielab
- Branch: main (after merge)
- Run directory: stacks/mcp/onshape-cad-mcp
- Compose file: docker-compose.yaml
- Set ONSHAPE_API_KEY and ONSHAPE_API_SECRET privately in the stack environment. Obtain keys at https://dev-portal.onshape.com/ with only necessary permissions.
- Optional: set JARVIS_REF to a reviewed upstream commit SHA. Initial default is main; pin upstream, UV and Supergateway versions before production use.

Prepare the persistent directory on Unraid:

```sh
mkdir -p /mnt/user/appdata/onshape-cad-mcp
chown 99:100 /mnt/user/appdata/onshape-cad-mcp
```

Deploy with build enabled. For CLI testing use docker compose up -d --build from this directory with the runtime environment provided privately. Inspect docker logs onshape-cad-mcp --tail 100; redact secrets before sharing logs.

## Gateway

Set ONSHAPE_CAD_MCP_TOKEN privately in Komodo (generate with `openssl rand -hex 32`). Supergateway requires this key; configure Agent Gateway backend authentication with the matching bearer token. Do not print the rendered Compose environment or share unredacted deployment logs. Rotate any exposed credentials.


Internal endpoint: http://onshape-cad-mcp:3000/mcp. No published ports or Traefik router. Add a separate Streamable HTTP target named onshape-cad only after successful initialization. Restrict ALL tools on this target to your administrator identity with onshape:read and onshape:write scopes before exposing it. API keys represent the account owner, not the calling user. The shared proxy_net is not an authentication boundary: other containers on it can reach this backend directly. Restrict network membership or introduce backend authentication before production use. Do not allow untrusted containers to access it. Existing gateway config and OAuth are intentionally unchanged.

Test initialization and tools/list using MCP Inspector on a trusted network. Confirm read-only document inspection before creating a disposable CAD test document. Native Derived creation is not verified. Do not modify an existing production CAD document during testing.

Upstream: https://github.com/ReshefElisha/jarvis-onshape-mcp
Transport bridge: https://github.com/supercorp-ai/supergateway
