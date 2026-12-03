# Code-server Git and SSH persistence

For an already migrated non-root installation, use this procedure instead of repeating the root migration below.

## Upgrade existing UID 99 installation

Verify authenticated access first (including websocket access); native authentication remains disabled. Close editor sessions and save work. On Unraid, update the independent Git checkout to the merged revision, then run:

```sh
sh /mnt/user/repos/Blaskielab/stacks/dev/code-server/stage-git-ssh.sh
```

The script uses the running container image ID to generate a complete passwd file with UID 99, backs up host files, stages the canonical entrypoint, and merges the desired extension list. It does not touch the persistent home, SSH keys, Git stash, workspace or running container. It requires an existing backups directory from migration (create it with mode 700 if absent). If the target image changes, regenerate and inspect the passwd file against that image before deployment; the staged mapping is tied to the running image account database. Do not deploy if the image already defines UID 99 or username unraid without reviewing the mapping.

After staging succeeds and CI passes, activate on Unraid:

```sh
BASE=/mnt/user/appdata/code-server
docker stop code-server
mv "$BASE/passwd.next" "$BASE/passwd"
mv "$BASE/entrypoint.next.sh" "$BASE/entrypoint.sh"
mv "$BASE/extensions/extensions.next" "$BASE/extensions/extensions.json"
```

Deploy the merged Compose revision in Komodo. Do not restart the previous Compose revision with the new entrypoint. Host staging remains explicit because Git merges do not update absolute bind mounts.

Verify:

```sh
docker exec code-server sh -c 'whoami; id; echo "$HOME"; echo "$SSH_AUTH_SOCK"; test -S "$SSH_AUTH_SOCK"'
docker logs --tail 80 code-server
docker exec code-server git -C /mnt/repos/Blaskielab status
```

In a new VS Code terminal, unlock the existing repository key once:

```sh
ssh-add -t 8h "$HOME/.ssh/blaskielab"
ssh-add -l
git -C /mnt/repos/Blaskielab fetch origin
```

The agent starts before code-server so its GUI Git subprocesses and integrated terminals inherit the same socket. Unlocking is manual after each container restart or key expiry. No passphrase or private key is added to Git. Test GUI fetch separately; an already-open terminal or custom environment may override the socket. The private key and Git config remain in persistent home. Do not start a second agent in the terminal.

To roll back this follow-up only, stop the container, restore entrypoint and extension list from the printed git-ssh backup, restore the prior passwd file if one existed, and redeploy the previous Compose revision. Preserve the existing home and repository. The old revision may again need a temporary UID mapping.

---

# Code-server migration and rollback

This change preserves the pinned image, Traefik labels, proxy_net, /mnt/repos and full writable /mnt/appdata-config mount. UID:GID 99:100 passed a live executable and loopback HTTP startup test on the old container. File-level access and migrated editor startup still need verification. No deployment is automatic.

## Security prerequisite

The existing --auth none mode is deliberately preserved, not endorsed. Before deployment, verify effective Traefik authentication or VPN-only access from an unauthenticated client, including websocket access. If an unauthenticated client can reach the editor, restrict access first. Full appdata RW exposes secrets and permits changes to other containers' configuration even as non-root. Removing DOCKER_HOST does not block network access to a socket proxy on proxy_net. Restrict that separately. Workspace exclusions are not access controls. Keep Git credentials scoped to this repository and never use Komodo's managed checkout as an editor clone.

## Stage on Unraid (before recreating the container)

Merge the PR only after checks pass. Use a separate up-to-date Git checkout, not Komodo's checkout. Set REPO below to its actual path. Close editor browser sessions and save unsaved work. These commands assume the original container still runs as root and the new home does not already contain a migration; stop on errors. The live copy is not guaranteed application-consistent. If an earlier migration already populated home, retain it and compare before proceeding.

```bash
(
set -eu
REPO=/mnt/user/repos/Blaskielab
SRC="$REPO/stacks/dev/code-server"
BASE=/mnt/user/appdata/code-server
test -f "$SRC/config/Blaskielab.code-workspace"
test -f "$SRC/entrypoint.sh"
test -f "$SRC/config/extensions.json"
test "$(docker exec code-server id -u)" = 0
if [ -d "$BASE/home" ] && [ -n "$(ls -A "$BASE/home")" ]; then
  echo "Existing home found; review prior migration before overwriting." >&2
  exit 1
fi
umask 077
BACKUP="$BASE/backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP/config" "$BACKUP/data"
chmod 700 "$BASE/backups" "$BACKUP"
docker cp code-server:/root/.config/code-server/. "$BACKUP/config/"
docker cp code-server:/root/.local/share/code-server/. "$BACKUP/data/"
docker exec code-server code-server --list-extensions > "$BACKUP/extensions.txt"
cp -a "$BASE/entrypoint.sh" "$BACKUP/entrypoint.sh"
cp -a "$BASE/extensions/extensions.json" "$BACKUP/extension-list.txt"
mkdir -p "$BASE/home/.config/code-server" "$BASE/home/.local/share/code-server" "$BASE/workspaces" "$BASE/scratch"
cp -a "$BACKUP/config/." "$BASE/home/.config/code-server/"
cp -a "$BACKUP/data/." "$BASE/home/.local/share/code-server/"
# Retain existing installed extensions, old desired list and Git-managed desired list.
{ cat "$BACKUP/extensions.txt"; cat "$BACKUP/extension-list.txt"; cat "$SRC/config/extensions.json"; } |
  tr -d '\r' | awk 'NF && !seen[tolower($0)]++' > "$BASE/extensions/extensions.json.new"
install -m 644 "$SRC/entrypoint.sh" "$BASE/entrypoint.sh.new"
install -m 644 "$SRC/config/Blaskielab.code-workspace" "$BASE/workspaces/Blaskielab.code-workspace"
chown -R 99:100 "$BASE/home" "$BASE/workspaces" "$BASE/scratch"
chmod 700 "$BASE/home"
chmod 644 "$BASE/extensions/extensions.json.new"
mv "$BASE/extensions/extensions.json.new" "$BASE/extensions/extensions.json"
# Stage the entrypoint separately: activate immediately before Komodo redeploy.
mv "$BASE/entrypoint.sh.new" "$BASE/entrypoint.next.sh"
echo "Backup: $BACKUP"
echo "Staging complete; do not restart old container with new entrypoint."
)
```

The old root home may contain Git credentials or configuration outside the two copied directories; do not blindly copy private keys or credentials. Configure Git separately if necessary. Existing config/settings.json is retained as a reference and is not copied over migrated editor settings.

## Deploy manually

After checking the backup and authenticating access, ensure Komodo uses the merged Compose file. In Unraid terminal run:

```bash
BASE=/mnt/user/appdata/code-server
# Stop the old container before replacing its startup script.
docker stop code-server
mv "$BASE/entrypoint.next.sh" "$BASE/entrypoint.sh"
```

Then deploy the code-server stack through Komodo. The entrypoint must be staged on the host because the Compose file uses a persistent bind mount; merging Git alone does not copy it. Do not restart the old Compose configuration after switching entrypoints.

Verify:

```bash
docker exec code-server id
docker exec code-server sh -c 'echo "$HOME"; code-server --list-extensions'
docker logs --tail 80 code-server
docker inspect code-server --format '{{.Config.User}}'
```

Open the existing URL, verify the default workspace, settings, extensions, Git status and selected application file access. Existing browser session state or URL parameters can override the startup workspace; open the workspace explicitly if needed. Verify unauthorized clients are denied. Do not save or commit credentials.

## Rollback

Stop the new container. Preserve the new home and a backup of any changes made since migration. Restore the old entrypoint and extension list from the timestamped backup (set BACKUP to the printed path), and revert the PR in GitHub or select the previous Compose revision in Komodo. Redeploy the previous stack. The old Compose does not persist /root editor state, so restore it explicitly if the original container was recreated:

```bash
BASE=/mnt/user/appdata/code-server
BACKUP="$BASE/backups/REPLACE_WITH_TIMESTAMP"
docker stop code-server
cp -a "$BACKUP/entrypoint.sh" "$BASE/entrypoint.sh"
cp -a "$BACKUP/extension-list.txt" "$BASE/extensions/extensions.json"
# Now deploy previous Compose revision in Komodo, then:
docker stop code-server
docker cp "$BACKUP/config/." code-server:/root/.config/code-server/
docker cp "$BACKUP/data/." code-server:/root/.local/share/code-server/
docker start code-server
```

The old container must have created the destination directories first. If not, start it with the old entrypoint before stopping and copying. Verify logs and access. Never recursively chown all appdata.
