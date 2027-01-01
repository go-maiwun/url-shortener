#!/usr/bin/env python3
"""Watches your site while its database fails over, and measures how long links fail or wait.

SHORT-CODE is the last part of a short link. For https://maria.example.com/aB3xK9p it is aB3xK9p.
It is not your class key.

Run it in CloudShell. It only opens links, and changes nothing except their click counts.
Test only a site that is yours.

    ./deploy/watch-failover.py maria.example.com SHORT-CODE        for 5 minutes
    ./deploy/watch-failover.py maria.example.com SHORT-CODE 120    for 120 seconds

Once a second, it asks for two things:

    your link            it is in the cache, so the database is not needed
    a code nobody made   it is never in the cache, so the app must ask the database.
                         "No such link" is the right answer, and proves that the database works.

A failover can be so short that nothing fails. Then look at the slowest answer: somebody waited.
It only reads. To test that links can be saved again, create one on your site.
"""
import http.client
import re
import secrets
import string
import sys
import threading
import time
from datetime import datetime

LETTERS = string.ascii_letters + string.digits
HEADERS = {"User-Agent": "shortener-watch"}          # WAF refuses visitors that do not say who they are


def ask(site, code):
    """Open one short link. Return the status code, or "no answer"."""
    try:
        connection = http.client.HTTPSConnection(site, timeout=12)
        connection.request("GET", f"/{code}", headers=HEADERS)
        status = connection.getresponse().status
        connection.close()
        return status
    except (OSError, http.client.HTTPException):
        return "no answer"


class Watch:
    """Asks for one thing again and again, and remembers when it did not work."""

    def __init__(self, name, right, code):
        self.name, self.right, self.code = name, right, code
        self.asked, self.failures, self.works, self.lock = 0, [], None, threading.Lock()
        self.newest = self.slowest = 0.0

    def check(self, site):
        began = time.time()
        status = ask(site, self.code or "".join(secrets.choice(LETTERS) for _ in range(7)))
        took = time.time() - began
        with self.lock:
            self.asked += 1
            self.slowest = max(self.slowest, took)
            if status != self.right:
                self.failures.append(began)
            # Print only when something changes. An old question that is answered late is no news.
            if began > self.newest:
                self.newest = began
                if (status == self.right) != self.works:
                    self.works = status == self.right
                    word = "works" if self.works else "FAILS"
                    print(f"{datetime.fromtimestamp(began):%H:%M:%S}  {self.name:<22} {word}  ({status})",
                          flush=True)

    def summary(self):
        if not self.failures:
            return (f"{self.name:<22} {self.asked} questions, none failed, "
                    f"slowest answer {self.slowest:.1f} seconds")
        away = max(self.failures) - min(self.failures) + 1
        return (f"{self.name:<22} {self.asked} questions, {len(self.failures)} failed, "
                f"all within {away:.0f} seconds, "
                f"slowest answer {self.slowest:.1f} seconds")


def main():
    if len(sys.argv) not in (3, 4) or not re.fullmatch(r"[A-Za-z0-9]{7}", sys.argv[2]):
        sys.exit(__doc__)
    site = sys.argv[1].removeprefix("https://").strip("/")
    seconds = int(sys.argv[3]) if len(sys.argv) == 4 else 300
    watches = [Watch("your link (cache)", 302, sys.argv[2]), Watch("a code nobody made", 404, None)]

    if ask(site, sys.argv[2]) != 302:
        sys.exit(f"https://{site}/{sys.argv[2]} does not open. Check the address and the short code.")
    print(f"Watching {site} for {seconds} seconds. Press Ctrl+C to stop earlier.\n")
    threads = []
    try:
        for _ in range(seconds):
            # Each question gets its own thread, so a slow answer does not hold up the next question.
            for watch in watches:
                threads.append(threading.Thread(target=watch.check, args=(site,), daemon=True))
                threads[-1].start()
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    for thread in threads[-40:]:
        thread.join(13)
    print()
    for watch in watches:
        print(watch.summary())


main()
