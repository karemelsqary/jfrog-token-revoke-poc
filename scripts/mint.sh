#!/bin/bash
# Mint a short-lived access token (1 h) via POST /artifactory/api/security/token
# Placeholders: replace ADMIN_USER / ADMIN_PASS with a valid admin account on your own test instance.
# Every request carried: User-Agent: security-researcher, X-HackerOne-Research: security-researcher
U='ADMIN_USER'; P='ADMIN_PASS'
RESP=$(curl -s -H 'User-Agent: security-researcher' -H 'X-HackerOne-Research: security-researcher' \
  -u "$U:$P" https://YOUR-INSTANCE.jfrog.io/artifactory/api/security/token \
  --data-urlencode 'grant_type=client_credentials' \
  --data-urlencode "username=$U" \
  --data-urlencode 'scope=api:*' \
  --data-urlencode 'audience=jfrt@*' \
  --data-urlencode 'expires_in=3600' \
  --data-urlencode 'refreshable=true')
echo "$RESP" | python3 -c "
import sys,json
d=json.load(sys.stdin)
t=d.get('access_token'); r=d.get('refresh_token')
open('/tmp/t.tok','w').write(t)
open('/tmp/t.refresh','w').write(r or '')
print('expires_in:',d.get('expires_in'),'scope:',d.get('scope'))
print('access_token: REDACTED (saved to /tmp/t.tok)')
"
