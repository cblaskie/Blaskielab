# SparkyFitness on Vault

Komodo runs `stacks/apps/sparkyfitness/docker-compose.yaml`. Traefik serves https://fitness.theblaskies.com through the existing tunnel and LAN. The sign-in page is public. SparkyFitness handles authentication directly, including mobile SSO and API traffic.

## Switch the existing installation

1. Keep the current restricted deployment running. Preserve its database password, encryption key and Better Auth secret. Back up the database before the switch.
2. In Pocket ID create a dedicated confidential OIDC client named SparkyFitness. Restrict the client to the intended admin's group initially. Permit only this exact callback URL.

   `https://fitness.theblaskies.com/api/auth/sso/callback/pocket-id`

3. Ensure there is a local account with the same email as the verified Pocket ID account. On an empty installation with the old IP restriction still active, signup enabled and SMTP off, run `bash bootstrap-admin.sh` from this directory on Vault **before** redeploying. The script uses the local application signup endpoint, discards a random password and checks the account count. It refuses an existing user table with any accounts. If an account already exists, verify ownership and its email before proceeding. Do not enable public signup on the unrestricted route.
4. In the Komodo stack environment, remove FITNESS_ALLOWED_CIDRS and SPARKY_FITNESS_DISABLE_SIGNUP. Set SPARKY_FITNESS_ADMIN_EMAIL to the exact account email, plus SPARKY_FITNESS_OIDC_CLIENT_ID and SPARKY_FITNESS_OIDC_CLIENT_SECRET from Pocket ID. Keep secrets out of Git. The specified existing user receives admin privileges at startup. Only provisioned users can sign in.
5. Stop the old stack before starting the updated stack to prevent the new public route reaching the old signup-enabled backend. Pull the reviewed revision, deploy and check all three health states. Verify the Pocket ID button in a private window, admin access after login and no public signup. Test mobile SSO using the same server URL. For additional users, provision accounts through the app's invite flow and authorize them in Pocket ID.
6. If authentication fails, stop the stack and check the issuer, exact callback, credentials and email match. Restore the previous revision only with its IP restriction configured and signup disabled. Never reset a database or regenerate secrets to fix login.

## Storage and fresh installs

Stop the stack before changing the mount. Keep the existing Komodo secrets and preserve the original data on every disk. The new bind mount does not migrate any files. An empty target will initialize a new database. If data matters, restore a verified backup first. Do not merge fragments of a live cluster or copy individual control files. For PostgreSQL 18 the restored cluster should have its PG_VERSION under /mnt/cache/databases/sparkyfitness/18/docker. Compose requires an existing host directory to guard against accidental initialization.

For a completely new installation, prepare the cache-only databases share, proxy_net and an empty /mnt/cache/databases/sparkyfitness directory. Generate unique secrets for the database password and API encryption key with separate runs of `openssl rand -hex 32` and for Better Auth with `openssl rand -base64 32`. Provision the first account on an isolated signup-enabled instance before enabling the public route. Back up database dumps, uploads and secrets off Vault.

[Upstream authentication settings](https://codewithcj.github.io/SparkyFitness/install/environment-variables)
