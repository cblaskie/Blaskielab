# Traefik group authorization

Existing `pocketid-auth@file` remains unchanged. The new policies are opt-in; only the Whoami test router is migrated in this change.

| Middleware | ForwardAuth portal | Required Pocket ID group |
| --- | --- | --- |
| `auth-admin@file` | admin | infrastructure_admins |
| `auth-household@file` | main | household |
| `auth-family@file` | main | family |
| `auth-media@file` | main | media |
| `auth-library@file` | main | library |
| `auth-users@file` | main | users |

The chain overwrites the authorization condition before calling ForwardAuth and removes it before proxying to the application. The new gates do not trust client-supplied forwarded headers. Group checks use the authenticated session's claims; membership removals may not take effect until session expiry or revocation. This provides proxy access control, not application-level roles or a substitute for native authentication.

## Prerequisites

- Existing ForwardAuth v4 `main` and `admin` portals on the shared proxy network.
- Pocket ID group synchronization and appropriate OIDC client restrictions. Admin must allow only `infrastructure_admins`, with PKCE enabled in both ForwardAuth and Pocket ID.
- Do not commit the live ForwardAuth configuration or client secrets. They remain in local appdata.
- Retain LAN access while testing.

## Pilot deployment

After reviewing and merging, pull the Git-managed Traefik checkout mounted at `/etc/traefik/dynamic`. Ensure Traefik has loaded the new file via its file provider; no static configuration changes or Traefik restart are intended. Then redeploy only the Whoami stack in Komodo.

1. Open `https://whoami.theblaskies.com` in a private browser window. Expect an authentication redirect, not the Whoami response.
2. Authenticate as a member of `infrastructure_admins`. Expect HTTP 200 and Whoami's response. Its dedicated header middleware removes Cookie and Authorization headers from the upstream request after authentication so the diagnostic page does not echo these credentials.
3. Refresh within the existing portal session: expect HTTP 200 without a new prompt.
4. Test with an account outside `infrastructure_admins` in a separate browser session. Expect denial by Pocket ID or ForwardAuth, never the Whoami response.
5. Verify existing applications still behave normally.

No native application authorization, GeoIP filtering, production routes, webhook routes or MCP policies are changed.

## Rollback

Restore Whoami's original router middleware label (`pocketid-auth@file,pretty-errors@file`) and redeploy Whoami before removing the new dynamic middleware file. Do not delete the new file while any router references it. Remove any previous temporary test route separately after testing.
