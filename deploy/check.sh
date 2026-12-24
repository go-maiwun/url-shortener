#!/bin/bash
# Checks that the app works from the outside, the way a visitor sees it.
#
#   ./deploy/check.sh YOUR-DOMAIN
DOMAIN=${1:?Usage: $0 YOUR-DOMAIN}
FAILED=0
ok()  { echo "  OK    $*"; }
bad() { echo "  FAIL  $1"; echo "        $2"; FAILED=1; }

if ADDRESS=$(getent ahostsv4 "$DOMAIN" | awk 'NR==1{print $1}') && [[ -n $ADDRESS ]]; then
  ok "DNS: $DOMAIN points to $ADDRESS"
else
  bad "DNS: $DOMAIN has no address" "Check the A record in Route 53 and the name servers you sent your instructor."
fi

# -k because a practice certificate is not trusted. The certificate is checked separately below.
for _ in $(seq "${TRIES:-30}"); do
  HEALTH=$(curl -sk --max-time 5 "https://$DOMAIN/healthz")
  [[ $HEALTH == *'"ok"'* ]] && break
  sleep 2
done
if [[ $HEALTH == *'"ok"'* ]]; then
  ok "App: answering on https://$DOMAIN"
  HEADERS=$(curl -sk --max-time 5 -D - -o /dev/null "https://$DOMAIN/healthz" | tr -d '\r')
  SERVER=$(awk -F': ' 'tolower($1)=="x-instance-id"{print $2}' <<< "$HEADERS")
  ZONE=$(awk -F': ' 'tolower($1)=="x-zone"{print $2}' <<< "$HEADERS")
  if [[ $SERVER == i-* ]]; then ok "Server: $SERVER in $ZONE"
  else bad "Server: the app can't read its instance ID" "Set the metadata response hop limit to 2. In lab 1, then run: sudo docker restart app"; fi
  if curl -s --max-time 5 -o /dev/null "https://$DOMAIN/healthz"; then ok "HTTPS: the certificate is trusted"
  else bad "HTTPS: the certificate is not trusted" "Expected with TEST_CERT=1. Lab 1: run sudo docker logs caddy. Later labs: check the ACM certificate."; fi
else
  bad "App: no answer on https://$DOMAIN" "Check that the security group allows ports 80 and 443. Lab 1: run sudo docker ps -a. Later labs: check the target group's health."
fi

echo
if [[ $FAILED -eq 0 ]]; then echo "Everything works. Open https://$DOMAIN"
else echo "Fix the lines marked FAIL, then run: ./deploy/check.sh $DOMAIN"; exit 1; fi
