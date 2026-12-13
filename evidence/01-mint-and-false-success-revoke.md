# 01 — Mint + false-success revoke (3/3 attempts, 2026-12-13)

Target: `https://trialvcstl8.jfrog.io` (Artifactory 7.182.0 rev 718200900)

Captures were made with `curl -w '%{http_code}'` / `-w '\nhttp=%{http_code}\n'`: status line and
response body were recorded; **full raw HTTP header blocks were not saved** (marked
`[NOT RECORDED]` where a header-level capture would be required). All bearer/refresh token values
and the account password are `REDACTED`.

## Step 1 — Mint a short-lived token (attempt 1 of 3, 2026-12-13 17:54:20 UTC)

Command (verbatim, from the recorded evidence script `scripts/mint.sh`):

```bash
curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -u 'last0ne@wearehackerone.com:REDACTED' \
  https://trialvcstl8.jfrog.io/artifactory/api/security/token \
  --data-urlencode 'grant_type=client_credentials' \
  --data-urlencode 'username=last0ne@wearehackerone.com' \
  --data-urlencode 'scope=api:*' \
  --data-urlencode 'audience=jfrt@*' \
  --data-urlencode 'expires_in=3600' \
  --data-urlencode 'refreshable=true'
```

Response: **HTTP 200**. The capture tooling deliberately truncated the body — it printed 24-character
prefixes of `access_token` and `refresh_token` (credential material, not reproduced) plus the
remaining non-secret fields. Full verbatim body: `[NOT RECORDED]`. Recorded result: the mint
succeeded and returned an `access_token` (expiry `expires_in = 3600` s) and a `refresh_token`.

## Step 2 — Prove the token works BEFORE revocation

Command (verbatim, `scripts/use.sh`):

```bash
curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -H 'Authorization: Bearer REDACTED' \
  'https://trialvcstl8.jfrog.io/artifactory/api/system/version' \
  -o /tmp/body.txt -w '%{http_code}'
```

Response: **HTTP 200** (live token; body = instance version JSON, written to a scratch file by the
capture script — verbatim body `[NOT RECORDED]`, status recorded).

## Step 3 — Revoke it. The endpoint reports SUCCESS.

Command (verbatim, `scripts/revoke.sh`):

```bash
curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -u 'last0ne@wearehackerone.com:REDACTED' -X POST \
  https://trialvcstl8.jfrog.io/artifactory/api/security/token/revoke \
  --data-urlencode 'token=REDACTED' -w '\nhttp=%{http_code}\n'
```

Response (verbatim, attempt 1, 17:54:20 UTC; headers `[NOT RECORDED]`):

```
Token revoked
http=200
```

Identical false-success result on attempts 2 and 3:

| attempt | revoke timestamp (UTC) | response |
|---|---|---|
| 1 | 2026-12-13 17:54:20 | `Token revoked` / http=200 |
| 2 | 2026-12-13 17:58:20 | `Token revoked` / http=200 |
| 3 | 2026-12-13 18:02:13 | `Token revoked` / http=200 |

## Step 4 — Use the "revoked" token immediately and for minutes afterwards

Same command as Step 2 (`GET /artifactory/api/system/version` with the revoked bearer), repeated.

| attempt | samples after revoke | result (HTTP status) |
|---|---|---|
| 1 | t+0 / +15 / +40 / +300 s | **200 every sample** |
| 2 | t+0 / +15 / +40 / +100 / +240 s | **200 every sample** |
| 3 | t+0 / +15 / +40 / +100 / +240 s | **200 every sample** |

The revoked token kept authenticating until its own 1 h expiry — it was never killed by the revoke.

## Step 5 — Revoke it a SECOND time. Now the platform states the truth.

Same command as Step 3, run again against the same token.

Response (verbatim, all 3 attempts; expiry/issued timestamps vary per token; headers `[NOT RECORDED]`):

```
{"errors":[{"status":400,"message":"HTTP response status 400:Failed to execute revoke token with error
Token not revocable. Token expirationTimeMillis: 1797188054000, issuedAtMillis: 1797184454000,
revocableExpiryThresholdMillis: 21600000, refreshable: false"}]}
http=400
```

The second call returns **400 `Token not revocable`** — the control plane knows this token is not
revocable — while the first call returned **200 `Token revoked`** for the same token.
