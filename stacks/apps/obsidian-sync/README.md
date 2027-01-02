# Household sync without a VPN

Run native Obsidian with the Remotely Save community plugin. This optional stack uses a dedicated Cloudflare Tunnel and private WebDAV network. Neither service publishes host ports or joins proxy_net. The separate legacy browser/CouchDB stack is unnecessary. Do not deploy it.

## Configure Cloudflare before publishing a hostname

1. Choose a fresh hostname such as `household-sync.theblaskies.com`. In Cloudflare Zero Trust create a service token per device. Store each secret in a password manager and calendar its expiry.
2. Create a self-hosted Access application for that entire hostname, all paths. Use only a **Service Auth** policy including the specific device tokens. No Bypass policy, browser sign-in or wildcard token rule. Avoid a single-header configuration since WebDAV needs Authorization. Assign a cache bypass rule to the hostname.
3. Create a separate remotely managed Cloudflare Tunnel. Publish only the chosen hostname to `http://obsidian-sync:8080`. Enable **Protect with Access** for the correct team and application audience so the connector validates the Access JWT. Keep existing tunnels unchanged. Never route this through the old Obsidian desktop.
4. Vault's AdGuard wildcard can route the hostname to local Traefik. Add a specific DNS rewrite exception for this hostname so clients resolve the public Cloudflare address at home too. Keep the wildcard for other apps. Verify both A and AAAA results. If requests fail, check Access logs and DNS instead of weakening Access.

## Deploy on Vault

1. Create a private Unraid share named knowledge, SMB and NFS exports disabled. Check UID/GID 19091 are unused by other services. Run `bash prepare.sh` in this reviewed directory once on Vault. It prompts for a unique WebDAV password and creates a bcrypt verifier and empty notes directory. It refuses to overwrite an existing directory.
2. In Komodo use `stacks/apps/obsidian-sync` and set only `OBSIDIAN_TUNNEL_TOKEN` to the dedicated connector token in private environment settings. Never put the device tokens or the WebDAV password there. The connector has no notes mount. Deploy and verify the tunnel is connected.
3. Confirm `docker port obsidian-private-sync` prints nothing. From outside, an ordinary HTTPS request must stop at Access (typically 403). If you see a WebDAV login challenge, directory listing or 2xx without Access credentials, stop the stack and correct the policy. With device headers but no WebDAV password expect 401, and with both credentials a PROPFIND should return 207. Never paste tokens into logs, browser URLs or chat.

## iPad

Create Household locally with iCloud off. Use one sync method. Install only the reviewed Remotely Save community plugin. Choose WebDAV, HTTPS root URL, username household and the dedicated password. In the WebDAV custom headers enter these two lines with the device-specific values substituted.

```text
CF-Access-Client-Id:DEVICE_CLIENT_ID
CF-Access-Client-Secret:DEVICE_CLIENT_SECRET
```

Keep the default vault-name subfolder. Disable syncing the Obsidian configuration directory, plugin data and hidden files. Treat plugin settings as sensitive. Start with manual sync. Verify connectivity and sync a disposable note over both Wi-Fi and cellular before trusting this workflow. Check edit, rename, delete and recovery. Work networks may block WebDAV. Keep the app open during sync. This plugin is third-party, and iPad compatibility needs a live test.

## Privacy and backups

Cloudflare terminates HTTPS. Prefer client-side encryption before the first sync for confidential notes. Back up the encryption password separately. Encrypted files will be unreadable to a future server-side meal planner. Use a separate, explicitly shared collection for agent access later. Without client encryption Cloudflare processes content and Vault stores readable files. No agent is granted access here.

This setup is one user with multiple devices. All authorized clients with the password can delete notes. Set up versioned backups outside the sync mount and test a restore before relying on it. For a lost device, revoke its Access token and active sessions, then rotate the WebDAV password. Stop the stack and disable the dedicated route to disconnect sync without deleting files. Never delete the notes directory during recovery.
