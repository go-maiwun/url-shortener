#!/bin/bash
# Labs 2b and 2c only. Lab 1 has its own, shorter script in the lab guide.
# From lab 2d, Terraform uses user-data.sh.tftpl in the lab's folder instead.
# Paste this into the launch template under Advanced details, User data.
# Every new server runs it once, at first startup. Change only the settings block.
# Anyone who can view the launch template can read this, so never put database passwords here.
set -euo pipefail

REGION=us-east-1
REPOSITORY=url-shortener
TAG=latest

install -d -m 700 /etc/shortener
cat > /etc/shortener/app.env <<'END'
BASE_URL=https://CHANGE-ME
AUTH_MODE=key
CLASS_KEY=CHANGE-ME
DB_HOST=CHANGE-ME
DB_SECRET_ID=CHANGE-ME
END
echo "AWS_REGION=$REGION" >> /etc/shortener/app.env
chmod 600 /etc/shortener/app.env

# ---- Nothing to change below this line ----
if grep -n CHANGE-ME /etc/shortener/app.env; then echo "Fill in the settings block first"; exit 1; fi

# The NAT Gateway or IAM role can take a moment to be ready, so each step is retried.
retry() { for _ in $(seq 10); do "$@" && return; sleep 10; done; echo "Gave up on: $*"; return 1; }

retry dnf install -y -q docker
systemctl enable --now docker
sign_in() {
  local account; account=$(aws sts get-caller-identity --query Account --output text) || return 1
  REGISTRY=$account.dkr.ecr.$REGION.amazonaws.com
  aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"
}
retry sign_in
IMAGE=$REGISTRY/$REPOSITORY:$TAG
retry docker pull -q "$IMAGE"
docker rm -f app >/dev/null 2>&1 || true
docker run -d --name app --restart unless-stopped -p 8000:8000 --env-file /etc/shortener/app.env \
  --log-driver awslogs --log-opt awslogs-region="$REGION" \
  --log-opt awslogs-group=shortener --log-opt awslogs-create-group=true --log-opt mode=non-blocking "$IMAGE"
echo "The app is starting on port 8000"
