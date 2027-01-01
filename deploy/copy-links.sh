#!/bin/bash
# Lab 5a: copies every link from Postgres to DynamoDB, with its clicks and its date.
#
#   ./deploy/copy-links.sh
#
# You can run it again at any time. It adds only links that DynamoDB does not have yet, and never
# changes one that is already there. That is how you bring along the links that came late.
#
# Run it in CloudShell. Only the app servers can reach Postgres, so it asks one of them to do
# the work, through Systems Manager. It reads from Postgres, and deletes nothing.
set -euo pipefail
export AWS_PAGER="" AWS_REGION=us-east-1

SERVER=$(aws ec2 describe-instances --query "Reservations[].Instances[].InstanceId | [0]" --output text \
  --filters "Name=tag:Name,Values=shortener-app" "Name=instance-state-name,Values=running")
[[ $SERVER == i-* ]] || { echo "No app server is running"; exit 1; }

# After the switch, the servers no longer know where Postgres is. So look it up here and tell them.
read -r DB_HOST DB_SECRET_ID < <(aws rds describe-db-instances --db-instance-identifier shortener-db --output text \
  --query "DBInstances[0].[Endpoint.Address,MasterUserSecret.SecretArn]" 2>/dev/null) || true
[[ ${DB_SECRET_ID:-} == arn:* ]] || { echo "There is no Postgres database named shortener-db any more"; exit 1; }
aws dynamodb describe-table --table-name links >/dev/null 2>&1 || { echo "There is no DynamoDB table named links yet"; exit 1; }

# This small program runs inside the app's own container, with the app's own code and IAM role.
PROGRAM=$(base64 -w0 <<'END'
import asyncio
from botocore.exceptions import ClientError
from app import config
from app.storage import DynamoStore, PostgresStore

async def main():
    old, new = await PostgresStore.open(), await DynamoStore.open()
    copied = there = 0

    async def copy(row):
        """Add one link. DynamoDB itself refuses it if the code already exists."""
        try:
            await new.db.put_item(
                TableName=config.TABLE_NAME, ConditionExpression="attribute_not_exists(code)",
                Item={"code": {"S": row["code"]}, "url": {"S": row["url"]},
                      "clicks": {"N": str(row["clicks"])},
                      "created_at": {"S": row["created_at"].isoformat()}})
            return True
        except ClientError as error:
            if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
                raise
            return False

    # Read 20 links at a time, so that even a very large table fits in a small server.
    async with old.pool.acquire() as db, db.transaction():
        rows = await db.cursor("SELECT code, url, clicks, created_at FROM links ORDER BY code")
        while batch := await rows.fetch(20):
            results = await asyncio.gather(*map(copy, batch))
            copied += sum(results)
            there += len(results) - sum(results)
    await old.close()
    await new.close()
    print(f"Links in Postgres:      {copied + there}\nAlready in DynamoDB:    {there}\nCopied now:             {copied}")

asyncio.run(main())
END
)
COMMAND=$(aws ssm send-command --instance-ids "$SERVER" --document-name AWS-RunShellScript \
  --parameters "{\"commands\":[\"echo $PROGRAM | base64 -d | docker exec -i -e DB_HOST='$DB_HOST' -e DB_SECRET_ID='$DB_SECRET_ID' -e TABLE_NAME=links app python -\"]}" \
  --query Command.CommandId --output text)
aws ssm wait command-executed --command-id "$COMMAND" --instance-id "$SERVER" || true
aws ssm get-command-invocation --command-id "$COMMAND" --instance-id "$SERVER" \
  --query "[StandardOutputContent,StandardErrorContent]" --output text
