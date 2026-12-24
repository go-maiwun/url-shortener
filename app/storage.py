"""Two interchangeable stores: Postgres (local, RDS or Aurora) and DynamoDB.

Both offer the same methods: create, get_url, get_stats, add_clicks, close.
"""
import asyncio
import json
import time
from datetime import datetime, timezone

import asyncpg
from aiobotocore.session import get_session
from botocore.exceptions import ClientError

from . import config


class PostgresStore:
    SCHEMA = """
        CREATE TABLE IF NOT EXISTS links (
            code       text PRIMARY KEY,
            url        text NOT NULL,
            clicks     bigint NOT NULL DEFAULT 0,
            created_at timestamptz NOT NULL DEFAULT now()
        )"""

    @classmethod
    async def open(cls):
        self = cls()
        self._secret, self._secret_time = None, 0.0
        self.pool = await asyncpg.create_pool(
            host=config.DB_HOST, port=config.DB_PORT, database=config.DB_NAME,
            user=config.DB_USER, password=self._password,
            min_size=1, max_size=config.DB_POOL_SIZE,
            timeout=5, command_timeout=5,
        )
        async with self.pool.acquire() as db, db.transaction():
            # The lock stops several instances creating the table at the same moment.
            await db.execute("SELECT pg_advisory_xact_lock(7001)")
            await db.execute(self.SCHEMA)
        return self

    async def _password(self):
        """Called for every new connection, so a rotated password is picked up."""
        if not config.DB_SECRET_ID:
            return config.DB_PASSWORD
        if self._secret is None or time.monotonic() - self._secret_time > 60:
            async with get_session().create_client(
                "secretsmanager", region_name=config.AWS_REGION
            ) as client:
                reply = await client.get_secret_value(SecretId=config.DB_SECRET_ID)
            self._secret = json.loads(reply["SecretString"])["password"]
            self._secret_time = time.monotonic()
        return self._secret

    async def create(self, code, url):
        """Return False if the code is already taken."""
        result = await self.pool.execute(
            "INSERT INTO links (code, url) VALUES ($1, $2) ON CONFLICT DO NOTHING", code, url)
        return result == "INSERT 0 1"

    async def get_url(self, code):
        return await self.pool.fetchval("SELECT url FROM links WHERE code = $1", code)

    async def get_stats(self, code):
        row = await self.pool.fetchrow(
            "SELECT url, clicks, created_at FROM links WHERE code = $1", code)
        return row and {"url": row["url"], "clicks": row["clicks"],
                        "created_at": row["created_at"].isoformat()}

    async def add_clicks(self, counts):
        """Add many counts in one statement. Return the counts that were not saved."""
        # Sorting makes every instance lock rows in the same order, which avoids deadlocks.
        codes = sorted(counts)
        await self.pool.execute(
            """WITH new AS (SELECT * FROM unnest($1::text[], $2::bigint[]) AS n(code, clicks)),
                    locked AS (SELECT code FROM links WHERE code = ANY($1)
                               ORDER BY code FOR UPDATE)
               UPDATE links SET clicks = links.clicks + new.clicks
               FROM new JOIN locked USING (code) WHERE links.code = new.code""",
            codes, [counts[c] for c in codes])
        return {}

    async def close(self):
        await self.pool.close()


class DynamoStore:
    """Expects a table whose partition key is a string named "code"."""

    @classmethod
    async def open(cls):
        self = cls()
        self._context = get_session().create_client("dynamodb", region_name=config.AWS_REGION)
        self.db = await self._context.__aenter__()
        return self

    async def create(self, code, url):
        try:
            await self.db.put_item(
                TableName=config.TABLE_NAME,
                Item={"code": {"S": code}, "url": {"S": url}, "clicks": {"N": "0"},
                      "created_at": {"S": datetime.now(timezone.utc).isoformat()}},
                ConditionExpression="attribute_not_exists(code)")
            return True
        except ClientError as error:
            if error.response["Error"]["Code"] == "ConditionalCheckFailedException":
                return False
            raise

    async def _get(self, code):
        # The first read is cheaper but may miss a link created a moment ago.
        # Only then is it worth paying for a second, strongly consistent read.
        for consistent in (False, True):
            reply = await self.db.get_item(TableName=config.TABLE_NAME, ConsistentRead=consistent,
                                           Key={"code": {"S": code}})
            if "Item" in reply:
                return reply["Item"]

    async def get_url(self, code):
        item = await self._get(code)
        return item and item["url"]["S"]

    async def get_stats(self, code):
        item = await self._get(code)
        return item and {"url": item["url"]["S"], "clicks": int(item["clicks"]["N"]),
                         "created_at": item["created_at"]["S"]}

    async def add_clicks(self, counts):
        """One update per link, ten at a time. Return the counts that were not saved."""
        limit, failed = asyncio.Semaphore(10), {}

        async def add(code, clicks):
            async with limit:
                try:
                    await self.db.update_item(
                        TableName=config.TABLE_NAME, Key={"code": {"S": code}},
                        UpdateExpression="ADD clicks :n",
                        ConditionExpression="attribute_exists(code)",
                        ExpressionAttributeValues={":n": {"N": str(clicks)}})
                except ClientError as error:
                    # A deleted link has nothing left to count.
                    if error.response["Error"]["Code"] != "ConditionalCheckFailedException":
                        failed[code] = clicks
                except Exception:
                    failed[code] = clicks

        await asyncio.gather(*(add(code, n) for code, n in counts.items()))
        return failed

    async def close(self):
        await self._context.__aexit__(None, None, None)


async def open_store():
    return await (PostgresStore if config.STORAGE == "postgres" else DynamoStore).open()
