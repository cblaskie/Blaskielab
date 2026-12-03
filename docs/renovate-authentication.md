# Renovate authentication and diagnostics

This guide applies to .github/workflows/run-renovate.yml, not the separate Unraid/Komodo Renovate container. The existing schedule, catch-up behavior, action version and repository update policy are unchanged.

## GitHub repository token

In Settings > Secrets and variables > Actions, keep the existing RENOVATE_TOKEN. Use a dedicated account/token scoped to Blaskielab where possible. For a fine-grained PAT:

| Repository permission | Access |
| --- | --- |
| Metadata | Read |
| Contents | Read/write |
| Pull requests | Read/write |
| Issues | Read/write |
| Dependabot alerts | Read (for vulnerability alerts) |
| Workflows | Read/write (only for workflow updates) |

Enable the dependency graph and Dependabot alerts in repository security settings, and ensure the token owner has repository access. The workflow's built-in GITHUB_TOKEN permissions are separate from RENOVATE_TOKEN. A classic PAT or GitHub App uses different scopes/permissions; consult the official documentation. Do not grant unrelated privileges.

## Optional registry credentials

Create repository Actions secrets at https://github.com/cblaskie/Blaskielab/settings/secrets/actions.

| Secret | Value |
| --- | --- |
| DOCKERHUB_USERNAME | Docker Hub account username |
| DOCKERHUB_TOKEN | Read-only Docker Hub access token |
| GHCR_USERNAME | GitHub username with package access |
| GHCR_TOKEN | GitHub classic PAT with read:packages and access to the relevant packages; authorize SSO if required |

Docker Hub: https://app.docker.com/settings/personal-access-tokens
GitHub classic tokens: https://github.com/settings/tokens

Both pairs are optional. A complete pair creates an explicit Docker host rule scoped to docker.io or ghcr.io. An incomplete pair produces a warning and is ignored. With no pairs, no explicit host rules are injected; Renovate retains its normal authentication behavior, including automatic GitHub Packages rules where supported. GHCR credentials are not needed solely because public GHCR images exist. These rules apply to Renovate registry lookups, not image pulls on Unraid or the action's own container startup.

Credentials are JSON-encoded at runtime and passed via RENOVATE_HOST_RULES. No credential is written to the repository, and the serialized value is masked in Actions. Never paste tokens or raw debug logs into issues. Rotate exposed credentials.

## Debug run

Open Actions > Run Renovate Now > Run workflow on main. Enable debug_logging. Leave catch_up unchecked unless you intentionally want the higher PR limits. Manual runs still override the schedule and can create/update PRs; debug is not a dry run. Scheduled runs use info logging.

Look for the affected registry/image, HTTP 401/403/429 responses and host rule application. Do not assume every no-docker-auth warning is a failure: public registries may allow anonymous lookups. If vulnerability alert warnings persist, check the token permissions and repository security settings first.

## References

- https://docs.renovatebot.com/security-and-permissions/
- https://docs.renovatebot.com/modules/platform/github/
- https://docs.renovatebot.com/docker/
- https://docs.renovatebot.com/getting-started/private-packages/
- https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
