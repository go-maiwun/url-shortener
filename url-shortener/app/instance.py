"""Finds out which EC2 instance this is, so students can see load balancing happen."""
import asyncio
import socket
import urllib.request

METADATA = "http://169.254.169.254/latest"


def _read():
    # Talk to the metadata service directly, never through a proxy.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    ask = urllib.request.Request(f"{METADATA}/api/token", method="PUT",
                                 headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"})
    token = opener.open(ask, timeout=1).read().decode()

    def get(path):
        request = urllib.request.Request(f"{METADATA}/meta-data/{path}",
                                         headers={"X-aws-ec2-metadata-token": token})
        return opener.open(request, timeout=1).read().decode()

    return get("instance-id"), get("placement/availability-zone")


async def describe():
    try:
        return await asyncio.to_thread(_read)
    except OSError:
        return socket.gethostname(), "not on EC2"
