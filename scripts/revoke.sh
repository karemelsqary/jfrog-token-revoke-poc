#!/bin/bash
# Revoke the token minted by mint.sh (saved at /tmp/t.tok).
# FIRST call returns 200 "Token revoked" for a short-lived token; SECOND call returns
# 400 "Token not revocable ... revocableExpiryThresholdMillis: 21600000".
# Placeholders: ADMIN_USER / ADMIN_PASS / YOUR-INSTANCE.
U='ADMIN_USER'; P='ADMIN_PASS'
T=$(cat /tmp/t.tok)
curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -u "$U:$P" -X POST https://YOUR-INSTANCE.jfrog.io/artifactory/api/security/token/revoke \
  --data-urlencode "token=$T" -w '\nhttp=%{http_code}\n'
