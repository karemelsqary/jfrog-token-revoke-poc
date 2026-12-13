# 05 — Reproduction notes, redaction, and no-working-path observation

## How the runs were executed

- Manual `curl`, ≤ 2 requests/second, every request carrying
  `User-Agent: security-researcher` and `X-HackerOne-Research: security-researcher`.
- Independent re-validation performed from zero (fresh tokens minted for each attempt), 3/3
  reproduced for the false-success revoke, plus the admin-token impact test.
- Captures recorded HTTP status + response body via curl `-w`; full raw header blocks were not
  saved and are marked `[NOT RECORDED]` in the evidence files. Nothing has been reconstructed.

## Redaction applied in this repository

- `access_token`, `refresh_token`, `Authorization: Bearer …`, `Cookie:` values and the account
  password are replaced with `REDACTED`. Key names preserved.
- Token IDs shortened to their first UUID segment where the value is an identifier.

## No working revocation path exists for short-lived tokens

| token | revoke path tried | control-plane result | data-plane result |
|---|---|---|---|
| UI-minted 1 h, `refreshable=true` | `DELETE /ui/api/v1/access/api/v1/tokens/{id}` → 200, then 204 | removed from token list; refresh grant 401 `invalid_grant` | **200 continuously t+0 → t+370 s** (6+ min, never died) |
| UI-minted 8 h, `refreshable=true` | same DELETE → 200 | removed | died ≈ t+62 s (one flap 200 @ t+167 s) |
| `/artifactory`-minted 1 h | `POST /artifactory/api/security/token/revoke` → 200 `Token revoked` | 2nd revoke 400 `Token not revocable` | **200 for the token's full 1 h lifetime** |

Also: tokens minted via `/artifactory/api/security/token` do **not** appear in
`GET /ui/api/v1/access/api/v1/tokens` at all (only UI-created and session tokens are listed), so for
those tokens the Access `DELETE /access/api/v1/tokens/{id}` path is not even addressable —
`POST /artifactory/api/security/token/revoke` is the only lever, and for short-lived tokens it is a
false success.

## Long-window confirmation (lane poller, same day, 1 h token)

Continuous 120 s-interval poll of a revoked 1 h token on `GET /artifactory/api/system/version`
(lane evidence `/tmp/s90revokewatch.log` and `/tmp/s90revokewatch2.log`):

- Run 1: `200` at t+0 through t+3017 s — **`401` only at t+3258 s** (54 min; the token's own expiry)
- Run 2: `200` at t+0 through t+3012 s — **`401` only at t+3133 s** (52 min)

Both runs: the only thing that stopped the revoked token was its own expiry, ~52–54 minutes after
the successful `Token revoked` response.
