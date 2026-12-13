# JFrog Artifactory — token revocation returns `200 Token revoked` while short-lived tokens stay valid

Public evidence package for a HackerOne report on JFrog Artifactory (trial instance
`trialvcstl8.jfrog.io`, Artifactory 7.182.0 rev 718200900).

**Defect (one sentence):** `POST /artifactory/api/security/token/revoke` returns HTTP **200** with the
body **`Token revoked`** for any access token whose expiry is below the 6-hour
`revocable-expiry-threshold` (21600 s) — while the token remains fully valid until its own expiry,
including a `DELETE /access/api/v1/tokens/{id}` revocation that Access itself confirms
(`401 Token failed verification: revoked`).

## Documented contract violated

JFrog's own documentation defines what a caller receives for a non-revocable token — an **error**,
not success:

1. https://jfrog.com/help/r/artifactory-how-to-resolve-http-400-error-when-revoking-identity-access-token
   — states that for a non-revocable token "since it is not revocable, you would receive **400**
   response", and documents the config `token.revocation.revocable-expiry-threshold: 21600`
   (seconds). The page makes **no** mention of a success response being returned for a non-revocable
   token.
2. https://docs.jfrog.com/administration/reference/revoketokenbyvalue — documents the error form
   `Not Found - Token not found or not revocable`.

Non-revocability of short-lived tokens is **by design and is not disputed here**. The defect is that
the first revoke call **reports success** where the documented contract is an error, so an operator
believes a compromised credential is dead when it is not.

## Reproduction summary (independent re-validation, 2026-12-13, 3/3 reproduced)

Short-lived token (1 h), minted via `POST /artifactory/api/security/token`:

| attempt | mint | pre-revoke use | revoke (1st) | post-revoke use | revoke (2nd) |
|---|---|---|---|---|---|
| 1 | 200 | 200 | **200 `Token revoked`** (17:54:20Z) | **200** @ t+0/+15/+40/**+300 s** | **400** |
| 2 | 200 | 200 | **200 `Token revoked`** (17:58:20Z) | **200** @ t+0/+15/+40/+100/**+240 s** | **400** |
| 3 | 200 | 200 | **200 `Token revoked`** (18:02:13Z) | **200** @ t+0/+15/+40/+100/**+240 s** | **400** |

Second-revoke error body (verbatim, proves the control plane knows the token is not revocable):

```
{"errors":[{"status":400,"message":"HTTP response status 400:Failed to execute revoke token with error
Token not revocable. Token expirationTimeMillis: 1797188054000, issuedAtMillis: 1797184454000,
revocableExpiryThresholdMillis: 21600000, refreshable: false"}]}
```

## The decisive impact test — revoked ADMIN token keeps admin read + write

A 15-minute token minted with `scope=applied-permissions/admin` via the UI Access path
(`POST /ui/api/v1/access/api/v1/tokens`), then **successfully deleted**
(`DELETE /ui/api/v1/access/api/v1/tokens/{id}` → 204, token absent from the token list, Access later
answering `401 Token failed verification: revoked`):

| step | result |
|---|---|
| pre-revoke `GET /artifactory/api/users` | **200**, 5 users — token IS admin-capable |
| `DELETE /ui/api/v1/access/api/v1/tokens/{id}` | **204** |
| repeat `DELETE` (control) | **204** |
| token in `GET /ui/api/v1/access/api/v1/tokens` list | **absent** |
| `GET /artifactory/api/users` at t+2 … t+420 s | **200 every sample, zero 401s** (7 min of a 15 min lifetime) |
| **`PUT /artifactory/api/security/users/s90valtest`** | **`201 Created`** — full admin WRITE |

The revoked-and-tombstoned short-lived ADMIN token retained full admin READ + WRITE for its entire
lifetime. Test user `s90valtest` was deleted afterwards; the tenant was restored to its prior state.

## Controls (prove this is not normal behaviour)

| control | result |
|---|---|
| garbage bearer on `/artifactory/api/system/version` | **401** `Props Authentication Token not found` |
| `grant_type=refresh_token` with the revoked token's refresh_token | **401** `invalid_grant` / `access token is required.` |
| 8 h token (above the 6 h threshold), same revoke | revoke 200 `Token revoked`, dead at **t+75 s**, 2nd revoke 200 `Token not found` |

The refresh grant **is** invalidated and the 8 h token **is** killed — the platform can revoke, and
it knows the short-lived token was revoked, while the Artifactory data plane keeps honouring it.

## Secondary observation — non-deterministic enforcement above the threshold

The 8 h token flapped after death: `t+150 s 200`, `t+180 s 200`, then alternating
`200/401/200/401/200/200` between 18:09:19 and 18:09:58 UTC. Revocation above the threshold
propagates in ~60–75 s but is intermittently ignored for 2+ minutes (multi-node / data-plane cache).
Reported here as a secondary observation only.

## Files

- `evidence/01-mint-and-false-success-revoke.md` — mint + revoke false-success captures (3 attempts)
- `evidence/02-second-revoke-400-error.md` — verbatim 400 `Token not revocable` bodies
- `evidence/03-post-revoke-admin-read-write.md` — the 7-minute admin-read poll + `201 Created` write
- `evidence/04-controls.md` — garbage bearer 401, refresh-grant 401, 8 h token differential
- `evidence/05-reproduction-notes.md` — how the runs were executed, redaction notes
- `scripts/` — the reproduction commands with `REDACTED` placeholders

All token values, Authorization headers, cookies and the account password are replaced with
`REDACTED`. Key names are preserved so the response structure remains provable.
