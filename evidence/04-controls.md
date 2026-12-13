# 04 — Controls and differentials

All run 2026-12-13 against `https://trialvcstl8.jfrog.io`. Full HTTP headers `[NOT RECORDED]`
(curl status + body captures). Token values and the password are `REDACTED`.

## Control A — the endpoints are authenticated (garbage bearer)

```bash
curl -s -H 'Authorization: Bearer garbage.token.here' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  'https://trialvcstl8.jfrog.io/artifactory/api/system/version'
```

Response: **HTTP 401** — `Props Authentication Token not found`
So the 200s the revoked token kept getting are real acceptance, not an open endpoint.

## Control B — the platform KNOWS the short-lived token was revoked (refresh grant)

```bash
curl -s -X POST 'https://trialvcstl8.jfrog.io/artifactory/api/security/token' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -u 'last0ne@wearehackerone.com:REDACTED' \
  --data-urlencode 'grant_type=refresh_token' \
  --data-urlencode 'refresh_token=REDACTED'
```

Response AFTER the revoke: **HTTP 401** — `invalid_grant` / `access token is required.`
The refresh grant IS invalidated by the revoke while the access token stays usable.
And on the Access path, use of the deleted token returns
**`401 Token failed verification: revoked`** — an explicit platform statement that the
credential is revoked, while the Artifactory data plane honours it.

## Control C — 8-hour token (ABOVE the 6 h threshold): revocation works

Mint `expires_in=28800` via `POST /artifactory/api/security/token`, then revoke
(`POST /artifactory/api/security/token/revoke`):

| step | result |
|---|---|
| use before revoke | 200 |
| revoke | **200 `Token revoked`** (2026-12-13 18:06:04 UTC) |
| use at t+0 … +60 s | 200 |
| use at **t+75 s** | **401 — token dead** |
| 2nd revoke | **200 `Token not found`** (it really was removed) |

This is the 1 h-vs-8 h differential proving the platform CAN revoke and chooses not to below the
threshold — the failure mode is specific to short-lived tokens.

## Secondary observation — non-deterministic enforcement above the threshold

The 8 h token flapped after death:

```
t+150 s → 200
t+180 s → 200
18:09:19 → 200
18:09:23 → 401
18:09:27 → 200
18:09:34 → 401
18:09:54 → 200
18:09:58 → 200
```

Confirmed again on the 7 h admin token (flapped 200 at t+92 / +122 / +137 / +152 s after a t+62 s
death). Revocation above the threshold propagates in ~60–75 s but is intermittently ignored for
2+ minutes — consistent with a multi-node / data-plane cache. Reported as a secondary observation,
not a separate issue.

## Who can mint the dangerous token (privilege bound)

| principal | `applied-permissions/admin` scope | `api:*` self scope |
|---|---|---|
| low-priv user (`lpkarem`) via `/artifactory` mint | **400** `Unaccepted scope` | 200 (900 s) |
| low-priv user via UI Access path | **403 FORBIDDEN** | — |
| admin via `/artifactory` mint | **400** `Unaccepted scope` | 200 |
| admin via UI Access path | **200** | 200 |

The admin-scope variant requires an admin to have minted it — which is precisely the highest-value
revocation scenario (admins mint short-lived tokens for CI/automation so they expire quickly "for
safety"). Low-priv users are affected at their own scope: they can mint a 900 s `api:*` token that
no revocation path can kill.
