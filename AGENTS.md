# Blaskielab repository standards

## Deployment boundaries
- Git stores Compose models, safe example configuration and documentation; Komodo stores actual runtime environment variables and secrets.
- Never commit live credentials, tokens, private keys, real .env files or copied production environment dumps. Never print credentials in CI logs.
- Preserve production image versions/digests, network names, Traefik routing, bind mounts, permissions, authentication and existing service names unless explicitly requested.
- Do not deploy, restart containers, or change Komodo variables as part of repository validation.

## Compose changes
- Every stack with a compose.yaml, compose.yml, docker-compose.yaml or docker-compose.yml must have a sibling .env.example, even when no interpolation is used.
- Add safe, type-correct example values for new required or no-default interpolation variables. Keep optional defaults documented as appropriate.
- For service env_file settings, document required runtime keys in the example; CI intentionally does not read runtime env files.
- Keep required secrets fail-closed using the Compose required-variable syntax. Never replace a required production secret with a fallback dummy value.
- Use explicit example domains (example.invalid), nonproduction credentials and appropriate numeric ports and CIDR values.
- Run `bash scripts/validate-compose.sh` before submitting changes; check all stacks and fix missing-variable warnings rather than ignoring them.
- Validation is model-only: it does not establish host mount availability, application connectivity, service env_file completeness or runtime credential validity.
- Do not create fake host files or use broad chmod permissions to make CI pass.

## Renovate
- Keep the validator compatible with the deployed Renovate release; verify schema migrations before applying them.
- Preserve approval requirements for critical infrastructure and major upgrades.
- Review CI results before merging. Do not bypass failed checks or claim unverified checks passed.
- The GitHub Actions Renovate runner uses a dedicated RENOVATE_TOKEN secret scoped to the three repositories explicitly listed in the workflow (Blaskielab, kometa-config and sherbon-homeassistant). For a fine-grained PAT, grant Contents, Pull requests and Issues read/write, Metadata read, Dependabot alerts read for vulnerability fixes, and Workflows read/write only if workflow updates are needed. Follow the official permissions guidance for other token types and optional features.
- Optional Docker Hub and GHCR credentials are read-only registry credentials stored as GitHub Actions secret pairs; never commit them or inject them into repository-level renovate.json.
- Keep debug logging opt-in and avoid sharing unredacted logs. Do not broaden workflow permissions or suppress authentication warnings to hide failures.
- See [Renovate authentication](docs/renovate-authentication.md) for setup and troubleshooting.
