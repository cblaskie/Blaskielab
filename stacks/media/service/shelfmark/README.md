# Shelfmark

Independent book request service with folder delivery to Grimmory BookDrop.

## Komodo
- Stack name: shelfmark
- Compose file: stacks/media/service/shelfmark/docker-compose.yaml
- Copy .env.example into the stack's environment. Use SHELFMARK_PUID=99 and SHELFMARK_PGID=100 to avoid generic Komodo UID/GID overrides. Force recreate after changing these settings.
- Uses existing proxy_net and media_net.
- Image: `dev` temporarily, for per-user Hardcover synchronization. Return to a versioned stable release with digest pinning once the feature ships.

## Storage
| Unraid host path | Shelfmark container | Purpose |
| --- | --- | --- |
| /mnt/user/appdata/shelfmark | /config | Persistent configuration |
| /mnt/user/data/usenet/complete/books | /data/usenet/complete/books | Grimmory /bookdrop/books |
| /mnt/user/data/usenet/complete/audiobooks | /data/usenet/complete/audiobooks | Existing audiobook completion folder |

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
3. Reuse the existing SABnzbd books and audiobooks categories. Verify their completed folders resolve to /data/usenet/complete/books and /data/usenet/complete/audiobooks respectively. Do not create new categories.
4. In Shelfmark select books for ebook requests and audiobooks for audiobook requests, using the existing SABnzbd category settings.
5. Verify folder output /data/usenet/complete/books, rename-only organization, and no torrent hardlinks for ebooks. This matches Grimmory's /bookdrop/books. Test that a completed authorized public-domain ebook appears in BookDrop, then import into the appropriate library.
6. Configure request approvals for non-admin users. Use authorized download sources.
7. Audiobooks are staged at /data/usenet/complete/audiobooks until the actual Audiobookshelf library path is confirmed; they do not enter Grimmory's BookDrop. Torrent client integration is not configured.

## Permissions repair
Stop Shelfmark before correcting ownership of its appdata and the affected books directory to 99:100. Set the shared books and audiobooks directories to mode 2775. Redeploy with force recreate and verify `docker exec shelfmark printenv PUID PGID` reports 99 and 100. Test SABnzbd write access as UID 99 and GID 100 before retrying failed jobs. Do not change global Komodo variables or unrelated library permissions.

## Existing installations
After redeploying, verify the effective ebook and audiobook destinations in Settings and replace legacy /books and /audiobooks paths if retained. Remove obsolete remote path mappings for these directories. Select the existing books and audiobooks categories. Because the completed books folder is also Grimmory BookDrop, do not import files in Grimmory until Shelfmark has finished processing them; avoid concurrent automated moves. Verify that same-folder post-processing works with a test download before enabling unattended imports. Check existing failed jobs before retrying; Grimmory may already have imported their files.

Upstream: https://github.com/calibrain/shelfmark/tree/v1.8.0

## Per-user Hardcover sync (development channel)

Before deploying, stop Shelfmark and back up `/mnt/user/appdata/shelfmark` in full to a protected location outside that directory. The development image can migrate the database; restoring the previous image alone may not be sufficient to roll back. Restart the old container if the backup fails.

After deploying, verify the container is healthy, authentication works, and the existing download integrations and destinations are intact. Enable scheduled sync under Settings > Hardcover Sync. Each user can enter their own token under My Account > Hardcover Account. Review request permissions, automatic downloads, and the app-level token (which may fall back to the metadata provider token) before using Sync (all). Never commit API tokens. Use authorized download sources only.

Upstream feature: https://github.com/calibrain/shelfmark/pull/1592

Rollback: restore the pre-upgrade appdata backup with Shelfmark stopped, revert the Compose image change to its original pinned stable image, and redeploy. Preserve any post-upgrade data separately before restoring the backup.
