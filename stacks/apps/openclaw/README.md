# OpenClaw

Private AI gateway on Vault. The official image uses UID/GID 1000. The stack uses its own Compose bridge network plus a dedicated internal AI network shared with the separate Ollama embeddings stack, and publishes only the loopback gateway port. No shared infrastructure network, Docker socket, privileged access, public Traefik route or host-wide storage mounts are configured.

## 1. Prepare Vault

Use a native filesystem mount, not the /mnt/user SHFS/FUSE share. Vault currently stores all three OpenClaw directories on /mnt/disk2 (XFS). For existing installs, stop the gateway and verify the native directory contains the existing state before changing the mount. No copy or deletion is required for the current disk2 layout. Keep this directory on the selected disk/pool; do not let mover relocate it. Compose refuses to create missing bind source directories.

Run as root on Unraid for a fresh installation:

```sh
mkdir -p /mnt/disk2/appdata/openclaw/{config,workspace,secrets}
chown 1000:1000 /mnt/disk2/appdata/openclaw/{config,workspace,secrets}
chmod 700 /mnt/disk2/appdata/openclaw/{config,workspace,secrets}
openssl rand -hex 32
```

## 2. Configure the stack in Komodo

- Name: openclaw
- Repository: Blaskielab
- Branch: main (after PR merge)
- Run directory: stacks/apps/openclaw
- Compose file: docker-compose.yaml
- Environment: set OPENCLAW_GATEWAY_TOKEN to the generated value in the stack's .env editor. Also set OPENCLAW_APPDATA=/mnt/disk2/appdata/openclaw (or the verified native path on a different installation). Save the environment. No Komodo secret manager is needed. Existing installations must keep their current gateway token.

Use a private sibling .env for terminal deployments. Do not commit it; .gitignore already excludes it. Never deploy using the example token. Keep the token and any future provider/channel credentials private, including in backups and logs.

## 3. Initial onboarding

Deploy the separate Ollama embeddings stack first (see below), which provides the required shared network.

Before starting the long-running gateway, use an Unraid terminal in the actual stack checkout directory containing docker-compose.yaml and the populated .env. If Komodo has not materialized the .env yet, use a separate local checkout and create its ignored .env with the same token; do not commit it. Use the same environment for subsequent deployments.

```sh
docker compose config --quiet
docker compose pull
docker compose run --rm --no-deps --entrypoint node openclaw-gateway \
  dist/index.js onboard --mode local --no-install-daemon --skip-health
```

Select local gateway, OpenAI/Codex subscription OAuth if supported by your account, token authentication, LAN bind, port 18789, and skip channels and optional skills for now. If prompted for a gateway token, use the same value from .env. Complete the browser-based provider authentication; never paste tokens into GitHub. Account entitlement and model access are determined by the provider.

Before starting the gateway, set the local control UI origins:

```sh
docker compose run --rm --no-deps --entrypoint node openclaw-gateway \
  dist/index.js config set --batch-json \
  '[{"path":"gateway.mode","value":"local"},{"path":"gateway.bind","value":"lan"},{"path":"gateway.controlUi.allowedOrigins","value":["http://localhost:18789","http://127.0.0.1:18789"]}]'
```

Deploy through Komodo after onboarding. For a manual-only deployment, use docker compose up -d from the configured directory; do not run a second instance alongside the Komodo stack.

## 4. Access and verify

On your computer, forward localhost:18789 over SSH to Vault's LAN or Tailscale address:

```sh
ssh -N -L 18789:127.0.0.1:18789 root@10.69.1.100
```

Open http://localhost:18789 and enter the token privately in Control UI settings. If pairing is required, inspect requests and approve only your own device:

```sh
docker exec -it openclaw-gateway node dist/index.js devices list
docker exec -it openclaw-gateway node dist/index.js devices approve REQUEST_ID
```

On Vault:

```sh
curl -fsS http://127.0.0.1:18789/healthz
docker logs --tail 50 openclaw-gateway
docker exec -it openclaw-gateway node dist/index.js security audit --deep
```

Do not publish the gateway externally or give it production credentials until access controls and agent tool permissions are reviewed. Container isolation does not enable OpenClaw's optional agent sandbox. The image uses a moving stable tag; review updates before pulling/redeploying and back up appdata securely. Recreate the container after .env changes; a restart alone will not update its environment. OAuth state, configuration and workspace contain sensitive data and must be protected.

## Recovering from SHFS sidecar publication errors

If onboarding fails with `sidecar publication identity changed`, stop the gateway, verify all three existing directories reside on the native filesystem, update the stack's .env, and pull the updated repository. Retry onboarding using the new mounts. Recreate the existing gateway with Komodo Deploy (not Restart) after onboarding and origin configuration; a stopped existing container retains its old mounts until recreated. Do not delete partial configuration or disable filesystem checks. Verify the effective mounts with `docker inspect openclaw-gateway --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'`. The error may have another cause if it persists on XFS.

## Local embeddings (optional memory provider)

Before running the updated Compose model (including one-off onboarding), deploy the separate [Ollama embeddings stack](../ollama-embeddings/README.md) in Komodo. It creates the required external network openclaw_ai_net; the gateway keeps its own default bridge for OAuth and model access. The embedding stack can be installed while OpenClaw is stopped. Check its init container exited successfully. If onboarding offers Ollama embeddings, choose model nomic-embed-text, base URL http://ollama-embeddings:11434 and nonsecret API key marker ollama-local if requested. Otherwise skip embeddings and configure them after onboarding.

For current OpenClaw versions with the memory.search configuration schema, after onboarding and gateway deployment use:

```sh
docker exec -it openclaw-gateway node dist/index.js config set --batch-json \
  '[{"path":"memory.search.provider","value":"ollama"},{"path":"memory.search.model","value":"nomic-embed-text"},{"path":"memory.search.remote.baseUrl","value":"http://ollama-embeddings:11434"},{"path":"memory.search.remote.apiKey","value":"ollama-local"}]'
docker exec -it openclaw-gateway node dist/index.js config validate
```

Verify with the installed CLI help/config schema if the version uses different keys. Do not overwrite primary model authentication or reset existing configuration. If needed, restart the gateway after validation. Verify memory retrieval before enabling other production integrations.

## References

- https://docs.openclaw.ai/install/docker
- https://docs.openclaw.ai/install/docker/compose-operations
