#!/bin/bash
# Lab 4c: is the database version in our code offered for both RDS and Aurora?
# The links can only move to the same version or a newer one, and Aurora gets each version later.
# It only looks, and never changes anything.
#
#   ./deploy/check-database-version.sh
set -euo pipefail
export AWS_PAGER="" AWS_REGION=us-east-1
cd "$(dirname "$0")/.."

OURS=$(sed -n 's/.*postgres_version = "\(.*\)".*/\1/p' terraform/lab-4/database.tf)

# Every 17.x version that a database engine is offered in, one on each line.
versions() {
  aws rds describe-db-engine-versions --engine "$1" --output text \
    --query "DBEngineVersions[].EngineVersion" | tr '\t' '\n' | grep -E "^${OURS%%.*}\.[0-9]+$" | sort -uV
}
RDS=$(versions postgres) AURORA=$(versions aurora-postgresql)
BOTH=$(comm -12 <(sort <<<"$RDS") <(sort <<<"$AURORA") | sort -V | tail -1)

echo "Our code asks for:   $OURS"
echo "Newest for RDS:      $(tail -1 <<<"$RDS")"
echo "Newest for Aurora:   $(tail -1 <<<"$AURORA")"
if grep -qxF "$OURS" <<<"$RDS" && grep -qxF "$OURS" <<<"$AURORA"; then
  echo "ok     Both offer $OURS, so the links can move"
else
  echo "WRONG  Not both offer $OURS. Before you build anything, change postgres_version to $BOTH"
  echo "       in terraform/lab-2/database.tf, lab-3/database.tf and lab-4/database.tf"
  exit 1
fi
