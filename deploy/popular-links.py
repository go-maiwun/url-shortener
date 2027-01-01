#!/usr/bin/env python3
"""Lab 5b: finds the ten most popular links, and shows what that question costs.

    ./deploy/popular-links.py

In Postgres, this is one line: SELECT code, clicks FROM links ORDER BY clicks DESC LIMIT 10;
DynamoDB can't sort by clicks, because the key is the code. So this reads the WHOLE table, which is
called a scan, and sorts the links here.

Run it in CloudShell. It only reads.
"""
import heapq
import json
import subprocess
import sys

PRICE = 0.125 / 1_000_000                           # dollars for one read unit, us-east-1, December 2026


def aws(*command):
    """Run one AWS command and return its answer. Stop with AWS's own message if it fails."""
    result = subprocess.run(["aws", *command, "--region", "us-east-1", "--output", "json"],
                            capture_output=True, text=True)
    if result.returncode:
        sys.exit(f"AWS said: {result.stderr.strip()}")
    return json.loads(result.stdout)


def main():
    links, units, requests, start = [], 0.0, 0, []
    while True:                                     # each request reads at most 1 MB, so ask again and again
        page = aws("dynamodb", "scan", "--table-name", "links", "--no-paginate",
                   "--return-consumed-capacity", "TOTAL", *start)
        requests += 1
        units += page["ConsumedCapacity"]["CapacityUnits"]
        links += [(int(item["clicks"]["N"]), item["code"]["S"], item["url"]["S"]) for item in page["Items"]]
        if "LastEvaluatedKey" not in page:
            break
        start = ["--exclusive-start-key", json.dumps(page["LastEvaluatedKey"])]
    if not links:
        sys.exit("The table is empty.")

    print("Clicks   Code      Leads to")
    for clicks, code, url in heapq.nlargest(10, links):
        print(f"{clicks:>6,}   {code}   {url[:60]}")
    print(f"\nTo show you 10 links, DynamoDB read {len(links):,}, in {requests} request(s).")
    print(f"That cost {units:,.1f} read units. Opening one short link costs 0.5.")
    many = units / len(links) * 10_000_000
    print(f"\nWith 10 million links, one such report costs ${many * PRICE:.3f}.")
    print(f"On a screen that asks again every minute, that is ${many * PRICE * 60 * 24 * 30:,.0f} a month.")


main()
