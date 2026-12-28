#!/bin/sh
# A disposable Dovecot + Postfix on 127.0.0.1, for the end-to-end tests.
# IMAP 10143 (plain), 10993 (TLS, self-signed). SMTP 10587 (plain + AUTH). Users: ada and bob, password "pw".
set -eu
name=bloodmail-test-mail
docker rm -f "$name" >/dev/null 2>&1 || true
docker run -d --name "$name" -p 127.0.0.1:10143:143 -p 127.0.0.1:10993:993 -p 127.0.0.1:10587:587 \
  -v "$(cd "$(dirname "$0")" && pwd)/setup.sh:/setup.sh:ro" alpine:latest sh /setup.sh >/dev/null
i=0
until docker logs "$name" 2>&1 | grep -q READY; do
  i=$((i + 1)); [ $i -gt 120 ] && { docker logs "$name" 2>&1 | tail -30; exit 1; }
  sleep 1
done
echo ready
