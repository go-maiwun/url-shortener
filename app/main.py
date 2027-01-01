"""The web addresses this app answers. Start reading here.

    GET  /healthz                  is this server working?        (load balancer, from lab 2)
    GET  /                         go to the web page
    GET  /app/...                  the web page itself            (labs 1 to 3; then S3)
    POST /api/links                create a short link            (needs the class key or sign-in)
    GET  /api/links/CODE/stats     how many clicks?               (needs the class key or sign-in)
    GET  /CODE+                    where does this link go?       (public)
    GET  /CODE                     open the link                  (public, most of the traffic)

What happens when somebody opens a short link:

    1. find() looks in the cache, and in the database if the cache does not have it
    2. the click is counted in memory (on Lambda, it is saved at once)
    3. the browser is told "go to this address instead" (a 302 redirect)
"""
import hmac
import logging
import re
import secrets
import string
from contextlib import asynccontextmanager
from pathlib import Path
from urllib.parse import urlsplit

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, HttpUrl

from . import config, instance
from .auth import require_access
from .cache import Cache
from .clicks import ClickCounter
from .storage import open_store

# Everything the app logs goes to standard output. Docker passes it on to CloudWatch.
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("shortener")
config.check()                                     # refuse to start with wrong settings


def worth_logging(record):
    """Leave successful health checks out of the request log. Failed ones still appear."""
    # uvicorn's request records hold: client, method, path, HTTP version, status.
    return not (len(record.args) == 5 and record.args[2] == "/healthz" and record.args[4] == 200)


logging.getLogger("uvicorn.access").addFilter(worth_logging)

ALPHABET = string.ascii_letters + string.digits    # 62 characters
CODE_LENGTH = 7                                    # 62^7 is about 3.5 trillion codes
VALID_CODE = re.compile(rf"[A-Za-z0-9]{{{CODE_LENGTH}}}")


@asynccontextmanager
async def lifespan(app):
    """Runs once when the app starts (before "yield") and once when it stops (after it)."""
    # app.state is where we keep the things that every request needs.
    app.state.instance, app.state.zone = await instance.describe()
    app.state.store = await open_store()
    app.state.cache = Cache()
    app.state.clicks = ClickCounter(app.state.store)
    log.info("started on %s (%s) storage=%s cache=%s auth=%s", app.state.instance, app.state.zone,
             config.STORAGE, "on" if config.CACHE_URL else "off", config.AUTH_MODE)
    yield                                          # the app serves visitors here
    # Close in this order: the last clicks need the database to still be open.
    await app.state.clicks.close()
    await app.state.cache.close()
    await app.state.store.close()


# FastAPI normally publishes a page that describes the app's addresses. We turn it off,
# because a public site should not hand a map to attackers.
app = FastAPI(title="URL shortener", lifespan=lifespan, docs_url=None, redoc_url=None,
              openapi_url=None)


class ServerHeaders:
    """Adds X-Instance-Id, X-Zone and X-App-Version to every reply, so you can see which
    server answered, and which version of the app it runs.

    Try it: curl -sI https://YOUR-ADDRESS/healthz
    """

    def __init__(self, inner):
        self.inner = inner

    async def __call__(self, scope, receive, send):
        # Lab 6b: did this request come through CloudFront? Only CloudFront knows the secret.
        if config.ORIGIN_SECRET and scope["type"] == "http" and scope["path"] != "/healthz":
            given = dict(scope["headers"]).get(b"x-origin-secret", b"")
            if not hmac.compare_digest(given, config.ORIGIN_SECRET.encode()):
                await JSONResponse({"detail": "Use the address of the site"}, 403)(scope, receive, send)
                return

        async def send_with_headers(message):
            if message["type"] == "http.response.start":
                message["headers"] = [*message["headers"],
                                      (b"x-instance-id", app.state.instance.encode()),
                                      (b"x-zone", app.state.zone.encode()),
                                      (b"x-app-version", config.APP_VERSION.encode())]
            await send(message)

        await self.inner(scope, receive, send_with_headers if scope["type"] == "http" else send)


app.add_middleware(ServerHeaders)


class NewLink(BaseModel):
    """What a request to create a link must contain. Anything else is refused with a 422."""

    url: HttpUrl                                   # only http and https, at most 2083 characters


async def find(code):
    """The heart of the app: try the cache, then the database, then fill the cache."""
    # Bots ask for things like /.env all day. Refuse those here, without using the database.
    if not VALID_CODE.fullmatch(code):
        raise HTTPException(404, "No such link")
    url, status = await app.state.cache.get(code)
    if url is None:
        url = await app.state.store.get_url(code)
        if url is None:
            raise HTTPException(404, "No such link")
        if status == "MISS":
            await app.state.cache.put(code, url)
    return url, status


@app.api_route("/healthz", methods=["GET", "HEAD"])
async def health():
    """For the load balancer. It does not check the database on purpose: a database
    problem should not make Auto Scaling replace every healthy server."""
    return {"status": "ok"}


@app.api_route("/", methods=["GET", "HEAD"])
async def home():
    """The bare address: send visitors to the web page."""
    return RedirectResponse("/app/index.html", 302)


@app.post("/api/links", status_code=201)
async def create_link(link: NewLink, request: Request, who: str = Depends(require_access)):
    """Create a short link. require_access has already checked the class key or sign-in."""
    base = config.BASE_URL or str(request.base_url).rstrip("/")
    url = str(link.url)
    # A short link to this same site could send visitors round in circles.
    if urlsplit(url).hostname == urlsplit(base).hostname:
        raise HTTPException(400, "That address is already on this site")
    # Pick a random code. If it is taken, which almost never happens, pick another.
    # "secrets" is used and not "random", so nobody can predict the next code.
    for _ in range(5):
        code = "".join(secrets.choice(ALPHABET) for _ in range(CODE_LENGTH))
        if await app.state.store.create(code, url):
            # Kept in CloudWatch, so that you can find out later who made a link.
            log.info("created code=%s by=%s", code, who)
            return {"code": code, "short_url": f"{base}/{code}", "url": url}
    raise HTTPException(503, "Could not find a free code, please try again")


@app.get("/api/links/{code}/stats", dependencies=[Depends(require_access)])
async def link_stats(code: str):
    """Show a link's clicks. Always read from the database, never from the cache."""
    stats = await app.state.store.get_stats(code) if VALID_CODE.fullmatch(code) else None
    if not stats:
        raise HTTPException(404, "No such link")
    return {"code": code, **stats}


@app.api_route("/{code}+", methods=["GET", "HEAD"])
async def preview(code: str):
    """Add + to a short link to see where it goes and how it was served. Not counted."""
    url, status = await find(code)
    return JSONResponse({"code": code, "url": url, "cache": status, "storage": config.STORAGE,
                         "instance": app.state.instance, "zone": app.state.zone},
                        headers={"X-Cache-Status": status, "Cache-Control": "no-store"})


# Serves the files in static/. This must come before /{code} below, which matches anything.
app.mount("/app", StaticFiles(directory=Path(__file__).parent.parent / "static"), name="app")


@app.api_route("/{code}", methods=["GET", "HEAD"])
async def open_link(code: str, request: Request):
    """Open a short link: find it, count the click, and send the browser on."""
    url, status = await find(code)
    if request.method == "GET":                    # HEAD only checks a link, so it is not a click
        await app.state.clicks.add(code)
    # 302 and no-store: browsers and CloudFront must ask us every time, so clicks are counted.
    return RedirectResponse(url, 302, {"X-Cache-Status": status, "Cache-Control": "no-store"})
