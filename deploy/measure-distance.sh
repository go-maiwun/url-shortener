#!/bin/bash
# Lab 4a: measures how long your site takes to answer, from wherever you run it.
# Run it in CloudShell in a Region that is far away, before and after you add CloudFront.
#
#   ./deploy/measure-distance.sh maria.example.com SHORT-CODE
#
# SHORT-CODE is the last part of a short link, such as aB3xK9p. It is not your class key.
# It opens each address 10 times, always with a new connection, and shows the middle result.
set -euo pipefail

SITE=${1:-} CODE=${2:-} TRIES=10
SITE=${SITE#https://} SITE=${SITE%%/*}
[[ -n $SITE && $CODE =~ ^[A-Za-z0-9]{7}$ ]] || { echo "Usage: $0 YOUR-ADDRESS SHORT-CODE. SHORT-CODE is the last 7 characters of a short link, not your class key."; exit 1; }

measure() {
  local name=$1 path=$2 expected=$3 headers status times server
  headers=$(mktemp)
  # The first visit is not counted. It gives CloudFront the chance to make its copy.
  status=$(curl -sS -m 20 -o /dev/null -w "%{http_code}" "https://$SITE$path") || true
  [[ $status != 403 ]] || { echo "https://$SITE$path answered 403. WAF is blocking you, perhaps after a load test. Wait two minutes, and try again."; exit 1; }
  [[ $status == "$expected" ]] || { echo "https://$SITE$path answered $status, not $expected. Check the address and the short code."; exit 1; }
  times=$(for _ in $(seq $TRIES); do
    curl -sS -m 20 -o /dev/null -D "$headers" -w "%{time_appconnect} %{time_total}\n" "https://$SITE$path"
  done)
  # Only CloudFront sends x-amz-cf-pop. Its first letters are the code of a nearby airport.
  server=$(tr -d '\r' < "$headers" | awk -F': ' 'tolower($1)=="x-amz-cf-pop"{print "CloudFront in " substr($2,1,3)}')
  if tr -d '\r' < "$headers" | grep -qi "^x-cache: hit"; then server="$server, from its own copy"; fi
  printf "%-12s %14s %14s   %s\n" "$name" "$(middle 1 <<< "$times") ms" "$(middle 2 <<< "$times") ms" "${server:-your Region}"
  rm -f "$headers"
}

# The value in the middle, in milliseconds. One slow try does not change it much.
middle() { awk -v c="$1" '{print $c * 1000}' | sort -n | awk '{v[NR]=$1} END {printf "%.0f", v[int((NR + 1) / 2)]}'; }

echo "From ${AWS_REGION:-this computer} to $SITE, the middle of $TRIES tries:"
echo
printf "%-12s %14s %14s   %s\n" "" "Connected in" "Finished in" "First contact"
measure "Web page" /app/index.html 200
measure "Short link" "/$CODE" 302
