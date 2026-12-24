"""Optional cache. If it is slow or down, the app carries on using the database."""
import logging

import redis.asyncio as redis
from redis.exceptions import RedisError

from . import config

log = logging.getLogger("shortener")


class Cache:
    def __init__(self):
        self.client = redis.from_url(
            config.CACHE_URL, decode_responses=True,
            socket_connect_timeout=0.5, socket_timeout=0.5) if config.CACHE_URL else None

    async def get(self, code):
        """Return (url, status), where status is HIT, MISS, ERROR or OFF."""
        if not self.client:
            return None, "OFF"
        try:
            url = await self.client.get(f"link:{code}")
            return url, "HIT" if url else "MISS"
        except (RedisError, OSError) as error:
            log.warning("cache read failed: %s", error)
            return None, "ERROR"

    async def put(self, code, url):
        if self.client:
            try:
                await self.client.set(f"link:{code}", url, ex=config.CACHE_TTL)
            except (RedisError, OSError) as error:
                log.warning("cache write failed: %s", error)

    async def close(self):
        if self.client:
            await self.client.aclose()
