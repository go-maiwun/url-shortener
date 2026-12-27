#!/bin/bash
# Lab 1: runs the app, Postgres and Caddy (for HTTPS) on one EC2 server.
#
#   sudo ./deploy/lab1-setup.sh YOUR-DOMAIN CLASS-KEY
#
# Safe to run again: links and the database password are kept.
# Add TEST_CERT=1 before the script name to use a practice certificate:
#   sudo TEST_CERT=1 ./deploy/lab1-setup.sh YOUR-DOMAIN CLASS-KEY
set -euo pipefail
trap 'echo; echo "STOPPED at line $LINENO. Fix the problem shown above, then run the script again."' ERR

DOMAIN=${1:-}; CLASS_KEY=${2:-}
REGION=${AWS_REGION:-us-east-1}
SETTINGS=/etc/shortener
step() { echo; echo "==> $*"; }

[[ $EUID -eq 0 ]] || { echo "Run this with sudo."; exit 1; }
[[ -n $DOMAIN && -n $CLASS_KEY ]] || { echo "Usage: sudo $0 YOUR-DOMAIN CLASS-KEY"; exit 1; }
[[ $DOMAIN != *[/:]* ]] || { echo "Give only the name, such as maria.example.com, without https://"; exit 1; }
cd "$(dirname "$0")/.."

step "1/5 Installing Docker"
command -v docker >/dev/null || dnf install -y -q docker
systemctl enable --now docker

step "2/5 Building the app image (a few minutes the first time)"
docker build -q -t url-shortener .

if [[ -z ${NO_CLOUDWATCH:-} ]]; then
  # Creating the log group also proves that the server has the right IAM role.
  RESULT=$(aws logs create-log-group --log-group-name shortener --region "$REGION" 2>&1) ||
    [[ $RESULT == *ResourceAlreadyExists* ]] || {
      echo "$RESULT"
      echo "The server can't write logs. Check that it has its IAM role, with the"
      echo "CloudWatchAgentServerPolicy permission. A role you just added can take a few minutes to work."
      false; }
fi

step "3/5 Saving settings in $SETTINGS"
install -d -m 700 $SETTINGS
[[ -f $SETTINGS/db-password ]] || (umask 077; openssl rand -hex 16 > $SETTINGS/db-password)
DB_PASSWORD=$(cat $SETTINGS/db-password)
(umask 077
cat > $SETTINGS/app.env <<END
BASE_URL=https://$DOMAIN
CLASS_KEY=$CLASS_KEY
DB_HOST=postgres
DB_PASSWORD=$DB_PASSWORD
AWS_REGION=$REGION
END
cat > $SETTINGS/postgres.env <<END
POSTGRES_USER=shortener
POSTGRES_PASSWORD=$DB_PASSWORD
POSTGRES_DB=shortener
END
{ [[ -z ${TEST_CERT:-} ]] || printf '{\n  acme_ca https://acme-staging-v02.api.letsencrypt.org/directory\n}\n'
  printf '%s {\n  reverse_proxy app:8000\n}\n' "$DOMAIN"; } > $SETTINGS/Caddyfile)

step "4/5 Starting Postgres, the app and Caddy"
# A private network inside the server. Containers on it can find each other by name.
docker network inspect shortener >/dev/null 2>&1 || docker network create shortener >/dev/null
# Stop politely first, so the app can save its last clicks.
docker stop caddy app >/dev/null 2>&1 || true
docker stop postgres >/dev/null 2>&1 || true
docker rm caddy app postgres >/dev/null 2>&1 || true
# The database lives in a Docker volume on the EBS disk, outside the container.
docker run -d --name postgres --network shortener --restart unless-stopped \
  --env-file $SETTINGS/postgres.env -v shortener-data:/var/lib/postgresql/data postgres:17 >/dev/null
# Docker sends the app's logs straight to CloudWatch.
LOGS=(--log-driver awslogs --log-opt awslogs-region="$REGION"
      --log-opt awslogs-group=shortener --log-opt awslogs-create-group=true --log-opt mode=non-blocking)
[[ -z ${NO_CLOUDWATCH:-} ]] || LOGS=()
docker run -d --name app --network shortener --restart unless-stopped \
  --env-file $SETTINGS/app.env "${LOGS[@]}" url-shortener >/dev/null
# Only Caddy uses -p, so it is the only container that the internet can reach.
docker run -d --name caddy --network shortener --restart unless-stopped -p 80:80 -p 443:443 \
  -v $SETTINGS/Caddyfile:/etc/caddy/Caddyfile:ro -v caddy-data:/data caddy:2 >/dev/null

step "5/5 Checking"
exec ./deploy/check.sh "$DOMAIN"
