#!/usr/bin/env bash
# Validate repository Compose models without deploying or reading runtime secrets.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
export LC_ALL=C
if ! docker compose version >/dev/null 2>&1; then
  echo "Docker Compose v2 is required." >&2
  exit 1
fi
# Do not let caller-provided production variables override example values.
# Keep only the executable search path and a disposable Docker configuration.
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/home" "$scratch/docker"
failed=0
passed=0
skipped=0
while IFS= read -r -d '' file; do
  echo "Checking: $file"
  dir=$(dirname "$file")
  example="$dir/.env.example"
  if [[ ! -f "$example" ]]; then
    echo "ERROR: missing $example" >&2
    failed=$((failed+1))
    continue
  fi
  # Existing intentionally empty/comment-only skeletons are not deployments.
  if ! grep -Eq '^[[:space:]]*services[[:space:]]*:' "$file" &&
     ! grep -Eq '^[[:space:]]*[^[:space:]#]' "$file"; then
    echo "  SKIP: empty/comment-only skeleton"
    skipped=$((skipped+1))
    continue
  fi
  # --no-env-resolution avoids reading service env_file files (including
  # production-only absolute paths). --env-file supplies interpolation only.
  # The container environment itself must be checked separately at deployment.
  log="$scratch/compose.log"
  if ! env -i PATH="$PATH" HOME="$scratch/home" DOCKER_CONFIG="$scratch/docker" LC_ALL=C \
      docker compose --env-file "$example" -f "$file" config --no-env-resolution --quiet >"$log" 2>&1; then
    echo "ERROR: Compose validation failed for $file" >&2
    cat "$log" >&2
    failed=$((failed+1))
    continue
  fi
  if grep -Eqi 'variable is not set|defaulting to a blank string' "$log"; then
    echo "ERROR: missing interpolation values in $example" >&2
    cat "$log" >&2
    failed=$((failed+1))
    continue
  fi
  cat "$log"
  passed=$((passed+1))
done < <(find stacks -type f \( -name docker-compose.yaml -o -name docker-compose.yml -o -name compose.yaml -o -name compose.yml \) -print0 | sort -z)
printf '\nCompose summary: %s passed, %s failed, %s skipped\n' "$passed" "$failed" "$skipped"
if (( failed > 0 || passed == 0 )); then exit 1; fi
