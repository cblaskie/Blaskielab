# Traefik static configuration directory migration

The static configuration is now mounted as a directory from the Komodo repository checkout, so a normal Git file replacement does not leave the container bound to the old file. Traefik still loads static configuration at process startup. Dynamic configuration and ACME storage keep their existing mounts.

This staged migration intentionally retains the identical legacy `stacks/infra/traefik/traefik.yml` file to keep the existing running container's mount and rollback intact. The new canonical static configuration is `stacks/infra/traefik/config/traefik.yml`. Do not edit the legacy copy; remove it in a separate cleanup PR after successful deployment.

## Deployment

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

5. Test HTTPS routes, administrator Whoami/ForwardAuth, Pocket ID, local access, and MCP. Confirm the existing ACME and dynamic mounts remain unchanged. Only then remove the old static file in a follow-up PR.

## Rollback

Use independent local access. Revert the Compose change to its previous static file mount and configFile argument, pull the reverted Compose model in Komodo, and recreate Traefik. The legacy file remains available during this stage. Do not change or remove the ACME storage, runtime secrets, dynamic configuration, or proxy network.
