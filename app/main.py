"""URL shortener. The routes are all here; storage, cache and sign-in have their own files."""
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

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("shortener")
config.check()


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
    app.state.instance, app.state.zone = await instance.describe()
    app.state.store = await open_store()
    app.state.cache = Cache()
    app.state.clicks = ClickCounter(app.state.store)
    log.info("started on %s (%s) storage=%s cache=%s auth=%s", app.state.instance, app.state.zone,
             config.STORAGE, "on" if config.CACHE_URL else "off", config.AUTH_MODE)
    yield
    await app.state.clicks.close()
    await app.state.cache.close()
    await app.state.store.close()


app = FastAPI(title="URL shortener", lifespan=lifespan, docs_url=None, redoc_url=None,
              openapi_url=None)


class ServerHeaders:
    """Adds X-Instance-Id and X-Zone to every reply."""

    def __init__(self, inner):
        self.inner = inner

    async def __call__(self, scope, receive, send):
        async def send_with_headers(message):
            if message["type"] == "http.response.start":
                message["headers"] = [*message["headers"],
                                      (b"x-instance-id", app.state.instance.encode()),
                                      (b"x-zone", app.state.zone.encode())]
            await send(message)

        await self.inner(scope, receive, send_with_headers if scope["type"] == "http" else send)


app.add_middleware(ServerHeaders)


class NewLink(BaseModel):
    url: HttpUrl                                   # only http and https, at most 2083 characters


async def find(code):
    """The heart of the app: try the cache, then the database, then fill the cache."""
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
    return RedirectResponse("/app/index.html", 302)


@app.post("/api/links", status_code=201, dependencies=[Depends(require_access)])
async def create_link(link: NewLink, request: Request):
    base = config.BASE_URL or str(request.base_url).rstrip("/")
    url = str(link.url)
    if urlsplit(url).hostname == urlsplit(base).hostname:
        raise HTTPException(400, "That address is already on this site")
    for _ in range(5):
        code = "".join(secrets.choice(ALPHABET) for _ in range(CODE_LENGTH))
        if await app.state.store.create(code, url):
            return {"code": code, "short_url": f"{base}/{code}", "url": url}
    raise HTTPException(503, "Could not find a free code, please try again")


@app.get("/api/links/{code}/stats", dependencies=[Depends(require_access)])
async def link_stats(code: str):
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


app.mount("/app", StaticFiles(directory=Path(__file__).parent.parent / "static"), name="app")


@app.api_route("/{code}", methods=["GET", "HEAD"])
async def open_link(code: str, request: Request):
    url, status = await find(code)
    if request.method == "GET":                    # HEAD only checks a link, so it is not a click
        app.state.clicks.add(code)
    # 302 and no-store: browsers and CloudFront must ask us every time, so clicks are counted.
    return RedirectResponse(url, 302, {"X-Cache-Status": status, "Cache-Control": "no-store"})
