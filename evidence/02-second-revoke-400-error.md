# 02 — Second revoke returns 400 `Token not revocable` (verbatim bodies)

Captured on all three short-lived-token attempts on 2026-12-13. Full HTTP headers
`[NOT RECORDED]` (curl captures saved status + body only).

```
{"errors":[{"status":400,"message":"HTTP response status 400:Failed to execute revoke token with error
Token not revocable. Token expirationTimeMillis: 1797188054000, issuedAtMillis: 1797184454000,
revocableExpiryThresholdMillis: 21600000, refreshable: false"}]}
```

Fields in the platform's own error message:

| field | meaning |
|---|---|
| `Token expirationTimeMillis: 1797188054000` | when the token expires (1 h after issue) |
| `issuedAtMillis: 1797184454000` | issue time (exactly 3 600 000 ms before expiry) |
| `revocableExpiryThresholdMillis: 21600000` | the 6-hour threshold: tokens expiring sooner than this are classed non-revocable |
| `refreshable: false` | — |

**Why this matters:** the same token that produced this 400 produced `200 Token revoked` on the
FIRST call (see `01-mint-and-false-success-revoke.md`). The control plane's knowledge
("not revocable") and the response it returns on the first call ("Token revoked", HTTP 200)
contradict each other.
