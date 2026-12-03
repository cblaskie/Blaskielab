#!/bin/sh
# Run as root on Unraid from a trusted, updated editor checkout.
set -eu
umask 077
[ "$(id -u)" = 0 ] || { echo "Run on Unraid as root" >&2; exit 1; }
SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BASE=/mnt/user/appdata/code-server
[ "$(docker exec code-server id -u)" = 99 ] || { echo "Existing non-root migration required" >&2; exit 1; }
test -d "$BASE/home"
test -f "$BASE/extensions/extensions.json"
IMAGE=$(docker inspect code-server --format '{{.Image}}')
BACKUP=$(mktemp -d "$BASE/backups/git-ssh-XXXXXXXX")
cp -a "$BASE/entrypoint.sh" "$BACKUP/entrypoint.sh"
cp -a "$BASE/extensions/extensions.json" "$BACKUP/extensions.txt"
if [ -f "$BASE/passwd" ]; then cp -a "$BASE/passwd" "$BACKUP/passwd"; fi
# Read the original image account database, not the manually patched container.
docker run --rm --network none --entrypoint /bin/cat "$IMAGE" /etc/passwd > "$BACKUP/image-passwd"
awk -F: '
  $1 == "unraid" || $3 == 99 { conflict=1 }
  { print }
  END {
    if (conflict) exit 1
    print "unraid:x:99:100:Unraid User:/workspace/home:/bin/sh"
  }
' "$BACKUP/image-passwd" > "$BACKUP/passwd.next"
# Merge desired IDs without removing existing user-installed extensions.
{ cat "$BASE/extensions/extensions.json"; cat "$SRC/config/extensions.json"; } |
  tr -d '\r' | awk 'NF && !seen[tolower($0)]++' > "$BACKUP/extensions.next"
sh -n "$SRC/entrypoint.sh"
install -m 644 "$BACKUP/passwd.next" "$BASE/passwd.next"
install -m 644 "$SRC/entrypoint.sh" "$BASE/entrypoint.next.sh"
install -m 644 "$BACKUP/extensions.next" "$BASE/extensions/extensions.next"
echo "Backup: $BACKUP"
echo "Staged only. Stop code-server and activate files as documented before deploying."
