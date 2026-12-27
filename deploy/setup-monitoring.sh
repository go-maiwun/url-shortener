#!/bin/bash
# Lab 1: installs the CloudWatch agent, so CloudWatch can see memory and disk space.
#
#   sudo ./deploy/setup-monitoring.sh
#
# EC2 already reports CPU, network and status checks by itself. It can't see inside the
# operating system, so memory and disk space need a small program running on the server.
# Safe to run again.
set -euo pipefail
trap 'echo; echo "STOPPED at line $LINENO. Fix the problem shown above, then run the script again."' ERR
[[ $EUID -eq 0 ]] || { echo "Run this with sudo."; exit 1; }

AGENT=${AGENT_DIR:-/opt/aws/amazon-cloudwatch-agent}
SETTINGS=$AGENT/etc/shortener.json
LOG=$AGENT/logs/amazon-cloudwatch-agent.log
step() { echo; echo "==> $*"; }

step "1/3 Installing the CloudWatch agent"
[[ -x $AGENT/bin/amazon-cloudwatch-agent-ctl ]] || dnf install -y -q amazon-cloudwatch-agent

step "2/3 Choosing what to measure"
# Two measurements, once a minute. Each one counts as a custom metric, and 10 are free.
# InstanceId is added to both, so you can tell which server they came from.
mkdir -p "$(dirname "$SETTINGS")"
cat > "$SETTINGS" <<'END'
{
  "agent": { "metrics_collection_interval": 60 },
  "metrics": {
    "namespace": "CWAgent",
    "append_dimensions": { "InstanceId": "${aws:InstanceId}" },
    "metrics_collected": {
      "mem":  { "measurement": ["mem_used_percent"] },
      "disk": { "measurement": ["used_percent"], "resources": ["/"], "drop_device": true }
    }
  }
}
END

step "3/3 Starting the agent, then watching it for ${WAIT:=90} seconds"
[[ ! -f $LOG ]] || : > "$LOG"          # start with an empty log, so old errors don't confuse us
"$AGENT/bin/amazon-cloudwatch-agent-ctl" -a fetch-config -m ec2 -s -c "file:$SETTINGS" >/dev/null
systemctl enable amazon-cloudwatch-agent >/dev/null 2>&1 || true   # start again after a reboot
sleep "$WAIT"

STATUS=$("$AGENT/bin/amazon-cloudwatch-agent-ctl" -a status || true)
if [[ $STATUS != *'"status": "running"'* ]]; then
  echo "The agent is not running. Its last messages:"; tail -5 "$LOG"; exit 1
elif grep -qiE "AccessDenied|NoCredentialProviders|not authorized|no EC2 IMDS role|failed to refresh cached credentials" "$LOG"; then
  echo "The agent can't send its measurements. Check that the server's IAM role has the"
  echo "CloudWatchAgentServerPolicy permission, then run this script again."; exit 1
fi
echo
echo "Done. In CloudWatch, open All metrics, then CWAgent. You should see:"
echo "  mem_used_percent    memory in use"
echo "  disk_used_percent   disk space in use"
echo "New metrics can take a few minutes to appear."
