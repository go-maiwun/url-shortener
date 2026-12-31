#!/usr/bin/env python3
"""Lab 4b: shows who refuses a bad sign-in token, and when a good one stops working.

    ./deploy/try-token.py maria.example.com SHORT-CODE

It asks for a token, which you copy from your browser while you are signed in to your site.
Then it asks your site for the clicks of one short link, four times, each time with a different
token. It changes nothing. SHORT-CODE is the last part of a short link, such as aB3xK9p.

A token is as good as a password until it ends. Never use somebody else's, and never paste yours
in a chat or a document.
"""
import base64
import getpass
import http.client
import json
import os
import re
import sys
import time


def part(text):
    """Read one of the parts of a token. It is not encrypted, only written in another way."""
    return json.loads(base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)))


def ask(site, code, token):
    """Ask for the clicks of a link. Returns the answer, and who gave it."""
    headers = {"User-Agent": "shortener-try-token"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    connection = http.client.HTTPSConnection(site, timeout=15)
    connection.request("GET", f"/api/links/{code}/stats", headers=headers)
    reply = connection.getresponse()
    # Only the app adds X-Instance-Id. If it is missing, the request never reached a server.
    by_app = reply.getheader("X-Instance-Id")
    connection.close()
    return reply.status, "the app" if by_app else "the load balancer" if reply.status == 401 else "something before the app"


def main():
    site, code = (sys.argv[1:] + ["", ""])[:2]
    site = site.removeprefix("https://").split("/")[0]
    if not site or not re.fullmatch(r"[A-Za-z0-9]{7}", code):
        sys.exit(f"Usage: {sys.argv[0]} YOUR-ADDRESS SHORT-CODE. SHORT-CODE is the last 7 characters of a short link.")
    token = os.environ.get("TOKEN") or getpass.getpass("Paste your token (nothing will show), then press Enter: ")
    token = token.strip().strip("'\"")
    try:
        head, body, signature = token.split(".")
        claims = part(body)
        ends = int(claims["exp"])
    except (ValueError, KeyError, TypeError):
        sys.exit("That is not a token. It should be about 1,000 characters long, with two dots in it.")

    left = ends - time.time()
    print("\nWhat anyone can read in your token:")
    for name, meaning in (("username", "you, as a number that Cognito chose"), ("iss", "who made the token"),
                          ("client_id", "the site it is for"), ("token_use", "the kind of token")):
        print(f"  {name:<10} {claims.get(name, 'missing')}   ({meaning})")
    print(f"  {'exp':<10} {f'ends in {left / 60:.1f} minutes' if left > 0 else f'ended {-left / 60:.1f} minutes ago'}\n")

    # Change the name in the token, and keep the old signature. This is what a forger would try.
    claims["username"] = "somebody-else"
    forged = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")
    print(f"{'What you send':<34} {'Answer':<8} Who answered")
    for name, value in (("No token", ""), ("Nonsense", "this.is.nonsense"),
                        ("Your token, with another name", f"{head}.{forged}.{signature}"), ("Your real token", token)):
        try:
            status, who = ask(site, code, value)
        except OSError as problem:
            sys.exit(f"Can't reach https://{site}: {problem}")
        print(f"{name:<34} {status:<8} {who}")
    print("\n200 = allowed, 401 = refused, 404 = allowed, but there is no such link")


if __name__ == "__main__":
    main()
