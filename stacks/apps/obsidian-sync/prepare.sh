#!/usr/bin/env bash
# First installation only. Never overwrite an existing folder or password.
set -euo pipefail
set +x
umask 077
root=/mnt/user/knowledge/obsidian
mountpoint -q /mnt/user || { echo 'Unraid user shares unavailable'; exit 1; }
[[ -d /mnt/user/knowledge && ! -L /mnt/user/knowledge ]] || { echo 'Create a private knowledge share first'; exit 1; }
[[ ! -e "$root" && ! -L "$root" ]] || { echo 'Existing path found. Stopping.'; exit 1; }
if getent passwd 19091 >/dev/null || getent group 19091 >/dev/null; then
  echo 'ID 19091 already assigned. Review the service UID and GID first.'; exit 1
fi
if ss -H -ltn 'sport = :18765' | grep -q .; then echo 'Port 18765 busy'; exit 1; fi
docker pull httpd:2.4-alpine
read -rsp 'New unique sync password (20-64 ASCII characters): ' pw
echo
read -rsp 'Repeat password: ' confirm
echo
export LC_ALL=C
[[ "$pw" == "$confirm" && "$pw" =~ ^[[:graph:]]{20,64}$ ]] || { echo 'Mismatch or invalid length/characters'; exit 1; }
entry=$(printf '%s\n' "$pw" | docker run --rm -i --network none --read-only --cap-drop ALL \
  --user 19091:19091 --security-opt no-new-privileges:true \
  --entrypoint htpasswd httpd:2.4-alpine -niB -C 10 household)
unset pw confirm
[[ "$entry" == 'household:$2'* && ${#entry} == 70 ]] || { echo 'Could not create bcrypt entry'; exit 1; }
mkdir -m 700 "$root"
mkdir -m 700 "$root/notes"
printf '%s\n' "$entry" > "$root/auth.htpasswd"
chmod 400 "$root/auth.htpasswd"
chown 19091:19091 "$root/notes" "$root/auth.htpasswd"
echo 'New sync storage ready. Deploy the obsidian-sync stack in Komodo.'
