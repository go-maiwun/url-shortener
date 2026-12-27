#!/bin/bash
# Lab 1, session 1c: prepares a clean server, so you can create an AMI from it.
#
#   sudo ./deploy/bake.sh
#
# Everything a new server needs is put on the disk now, so later servers don't have to
# download and build it. Run this on a temporary server. NEVER run lab1-setup.sh there:
# that would put your passwords and data into every server made from the image.
set -euo pipefail
trap 'echo; echo "STOPPED at line $LINENO. Fix the problem shown above, then run the script again."' ERR
[[ $EUID -eq 0 ]] || { echo "Run this with sudo."; exit 1; }
cd "$(dirname "$0")/.."

SETTINGS=${SETTINGS_DIR:-/etc/shortener}
AGENT=${AGENT_DIR:-/opt/aws/amazon-cloudwatch-agent}
step() { echo; echo "==> $*"; }

step "1/4 Installing Docker"
command -v docker >/dev/null || dnf install -y -q docker
systemctl enable --now docker

step "2/4 Checking that this server holds no secrets or data"
FOUND=()
[[ ! -e $SETTINGS ]] || FOUND+=("$SETTINGS, which holds the class key and the database password")
VOLUMES=$(docker volume ls -q)
[[ -z $VOLUMES ]] || FOUND+=("Docker volumes, which can hold links and certificates: ${VOLUMES//$'\n'/, }")
CONTAINERS=$(docker ps -aq)
[[ -z $CONTAINERS ]] || FOUND+=("Docker containers, which remember the settings they were started with")
for KEYS in /root/.aws/credentials /home/*/.aws/credentials; do
  [[ ! -e $KEYS ]] || FOUND+=("$KEYS, which holds AWS access keys")
done
if [[ ${#FOUND[@]} -gt 0 ]]; then
  echo "DO NOT create an image from this server. It holds:"
  printf '  - %s\n' "${FOUND[@]}"
  echo "Launch a new temporary server, and run only this script on it."
  exit 1
fi
echo "Clean."

step "3/4 Building the app image and downloading Postgres and Caddy"
docker build -q -t url-shortener .
docker pull -q postgres:17             # the same versions that lab1-setup.sh runs
docker pull -q caddy:2

step "4/4 Installing the CloudWatch agent"
# Installed but not started. Each new server starts it with setup-monitoring.sh.
[[ -x $AGENT/bin/amazon-cloudwatch-agent-ctl ]] || dnf install -y -q amazon-cloudwatch-agent

echo
echo "Ready to bake. In the EC2 console, select this server and choose"
echo "Actions, Image and templates, Create image."
