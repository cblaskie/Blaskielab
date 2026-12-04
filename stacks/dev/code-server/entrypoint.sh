#!/bin/sh
set -eu
umask 077

EXT_FILE=/workspace/extensions.txt
WORKSPACE=/workspace/workspaces/Blaskielab.code-workspace
DATA_DIR="$XDG_DATA_HOME/code-server"
EXT_DIR="$DATA_DIR/extensions"

# Start an empty agent before the editor so GUI Git and terminals share its socket.
# Keys are unlocked manually; no passphrases are stored.
if [ "$(id -un)" != unraid ]; then
  echo "[code-server] Expected persistent UID 99 mapping" >&2
  exit 1
fi
: "${SSH_AUTH_SOCK:?Missing SSH_AUTH_SOCK}"
AGENT_DIR=$(dirname "$SSH_AUTH_SOCK")
mkdir -p "$AGENT_DIR"
chmod 700 "$AGENT_DIR"
if [ -S "$SSH_AUTH_SOCK" ]; then
  rm -f "$SSH_AUTH_SOCK"
fi
ssh-agent -a "$SSH_AUTH_SOCK" -s >/dev/null

mkdir -p "$XDG_CONFIG_HOME/code-server" "$DATA_DIR" "$EXT_DIR"
if [ ! -r "$WORKSPACE" ]; then
  echo "[code-server] Missing default workspace: $WORKSPACE" >&2
  exit 1
fi

# Install only missing extensions; preserve existing versions and user-installed extensions.
if [ -r "$EXT_FILE" ]; then
  installed=$(code-server --user-data-dir "$DATA_DIR" --extensions-dir "$EXT_DIR" --list-extensions)
  while IFS= read -r ext || [ -n "$ext" ]; do
    ext=$(printf '%s' "$ext" | tr -d '\r')
    case "$ext" in ''|\#*) continue ;; esac
    if ! printf '%s\n' "$installed" | grep -Fxiq -- "$ext"; then
      if ! code-server --user-data-dir "$DATA_DIR" --extensions-dir "$EXT_DIR" --install-extension "$ext"; then
        echo "[code-server] Optional extension installation failed: $ext" >&2
      fi
    fi
  done < "$EXT_FILE"
else
  echo "[code-server] Extension list missing: $EXT_FILE" >&2
fi

# Existing routing/auth mode intentionally retained. Verify access protection before deployment.
exec code-server --bind-addr 0.0.0.0:8080 --auth none --disable-telemetry \
  --user-data-dir "$DATA_DIR" --extensions-dir "$EXT_DIR" "$WORKSPACE"
