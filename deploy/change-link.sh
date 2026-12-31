#!/bin/bash
# Lab 3b: changes where a link goes, in the database only. The cache is not told.
# This is how somebody would correct a wrong link by hand.
#
#   ./deploy/change-link.sh SHORT-CODE https://NEW-ADDRESS     change it in the database
#   ./deploy/change-link.sh SHORT-CODE --forget                remove it from the cache
#
# SHORT-CODE is the last part of a short link, such as aB3xK9p. It is not your class key.
#
# Run it in CloudShell. Only the app servers can reach the database, so it asks one of
# them to do the work, through Systems Manager.
set -euo pipefail
export AWS_PAGER="" AWS_REGION=us-east-1

CODE=${1:-} NEW=${2:-}
[[ $CODE =~ ^[A-Za-z0-9]{7}$ ]] || { echo "Usage: $0 SHORT-CODE https://NEW-ADDRESS   (or --forget). SHORT-CODE is the last 7 characters of a short link, not your class key."; exit 1; }
[[ $NEW == --forget || $NEW =~ ^https?://[A-Za-z0-9./?=\&%_~:#+,@-]+$ ]] || { echo "The new address must start with http:// or https://"; exit 1; }

SERVER=$(aws ec2 describe-instances --query "Reservations[].Instances[].InstanceId | [0]" --output text \
  --filters "Name=tag:Name,Values=shortener-app" "Name=instance-state-name,Values=running")
[[ $SERVER == i-* ]] || { echo "No app server is running"; exit 1; }

# This small program runs inside the app's own container, with the app's own settings.
PROGRAM=$(base64 -w0 <<'END'
import asyncio, os
from app.cache import Cache
from app.storage import open_store

async def main():
    code, new = os.environ["CODE"], os.environ["NEW"]
    if new == "--forget":
        cache = Cache()
        if not cache.client:
            print("There is no cache")
        elif await cache.client.delete(f"link:{code}"):
            print("The cache has forgotten this link")
        else:
            print("The link was not in the cache")
        await cache.close()
        return
    store = await open_store()
    done = await store.pool.execute("UPDATE links SET url = $2 WHERE code = $1", code, new)
    print(f"The database now says: {new}" if done == "UPDATE 1" else "There is no such link")
    await store.close()

asyncio.run(main())
END
)
COMMAND=$(aws ssm send-command --instance-ids "$SERVER" --document-name AWS-RunShellScript \
  --parameters "{\"commands\":[\"echo $PROGRAM | base64 -d | docker exec -i -e CODE='$CODE' -e NEW='$NEW' app python -\"]}" \
  --query Command.CommandId --output text)
aws ssm wait command-executed --command-id "$COMMAND" --instance-id "$SERVER" || true
aws ssm get-command-invocation --command-id "$COMMAND" --instance-id "$SERVER" \
  --query "[StandardOutputContent,StandardErrorContent]" --output text
