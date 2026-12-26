# SparkyFitness on Vault

Use Komodo stack `sparkyfitness` with the Blaskielab repository, run directory `stacks/apps/sparkyfitness`, and `docker-compose.yaml`. Pull the branch that contains this stack. Use main after merge.

## Existing installations

Stop the stack before changing the mount. Keep the existing Komodo secrets and preserve the original data on every disk. The new bind mount does not migrate any files. An empty target will initialize a new database. If data matters, restore a verified backup first. Do not merge fragments of a live cluster or copy individual control files. For PostgreSQL 18 the restored cluster should have its PG_VERSION under /mnt/cache/databases/sparkyfitness/18/docker. Compose requires an existing host directory to guard against accidental initialization.

## First deployment

1. Verify that /mnt/cache is mounted and the databases share uses cache only with no secondary storage. Check that proxy_net exists. Configure local DNS so fitness.theblaskies.com resolves directly to Traefik on the LAN. The allowlist uses the connecting IP and intentionally excludes Cloudflare Tunnel.
2. Run this once in a private Vault terminal. Save the output in the Komodo stack environment and back up the secrets securely. Replace the example IP with the LAN IPv4 address of the device you will register from. Keep /32. Never commit the output.

```bash
(
  set -eu
  mountpoint -q /mnt/cache || { echo 'Cache is not mounted' >&2; exit 1; }
  test -d /mnt/cache/databases
  test ! -e /mnt/user/databases/sparkyfitness || { echo 'Existing target. Check data before deployment.' >&2; exit 1; }
  docker network inspect proxy_net >/dev/null
  test ! -e /mnt/user/appdata/sparkyfitness/postgresql || { echo 'Existing database path. Reuse the original secrets.' >&2; exit 1; }
  mkdir -m 700 /mnt/cache/databases/sparkyfitness
  printf 'SPARKY_FITNESS_DB_PASSWORD=%s\n' "$(openssl rand -hex 32)"
  printf 'SPARKY_FITNESS_API_ENCRYPTION_KEY=%s\n' "$(openssl rand -hex 32)"
  printf 'BETTER_AUTH_SECRET=%s\n' "$(openssl rand -base64 32)"
  printf 'FITNESS_ALLOWED_CIDRS=192.0.2.11/32\nSPARKY_FITNESS_DISABLE_SIGNUP=false\n'
)
```

3. Deploy and open https://fitness.theblaskies.com from that device. Register the first account and check admin access. Immediately change SPARKY_FITNESS_DISABLE_SIGNUP to true and redeploy. Verify signup is disabled in a private window before adding any other trusted client CIDRs, separated by commas. A 403 usually means the source IP differs from the allowlist. Check local DNS and routing before changing it. Other containers on proxy_net can reach the frontend directly, so keep that network trusted.
4. Confirm the database is healthy and test an upload and an application backup. Store copies of database dumps and uploads off Vault with the encryption key backed up separately. Do not copy running PostgreSQL files as a backup. Pull both application images together and back up before upgrades. To roll back a failed initial launch, stop this stack and preserve its data and secrets.

[Upstream deployment instructions](https://github.com/CodeWithCJ/SparkyFitness/blob/main/docs/src/install/docker-compose.md)
