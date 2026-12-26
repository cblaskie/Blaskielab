# Traefik static configuration directory migration

The static configuration is now mounted as a directory from the Komodo repository checkout, so a normal Git file replacement does not leave the container bound to the old file. Traefik still loads static configuration at process startup. Dynamic configuration and ACME storage keep their existing mounts.

The initial migration retained the legacy file during deployment. After verifying the running container uses the directory mount, the unchanged legacy snapshot is archived at `stacks/infra/traefik/archive/traefik.pre-directory-migration.yml`. It is not mounted or loaded by Traefik. The sole active static configuration is `stacks/infra/traefik/config/traefik.yml`; edit only that file for future changes. The archive is historical and may diverge from the active configuration.

## Initial deployment (completed)

The following steps describe the original migration. The comparison below used the legacy file before archival; it is preserved here for historical context.

1. Review CI before merging. Deploy only with independent local Unraid or Tailscale access, and ensure Komodo does not automatically deploy before you are ready.
2. Pull the reviewed repository and verify that the old and new files match before recreating Traefik:

```bash
dir=/mnt/user/appdata/komodo/repos/Blaskielab/stacks/infra/traefik
test -f "$dir/config/traefik.yml" && cmp "$dir/traefik.yml" "$dir/config/traefik.yml" && echo "Static configurations match"
```

3. Redeploy the Traefik stack via Komodo, preserving its existing runtime environment. The changed bind mount and startup argument require container recreation (not merely a Git pull or process restart). Do not modify Cloudflared or its network. This may briefly interrupt reverse proxy traffic.
4. Verify the new mount and configuration path:

```bash
docker inspect traefik --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'
docker inspect traefik --format '{{json .Config.Cmd}}'
docker exec traefik cat /etc/traefik/config/traefik.yml | grep -A4 forwardedHeaders:
```

5. Test HTTPS routes, administrator Whoami/ForwardAuth, Pocket ID, local access, and MCP. Confirm the existing ACME and dynamic mounts remain unchanged. After these checks, the legacy file was moved to the archive.

## Rollback

Use independent local access. To roll back the directory migration, restore the legacy configuration to `stacks/infra/traefik/traefik.yml` from the archived snapshot (or the appropriate prior Git revision) and revert the Compose mount and configFile argument together. Review any subsequent active configuration changes before choosing the rollback contents; do not blindly overwrite them with a historical snapshot. Pull the reviewed rollback in Komodo and recreate Traefik. Do not change or remove the ACME storage, runtime secrets, dynamic configuration, or proxy network.

Archiving the legacy file alone does not change the running container or require a Traefik restart.
