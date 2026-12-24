"""Counts clicks in memory and saves them in batches.

This keeps redirects fast: opening a link never waits for a database write.
The trade-off is that a crash loses up to a few seconds of counts.
"""
import asyncio
import logging
from collections import Counter

from . import config

log = logging.getLogger("shortener")


class ClickCounter:
    def __init__(self, store):
        self.store, self.pending = store, Counter()
        self.stopping = asyncio.Event()
        self.task = asyncio.create_task(self._run())

    def add(self, code):
        self.pending[code] += 1

    async def flush(self):
        if not self.pending:
            return
        batch, self.pending = self.pending, Counter()
        try:
            unsaved = await self.store.add_clicks(batch)
        except Exception as error:
            log.warning("could not save clicks, will retry: %s", error)
            unsaved = batch
        self.pending.update(unsaved)

    async def _run(self):
        while not self.stopping.is_set():
            try:
                await asyncio.wait_for(self.stopping.wait(), config.CLICK_FLUSH_SECONDS)
            except TimeoutError:
                pass
            await self.flush()

    async def close(self):
        # Let a save that has already started finish, then save whatever is left.
        self.stopping.set()
        await self.task
        await self.flush()
