# Shelfmark

Independent book request service with folder delivery to Grimmory BookDrop.

## Komodo
- Stack name: shelfmark
- Compose file: stacks/media/service/shelfmark/docker-compose.yaml
- Copy .env.example into the stack's environment.
- Uses existing proxy_net and media_net.
- Image: v1.8.0; Renovate can manage future updates and digest pinning.

## Storage
| Unraid host path | Shelfmark container | Purpose |
| --- | --- | --- |
| /mnt/user/appdata/shelfmark | /config | Persistent configuration |
| /mnt/user/data/usenet/complete/books | /data/usenet/complete/books | Grimmory /bookdrop/books |
| /mnt/user/data/usenet/complete/shelfmark | /data/usenet/complete/shelfmark | Dedicated SABnzbd completion staging |
| /mnt/user/data/usenet/complete/shelfmark-audiobooks | /data/usenet/complete/shelfmark-audiobooks | Separate audiobook staging |

The completed-download root is mounted at the same path as SABnzbd. This grants Shelfmark access to all completed categories, but not the permanent media library.

Create missing directories with owner 99:100. Verify write access, but do not recursively change ownership of existing libraries. Grimmory's manga and comics mounts remain unchanged. The single ebook output folder does not automatically classify books, manga and comics.

## First run
- HTTPS routing is enabled immediately as requested. No host port is published.
- Configure DNS for shelfmark.theblaskies.com using the existing Traefik convention.
- Restrict outside access during setup if possible: the initial onboarding may not require authentication.
- Open https://shelfmark.theblaskies.com and configure authentication and a local administrator immediately. Verify that unauthenticated access is blocked before inviting family.
- Configure Pocket ID in Shelfmark's OIDC settings if desired. Use the callback URL shown by Shelfmark and restrict client access to authorized users. Keep a local administrator as a fallback until SSO works.
- Keep API keys and OIDC secrets in the running application settings, never in Git.

## Download and request setup
1. Configure Prowlarr using its reachable internal address (normally http://prowlarr:9696) and API key.
2. Configure SABnzbd at http://sabnzbd:8080 with its API key.
3. Create a dedicated SABnzbd category named shelfmark, with a folder named shelfmark relative to /data/usenet/complete. Verify the actual completed path is /data/usenet/complete/shelfmark/... before testing. Do not modify the existing books category.
4. Select shelfmark as the SABnzbd category in Shelfmark, including audiobook requests if enabled.
5. Verify folder output /data/usenet/complete/books, rename-only organization, and no torrent hardlinks for ebooks. This matches Grimmory's /bookdrop/books. Test that a completed authorized public-domain ebook appears in BookDrop, then import into the appropriate library.
6. Configure request approvals for non-admin users. Use authorized download sources.
7. Audiobooks are staged at /data/usenet/complete/shelfmark-audiobooks until the actual Audiobookshelf library path is confirmed; they do not enter Grimmory's BookDrop. Torrent client integration is not configured.

## Existing installations
After redeploying, verify the effective ebook and audiobook destinations in Settings and replace legacy /books and /audiobooks paths if retained. Remove obsolete remote path mappings for these directories. Select the dedicated shelfmark SABnzbd category to prevent Grimmory and Shelfmark from processing the same download concurrently. Check existing failed jobs before retrying; Grimmory may already have imported their files.

Upstream: https://github.com/calibrain/shelfmark/tree/v1.8.0
