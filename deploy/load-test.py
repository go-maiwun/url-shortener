#!/usr/bin/env python3
"""Sends your site a steady stream of visitors, and shows who answered: the cache or the database.

SHORT-CODE is the last part of a short link. For https://maria.example.com/aB3xK9p it is aB3xK9p.
It is not your class key.

Run it in CloudShell. It only opens links, and changes nothing except their click counts.
Test only a site that is yours.

    ./deploy/load-test.py maria.example.com SHORT-CODE           one popular link
    ./deploy/load-test.py maria.example.com random               codes that do not exist
    ./deploy/load-test.py maria.example.com SHORT-CODE 60 200    60 seconds, 200 visits a second

Without numbers, it sends 1000 visits a second for 180 seconds.
"""
import http.client
import json
import secrets
import statistics
import string
import subprocess
import sys
import threading
import time
from collections import Counter
from datetime import datetime, timedelta, timezone

THREADS = 40
versions = Counter()                                 # which version of the app answered
copies = set()                                       # who answered: servers, or copies of the app on Lambda
LETTERS = string.ascii_letters + string.digits
HEADERS = {"User-Agent": "shortener-load-test"}      # WAF (lab 4) refuses visitors that do not say who they are


def visitor(number, site, code, rate, start, seconds, results):
    """One thread. Its visits are spread evenly, so together the threads reach the chosen rate."""
    connection = None
    for visit in range(int(rate * seconds / THREADS)):
        due = start + (visit * THREADS + number) / rate
        if due - time.monotonic() > 0:
            time.sleep(due - time.monotonic())
        elif time.monotonic() > start + seconds:
            return                                  # too slow to keep up, so stop on time
        path = "".join(secrets.choice(LETTERS) for _ in range(7)) if code == "random" else code
        began = time.monotonic()
        try:
            connection = connection or http.client.HTTPSConnection(site, timeout=10)
            connection.request("GET", f"/{path}", headers=HEADERS)
            reply = connection.getresponse()
            reply.read()
            results.append((time.monotonic() - began, reply.status, reply.getheader("X-Cache-Status")))
            copies.add(reply.getheader("X-Instance-Id") or "")
            versions[reply.getheader("X-App-Version")] += 1
        except (OSError, http.client.HTTPException):
            connection = None                       # open a new connection for the next visit
            results.append((time.monotonic() - began, "no answer", None))


def database_cpu(began, ended):
    """Ask CloudWatch how busy the database was. It reports one number a minute, a little late."""
    print("\nWaiting two minutes for CloudWatch to report how busy the database was...", flush=True)
    time.sleep(120)
    # Only whole minutes inside the test count. The first one also holds the quiet time before it.
    first = (began + timedelta(minutes=1)).replace(second=0, microsecond=0)
    last = ended.replace(second=0, microsecond=0)
    answer = subprocess.run(
        ["aws", "cloudwatch", "get-metric-statistics", "--namespace", "AWS/RDS",
         "--metric-name", "CPUUtilization", "--dimensions", "Name=DBInstanceIdentifier,Value=shortener-db",
         "--start-time", first.isoformat(), "--end-time", last.isoformat(),
         "--period", "60", "--statistics", "Average", "--region", "us-east-1", "--output", "json"],
        capture_output=True, text=True)
    if answer.returncode:
        return "could not ask CloudWatch. Look at CPUUtilization of shortener-db yourself"
    points = [point["Average"] for point in json.loads(answer.stdout)["Datapoints"]]
    if not points:
        return "no numbers yet. The test must last at least 120 seconds"
    return f"{statistics.mean(points):.0f}% on average, {max(points):.0f}% at most"


def uses_dynamodb(site, code):
    """Ask the app where it keeps its links. A + behind a short link shows that (lab 5)."""
    try:
        connection = http.client.HTTPSConnection(site, timeout=10)
        connection.request("GET", f"/{code}+", headers=HEADERS)
        return json.loads(connection.getresponse().read()).get("storage") == "dynamodb"
    except (OSError, ValueError, http.client.HTTPException):
        return False


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    site = sys.argv[1].removeprefix("https://").strip("/")
    code = sys.argv[2]
    seconds = int(sys.argv[3]) if len(sys.argv) > 3 else 180
    rate = int(sys.argv[4]) if len(sys.argv) > 4 else 1000

    if code != "random":                            # a typing mistake would test the wrong thing
        check = http.client.HTTPSConnection(site, timeout=10)
        check.request("HEAD", f"/{code}", headers=HEADERS)
        status = check.getresponse().status
        if status == 403:
            sys.exit("You are blocked. After a big test, WAF does that: wait two minutes, and try again. "
                     "At API Gateway's own address (lab 6b), it means that the door is locked.")
        if status != 302:
            sys.exit(f"https://{site}/{code} answered {status}, not 302.\n"
                     "SHORT-CODE is the last 7 characters of a short link, not your class key. "
                     "Capital letters matter.")

    print(f"Sending {rate} visits a second to {site} for {seconds} seconds...", flush=True)
    results, start, began = [], time.monotonic(), datetime.now(timezone.utc)
    threads = [threading.Thread(target=visitor, args=(n, site, code, rate, start, seconds, results))
               for n in range(THREADS)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    took, ended = time.monotonic() - start, datetime.now(timezone.utc)

    times = sorted(1000 * t for t, _, _ in results)
    answers = Counter(status for _, status, _ in results)
    cache = Counter(answer for _, _, answer in results if answer)
    print(f"\nVisits              {len(results):,} ({len(results) / took:.0f} a second)")
    print("Answers             " + ", ".join(f"{status}: {n:,}" for status, n in answers.most_common()))
    if answers[403]:
        print(f"Blocked by WAF      {answers[403]:,} ({100 * answers[403] / len(results):.0f}% of visits). These never reached your servers")
    if answers[429]:
        print(f"Refused             {answers[429]:,} ({100 * answers[429] / len(results):.0f}% of visits) by API Gateway. The app never started for them")
    print(f"Half were faster    {times[len(times) // 2]:.0f} ms")
    print(f"95% were faster     {times[int(len(times) * 0.95)]:.0f} ms")
    if any(name.startswith("lambda-") for name in copies):      # lab 6: a cold start shows up here
        print(f"The slowest         {times[-1]:.0f} ms")
        print(f"Copies of the app   {len(copies - {''})} on Lambda answered")
        known = {version: n for version, n in versions.items() if version}
        if len(known) > 1:                                      # lab 6b: a careful release
            print("Versions            " + ", ".join(f"{v}: {100 * n / sum(known.values()):.0f}%" for v, n in known.items()))
    if code == "random":
        print("Asked the database  every visit, because these codes do not exist")
    else:
        asked = sum(n for answer, n in cache.items() if answer != "HIT")
        print("Cache               " + ", ".join(f"{answer}: {n:,}" for answer, n in cache.most_common()))
        print(f"Asked the database  {asked:,} times ({100 * asked / max(1, sum(cache.values())):.1f}% of visits)")
    if cache and set(cache) == {"OFF"} and uses_dynamodb(site, code):
        print("Database CPU        there is none. DynamoDB has no server that you can see")
    elif seconds >= 120:
        print("Database CPU        " + database_cpu(began, ended))
    if len(results) < 0.9 * rate * seconds:
        print("\nThe test could not keep up. Try again with fewer visits a second, such as:"
              f"\n  ./deploy/load-test.py {site} {code} {seconds} {rate // 2}")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit("\nStopped.")
