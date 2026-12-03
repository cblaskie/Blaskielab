# Renovate authentication and diagnostics

GitHub Actions (.github/workflows/run-renovate.yml) is the centralized Renovate runner. Its explicit repository allowlist contains cblaskie/Blaskielab, cblaskie/kometa-config and cblaskie/sherbon-homeassistant. Autodiscovery is disabled. The existing weekly schedule, action version and per-repository update policies are retained; manual schedule and catch-up overrides now apply to all three repositories.

## GitHub App authentication

Install the private Obie Bot app on exactly the three allowlisted repositories. In Blaskielab Actions settings, create repository variable RENOVATE_APP_CLIENT_ID and repository secret RENOVATE_APP_PRIVATE_KEY (complete PEM). No OAuth client secret is needed. The official actions/create-github-app-token action generates a scoped installation token immediately before Renovate and revokes it during job cleanup. Renovate has a 55-minute step timeout because installation tokens expire after one hour; the overall job timeout remains 90 minutes. If runs exceed that budget, split repository runs or implement token renewal deliberately.

Configure repository permissions using the official Renovate GitHub App guidance linked below. Enable dependency graph and Dependabot alerts where supported. The workflow's built-in GITHUB_TOKEN remains read-only. Keep the previous RENOVATE_TOKEN secret for rollback until the App is verified; it is not used or silently substituted by the new workflow. Reverting this migration restores the previous PAT configuration. Never commit the PEM or print either token.

## Retire the standalone runner

Before merging, verify the App installation has the required permissions on all three repositories, and check their Renovate configuration/onboarding status. Do not run two runners concurrently. Disable automatic deployment of the Renovate stack in Komodo, then stop the local runner on Unraid:

```sh
docker update --restart=no renovate
docker stop renovate
docker ps -a --filter name=renovate
```

After merging, run **Run Renovate Now** on main with catch_up disabled. Manual runs override repository schedules and can create or update PRs. Inspect logs for each repository's completion and access/configuration errors; success of the workflow alone does not prove each repository was processed. If a repository requires onboarding, review the generated onboarding PR before merging it. Keep /mnt/user/appdata/renovate and the stopped container until all three are verified. Then remove the obsolete Komodo stack and container manually. No automatic removal is performed by merging this change.

If migration fails, disable the GitHub Actions Renovate workflow and wait for active runs to finish before restoring the previous local stack revision and restarting its container. Do not restore continuous restart-loop behavior; use a deliberate schedule if retaining the local runner. Do not delete retained appdata or revoke shared credentials until their usage is verified.

## Obie Bot author and avatar

The runner leaves gitAuthor unset so Renovate can discover the GitHub App identity. Upload the bot logo in GitHub App settings. New PRs should be attributed to the installed App bot, and new commits should use its discovered author identity unless a repository configuration overrides it. Existing commits and PR authors are not rewritten; the old renovate@theblaskies.com address may still use Gravatar in email-based clients.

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

- https://github.com/actions/create-github-app-token

- https://docs.renovatebot.com/security-and-permissions/
- https://docs.renovatebot.com/modules/platform/github/
- https://docs.renovatebot.com/docker/
- https://docs.renovatebot.com/getting-started/private-packages/
- https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
