"""Counts clicks in memory and saves them in batches.

Without this, every click would need its own database write. With it, 1,000 clicks in five
seconds become one write. Opening a link never waits for that write, so redirects stay fast.

The trade-off is that a crash loses up to a few seconds of counts. That is fine for click
counts. It would not be fine for payments.
"""
import asyncio
import logging
from collections import Counter

from . import config

log = logging.getLogger("shortener")


class ClickCounter:
    def __init__(self, store):
        self.store, self.pending = store, Counter()    # pending: clicks not saved yet
        self.stopping = asyncio.Event()                # set when the app is shutting down
        # Runs in the background for as long as the app does.
        self.task = asyncio.create_task(self._run())

    def add(self, code):
        """Count one click. This only touches memory, so it is instant."""
        self.pending[code] += 1

    async def flush(self):
        """Save everything counted so far."""
        if not self.pending:
            return
        # Start a new, empty count first. Clicks that arrive during the save go there.
        batch, self.pending = self.pending, Counter()
        try:
            unsaved = await self.store.add_clicks(batch)
        except Exception as error:
            log.warning("could not save clicks, will retry: %s", error)
            unsaved = batch
        # Anything that could not be saved goes back, to be tried again next time.
        self.pending.update(unsaved)

    async def _run(self):
        """Every few seconds, save. Stop when the app shuts down."""
        while not self.stopping.is_set():
            try:
                await asyncio.wait_for(self.stopping.wait(), config.CLICK_FLUSH_SECONDS)
            except TimeoutError:
                pass                                   # nobody asked us to stop, so carry on
            await self.flush()

    async def close(self):
        """Save the last clicks before the app stops."""
        # Let a save that has already started finish, then save whatever is left.
        self.stopping.set()
        await self.task
        await self.flush()
