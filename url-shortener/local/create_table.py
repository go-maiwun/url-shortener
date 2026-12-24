"""Creates the DynamoDB table on your computer. In AWS, you create it in the console."""
import asyncio
import time

from aiobotocore.session import get_session
from botocore.exceptions import ClientError, EndpointConnectionError


async def main():
    async with get_session().create_client("dynamodb") as db:
        try:
            await db.create_table(
                TableName="links", BillingMode="PAY_PER_REQUEST",
                KeySchema=[{"AttributeName": "code", "KeyType": "HASH"}],
                AttributeDefinitions=[{"AttributeName": "code", "AttributeType": "S"}])
        except ClientError as error:
            if error.response["Error"]["Code"] != "ResourceInUseException":
                raise
    print("table is ready")


for attempt in range(30):                          # DynamoDB may still be starting
    try:
        asyncio.run(main())
        break
    except EndpointConnectionError:
        time.sleep(1)
else:
    raise SystemExit("DynamoDB did not start")
