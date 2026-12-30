# Private Obsidian sync on Vault

This optional stack serves one Markdown collection to native Obsidian clients over Tailscale. It has no browser desktop, database, public hostname, Cloudflare route, or MCP access. The legacy obsidian stack is separate. Do not deploy it for this setup.

## Prepare Vault

1. In Unraid create a new share named **knowledge**. Disable both SMB and NFS export. Choose storage with enough free space and a separate backup destination. Keep other containers with broad /mnt/user access in mind. Files are readable by host administrators. Verify UID and GID 19091 are free, including in other containers.
2. From the reviewed stack directory run `bash prepare.sh` in a private Vault terminal. Store the unique password in your password manager. The helper creates an empty notes directory and bcrypt verifier. It will stop if the parent already exists. Never put the password in Git or chat.
3. Deploy this directory in Komodo as **obsidian-sync**. Keep the stack off proxy_net. Verify that `docker port obsidian-private-sync` shows only 127.0.0.1:18765. Run `curl -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:18765/` and require 401. Then `curl -u household -X PROPFIND -H 'Depth: 0' -sS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:18765/` should prompt for the password and return 207.
4. Review `tailscale serve status` and `tailscale funnel status`. Check port 8443 is unused, and limit TCP 8443 to intended users/devices in tailnet policy. An existing broad grant also permits access. With Tailscale HTTPS enabled, run `tailscale serve --bg --https=8443 http://127.0.0.1:18765`. Use the exact HTTPS address printed. Do not use Funnel or reset unrelated Serve routes. Check that an unauthenticated request to the HTTPS URL gets 401 on the tailnet and the service is unreachable off it. Recheck after reboot.

## First iPad sync

Connect Tailscale. In native Obsidian create **Household** locally with Store in iCloud off. Use only one sync method. Review and install the community plugin **Remotely Save**. Choose WebDAV, enter the HTTPS root URL including :8443, username **household** and the dedicated password. Use the default vault-name subfolder. Run Check Connectivity. Start with manual sync and leave configuration/plugin sync off.

Test one disposable note, verify it under /mnt/user/knowledge/obsidian/notes/Household and test a change in the opposite direction before adding real data. Keep the app open during sync. Sync before editing on a second device. This third-party iOS workflow is not officially supported by Obsidian. If a client fails, keep its local files and investigate before changing any server permissions.

## Boundaries and recovery

This is single-user sync. Anyone with the same credentials and network access can edit or delete all synced notes. Tailscale and HTTPS secure transport. Files on disk are ordinary Markdown unless client encryption is enabled, which would prevent future agents reading them directly. Keep private notes and credentials outside this vault. Community plugins can access your notes.

Set up daily versioned backups outside this mount before relying on the vault. Include an encrypted copy on a separate device and test restoring one note to a different folder. Sync propagates deletions. If a client is compromised, stop the stack, revoke that Tailscale device and rotate the verifier before bringing it back online. To remove this specific Serve route run `tailscale serve --https=8443 off` only if it is still dedicated to this stack. Stopping the stack preserves files.
