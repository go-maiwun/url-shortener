"""Remembers popular links in memory, so the database has less to do. Used from lab 3.

Reading from memory saves a trip to the database. For a link that is opened thousands of
times, the database is asked only once an hour.

A cache is a shortcut, never the only copy. If it is slow or down, the app carries on
using the database. Labs 1, 2 and 5 leave CACHE_URL empty, and this file does nothing.
"""
import logging

import redis.asyncio as redis
from redis.exceptions import RedisError

from . import config

log = logging.getLogger("shortener")


class Cache:
    def __init__(self):
        # The short timeouts matter: waiting for a broken cache would be worse than having none.
        self.client = redis.from_url(
            config.CACHE_URL, decode_responses=True,
            socket_connect_timeout=0.5, socket_timeout=0.5) if config.CACHE_URL else None

    async def get(self, code):
        """Look for a link. Return (url, status).

        HIT    found in the cache
        MISS   the cache works, but does not have this link yet
        ERROR  the cache could not be reached
        OFF    this lab has no cache
        """
        if not self.client:
            return None, "OFF"
        try:
            url = await self.client.get(f"link:{code}")
            return url, "HIT" if url else "MISS"
        except (RedisError, OSError) as error:
            log.warning("cache read failed: %s", error)
            return None, "ERROR"

    async def put(self, code, url):
        """Remember a link. "ex" makes the cache forget it again after CACHE_TTL seconds."""
        if self.client:
            try:
                await self.client.set(f"link:{code}", url, ex=config.CACHE_TTL)
            except (RedisError, OSError) as error:
                log.warning("cache write failed: %s", error)

    async def close(self):
        if self.client:
            await self.client.aclose()
