# Cloudflare Tunnel forwarded-header trust

Cloudflared connects to Traefik over the external `proxy_net` network (observed subnet `172.31.0.0/24`, gateway `172.31.0.1`). Its observed address is `172.31.0.35`. These changes request that same static address in Compose and narrow Traefik's HTTPS entrypoint forwarded-header trust to that single peer.

This is a staged tightening of trust, not a GeoIP enforcement policy. The existing shared Docker network does not declare a separate dynamic IP allocation range. A static Compose address is allocated when attached but is not reserved permanently while the container is removed. Do not assume the address is exclusive across connector downtime: check the address owner before deployment and after recreating containers. For stronger isolation, plan a dedicated connector network with only Traefik and Cloudflared, after auditing tunnel origin targets and network overlap. Do not rebuild the existing proxy network as part of this change.

## Deployment

- Review CI and perform this change only with working independent local Unraid access or Tailscale, not through the tunnel being changed.
- Confirm the tunnel routes HTTPS applications to Traefik's `websecure` entrypoint and that no other legitimate reverse proxies require trusted forwarded headers. If they do, separately verify and allow their exact addresses.
- Verify the target address belongs to cloudflared (not another container):

```bash
docker network inspect proxy_net --format '{{range .Containers}}{{println .Name .IPv4Address}}{{end}}'
docker inspect cloudflared --format '{{(index .NetworkSettings.Networks "proxy_net").IPAddress}}'
```

- Pull the reviewed repository. Redeploy Cloudflared alone first; verify it resumes at `172.31.0.35` and the tunnel works. If Docker reports an address collision, stop and investigate; never remove another container to free the address.
- Then restart/redeploy Traefik to load the static configuration. Both operations may briefly interrupt remote access. Verify public and direct LAN access, a Whoami admin login, Pocket ID, and existing MCP/Agent Gateway/webhooks. Check the Traefik router logs for errors.
- Retain existing TLS, service routes, tunnel credentials, and ForwardAuth policies.

## Next phase: GeoIP

Cloudflare passes `CF-Connecting-IP` and `CF-IPCountry`. Traefik's forwarded-header trust applies to `X-Forwarded-*`, not arbitrary CF headers. A GeoIP middleware must only consume CF headers when the actual connection peer is verified as Cloudflared; direct requests must not be able to spoof them. Do not use the appended proxy address as the visitor IP. Audit UniFi port forwards and published Traefik ports, and verify the origin cannot be reached externally by bypassing intended protections. Test legitimate LAN and tunnel requests plus spoofed-header attempts before enforcing country filters.

## Rollback

If the tunnel fails, use independent local access. Restore the previous cloudflared Compose network attachment and previous Traefik forwarded-header block from the pre-change revision. Pull/deploy the restored config and restart Traefik as needed. Do not modify the actual tunnel token or rebuild proxy_net.
