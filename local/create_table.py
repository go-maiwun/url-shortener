"""Creates the DynamoDB table for the copy that runs on your computer.

compose.yaml runs this once, before the DynamoDB version of the app starts. In AWS you
create the table yourself, in the console, so this file is not used there.
"""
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
        except ClientError as error:               # "already exists" is fine, anything else is not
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
