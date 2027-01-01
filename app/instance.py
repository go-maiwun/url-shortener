"""Finds out where the app is running: on which EC2 server, or in which copy on Lambda.

The app adds the answer to every reply. From lab 2 there are several servers, and this is
how you can see the load balancer sharing visitors between them.

Every EC2 server can ask AWS about itself at the special address 169.254.169.254. It is
called the instance metadata service, and it only answers from inside the server. The IAM
role's temporary credentials come from the same place.

On Lambda (lab 6) there is no server to ask. Each copy of the app gets a log of its own, so the
end of that log's name tells the copies apart.
"""
import asyncio
import os
import socket
import urllib.request

METADATA = "http://169.254.169.254/latest"


def _read():
    """Return the instance ID and the Availability Zone."""
    # Talk to the metadata service directly, never through a proxy.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    # Step 1: ask for a short-lived token. This is version 2 of the service (IMDSv2). The extra
    # step stops simple attacks that trick an app into fetching this address for someone.
    ask = urllib.request.Request(f"{METADATA}/api/token", method="PUT",
                                 headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"})
    token = opener.open(ask, timeout=1).read().decode()

    # Step 2: show the token with every question.
    def get(path):
        request = urllib.request.Request(f"{METADATA}/meta-data/{path}",
                                         headers={"X-aws-ec2-metadata-token": token})
        return opener.open(request, timeout=1).read().decode()

    return get("instance-id"), get("placement/availability-zone")


async def describe():
    """Return the server's identity, or this computer's name when not on EC2."""
    if os.environ.get("AWS_LAMBDA_FUNCTION_NAME"):
        return "lambda-" + os.environ.get("AWS_LAMBDA_LOG_STREAM_NAME", "")[-6:], "chosen by Lambda"
    try:
        return await asyncio.to_thread(_read)
    except OSError:                                # nobody answered, so this is not EC2
        return socket.gethostname(), "not on EC2"
