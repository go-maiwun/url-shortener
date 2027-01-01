#!/usr/bin/env python3
"""Lab 5b: fills the DynamoDB table with sample links, so that there is something to search.

    ./deploy/sample-links.py           2,000 links
    ./deploy/sample-links.py 5000      as many as you like, up to 20,000

Their codes look like dm00001, and they all lead to example.com. A few are very popular and most
are not, as on a real site. Your own links are not touched. Running it again changes only the clicks.

Run it in CloudShell. It writes to the table directly, as you, and not through your site.
"""
import json
import random
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

BATCH = 25                                          # DynamoDB takes at most 25 items in one request


def aws(*command):
    """Run one AWS command and return its answer. Stop with AWS's own message if it fails."""
    result = subprocess.run(["aws", *command, "--region", "us-east-1", "--output", "json"],
                            capture_output=True, text=True)
    if result.returncode:
        sys.exit(f"AWS said: {result.stderr.strip()}")
    return json.loads(result.stdout or "{}")


def link(number):
    """One made-up link, in the same form that the app uses."""
    created = datetime.now(timezone.utc) - timedelta(minutes=random.randrange(60 * 24 * 90))
    return {"PutRequest": {"Item": {
        "code": {"S": f"dm{number:05}"}, "url": {"S": f"https://example.com/page/{number}"},
        "clicks": {"N": str(int(random.paretovariate(0.8)))}, "created_at": {"S": created.isoformat()}}}}


def save(first, last):
    request = {"links": [link(number) for number in range(first, last + 1)]}
    while request:                                  # DynamoDB hands back what it could not take yet
        request = aws("dynamodb", "batch-write-item", "--request-items", json.dumps(request))["UnprocessedItems"]


def main():
    try:
        total = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
    except ValueError:
        sys.exit(__doc__)
    if not 1 <= total <= 20000:
        sys.exit("Choose a number from 1 to 20,000.")
    aws("dynamodb", "describe-table", "--table-name", "links")
    print(f"Adding {total:,} sample links. This takes about {max(1, total // 1500)} minute(s)...", flush=True)
    with ThreadPoolExecutor(8) as workers:
        jobs = [workers.submit(save, first, min(first + BATCH - 1, total)) for first in range(1, total + 1, BATCH)]
        for job in jobs:
            job.result()
    print("Done. They all start with dm.")


main()
