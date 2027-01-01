"""Runs the same checks against every storage and cache combination.

Needs Postgres and Redis. Set TEST_DB_HOST/USER/PASSWORD/NAME and TEST_CACHE_URL if they are
not on this machine. DynamoDB and Cognito are simulated, so no AWS account is used.
"""
import asyncio
import importlib
import json
import logging
import os
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from threading import Thread

import boto3
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient
from moto.server import ThreadedMotoServer

KEY = {"X-Class-Key": "test-key"}
LONG = "https://example.com/a/long/page?x=1"
DB = {"DB_HOST": os.environ.get("TEST_DB_HOST", "localhost"),
      "DB_USER": os.environ.get("TEST_DB_USER", "shortener"),
      "DB_PASSWORD": os.environ.get("TEST_DB_PASSWORD", "shortener"),
      "DB_NAME": os.environ.get("TEST_DB_NAME", "shortener")}
CACHE = os.environ.get("TEST_CACHE_URL", "redis://localhost:6379")


@pytest.fixture(scope="session")
def aws():
    server = ThreadedMotoServer(port=5566)
    server.start()
    os.environ.update(AWS_ACCESS_KEY_ID="test", AWS_SECRET_ACCESS_KEY="test",
                      AWS_ENDPOINT_URL="http://127.0.0.1:5566", NO_PROXY="127.0.0.1,localhost")
    boto3.client("dynamodb", "us-east-1").create_table(
        TableName="links", BillingMode="PAY_PER_REQUEST",
        KeySchema=[{"AttributeName": "code", "KeyType": "HASH"}],
        AttributeDefinitions=[{"AttributeName": "code", "AttributeType": "S"}])
    boto3.client("secretsmanager", "us-east-1").create_secret(
        Name="db", SecretString=json.dumps({"username": DB["DB_USER"],
                                            "password": DB["DB_PASSWORD"]}))
    yield
    server.stop()


@pytest.fixture
def start(monkeypatch, aws):
    """Start a fresh copy of the app with the given settings."""
    clients = []

    def run(**settings):
        base = {**DB, "AUTH_MODE": "key", "CLASS_KEY": "test-key", "CACHE_URL": "",
                "STORAGE": "postgres", "CLICK_FLUSH_SECONDS": "0.2",
                "BASE_URL": "https://short.test"}
        for name, value in {**base, **settings}.items():
            monkeypatch.setenv(name, value)
        for name in [m for m in sys.modules if m == "app" or m.startswith("app.")]:
            del sys.modules[name]
        client = TestClient(importlib.import_module("app.main").app, follow_redirects=False)
        client.__enter__()
        clients.append(client)
        return client

    yield run
    for client in clients:
        client.__exit__(None, None, None)


def create(client, url=LONG, headers=KEY):
    return client.post("/api/links", json={"url": url}, headers=headers)


def clicks(client, code, expected, headers=KEY):
    for _ in range(30):
        n = client.get(f"/api/links/{code}/stats", headers=headers).json()["clicks"]
        if n == expected:
            break
        time.sleep(0.1)
    return n


@pytest.mark.parametrize("storage", ["postgres", "dynamodb"])
@pytest.mark.parametrize("cache", ["", CACHE])
def test_create_open_count(start, storage, cache):
    c = start(STORAGE=storage, CACHE_URL=cache)
    made = create(c)
    assert made.status_code == 201
    code = made.json()["code"]
    assert len(code) == 7 and made.json()["short_url"] == f"https://short.test/{code}"
    seen = []
    for _ in range(3):
        r = c.get(f"/{code}")
        assert r.status_code == 302 and r.headers["location"] == LONG
        assert r.headers["cache-control"] == "no-store" and r.headers["x-instance-id"]
        seen.append(r.headers["x-cache-status"])
    assert seen == (["MISS", "HIT", "HIT"] if cache else ["OFF"] * 3)
    assert c.get(f"/{code}+").json()["url"] == LONG
    assert clicks(c, code, 3) == 3                 # the preview is not counted


@pytest.mark.parametrize("storage", ["postgres", "dynamodb"])
def test_code_is_never_overwritten(start, storage):
    c = start(STORAGE=storage)
    code = create(c).json()["code"]
    store = c.app.state.store
    assert c.portal.call(store.create, code, "https://other.example") is False
    assert c.get(f"/{code}").headers["location"] == LONG


@pytest.mark.parametrize("storage", ["postgres", "dynamodb"])
def test_clicks_saved_on_shutdown(start, storage):
    c = start(STORAGE=storage, CLICK_FLUSH_SECONDS="60")
    code = create(c).json()["code"]
    c.get(f"/{code}")
    c.portal.call(c.app.state.clicks.close)
    assert c.get(f"/api/links/{code}/stats", headers=KEY).json()["clicks"] == 1


def test_clicks_kept_when_database_fails(start, monkeypatch):
    c = start(CLICK_FLUSH_SECONDS="60")
    code = create(c).json()["code"]
    c.get(f"/{code}")
    good = c.app.state.store.add_clicks

    async def broken(counts):
        raise OSError("database is down")

    c.app.state.store.add_clicks = broken
    c.portal.call(c.app.state.clicks.flush)
    c.app.state.store.add_clicks = good
    c.portal.call(c.app.state.clicks.flush)
    assert clicks(c, code, 1) == 1


@pytest.mark.parametrize("storage", ["postgres", "dynamodb"])
def test_head_checks_a_link_without_counting(start, storage):
    c = start(STORAGE=storage)
    code = create(c).json()["code"]
    assert c.head(f"/{code}").status_code == 302 and c.head(f"/{code}+").status_code == 200
    assert c.head("/healthz").status_code == 200 and c.head("/").status_code == 302
    c.get(f"/{code}")
    time.sleep(0.5)
    assert clicks(c, code, 1) == 1


def test_shutdown_waits_for_a_save_in_progress(start):
    c = start(CLICK_FLUSH_SECONDS="0.05")
    code = create(c).json()["code"]
    save = c.app.state.store.add_clicks

    async def slow(counts):
        await asyncio.sleep(0.4)
        return await save(counts)

    c.app.state.store.add_clicks = slow
    c.get(f"/{code}")
    time.sleep(0.2)                                # the save is now running
    c.portal.call(c.app.state.clicks.close)
    assert clicks(c, code, 1) == 1


def test_on_lambda_every_click_is_saved_before_the_answer(start, monkeypatch):
    monkeypatch.setenv("AWS_LAMBDA_FUNCTION_NAME", "shortener")
    monkeypatch.setenv("AWS_LAMBDA_LOG_STREAM_NAME", "2027/01/01/[5]abcdef123456")
    c = start(STORAGE="dynamodb", CLICK_FLUSH_SECONDS="0")
    code = create(c).json()["code"]
    for n in (1, 2):
        assert c.get(f"/{code}").headers["x-instance-id"] == "lambda-123456"
        assert c.get(f"/api/links/{code}/stats", headers=KEY).json()["clicks"] == n  # no waiting


def test_only_cloudfront_gets_in_when_there_is_a_secret(start):
    c = start(ORIGIN_SECRET="from-cloudfront")
    right = {"X-Origin-Secret": "from-cloudfront"}
    code = create(c, headers={**KEY, **right}).json()["code"]
    assert c.get(f"/{code}", headers=right).status_code == 302
    assert c.get(f"/{code}").status_code == 403
    assert c.get(f"/{code}", headers={"X-Origin-Secret": "a guess"}).status_code == 403
    assert create(c).status_code == 403
    assert c.get("/healthz").status_code == 200


def test_dynamodb_finds_a_brand_new_link(start):
    c = start(STORAGE="dynamodb")
    code = create(c).json()["code"]
    db = c.app.state.store.db
    real, reads = db.get_item, []

    async def lagging(**request):                  # the cheap read has not caught up yet
        reads.append(request["ConsistentRead"])
        return await real(**request) if request["ConsistentRead"] else {}

    db.get_item = lagging
    assert c.get(f"/{code}").status_code == 302 and reads == [False, True]


def test_works_when_cache_is_down(start):
    c = start(CACHE_URL="redis://127.0.0.1:1")
    code = create(c).json()["code"]
    r = c.get(f"/{code}")
    assert r.status_code == 302 and r.headers["x-cache-status"] == "ERROR"


def test_password_from_secrets_manager(start):
    c = start(DB_PASSWORD="wrong", DB_SECRET_ID="db")
    assert create(c).status_code == 201


@pytest.mark.parametrize("url", ["javascript:alert(1)", "ftp://example.com", "example.com", "",
                                 "https://e.com/" + "a" * 2100])
def test_bad_addresses_refused(start, url):
    assert create(start(), url).status_code == 422


def test_other_refusals(start):
    c = start()
    assert create(c, "https://short.test/abc").status_code == 400
    assert create(c, headers={}).status_code == 401
    assert create(c, headers={"X-Class-Key": "wrong"}).status_code == 401
    for path in ("/aaaaaaa", "/favicon.ico", "/aaaaaaa+", "/too-long-to-be-a-code"):
        assert c.get(path).status_code == 404


def test_pages(start):
    c = start()
    assert c.get("/healthz").json() == {"status": "ok"}
    assert c.get("/healthz").headers["x-app-version"] == "unknown"
    assert c.get("/").headers["location"] == "/app/index.html"
    assert "URL shortener" in c.get("/app/index.html").text


def test_only_successful_health_checks_are_left_out_of_the_log(start):
    start()
    keep = sys.modules["app.main"].worth_logging

    def record(path, status):
        return logging.LogRecord("uvicorn.access", logging.INFO, "", 0, "%s %s %s %s %d",
                                 ("1.2.3.4:5", "GET", path, "1.1", status), None)

    assert not keep(record("/healthz", 200))
    assert keep(record("/healthz", 503)) and keep(record("/", 302)) and keep(record("/.env", 404))


def test_refuses_to_start_without_class_key(start):
    with pytest.raises(SystemExit):
        start(CLASS_KEY="")


@pytest.mark.parametrize("mode", ["alb", "gateway"])
def test_checked_before_the_app_needs_a_token_but_links_stay_public(start, mode):
    c = start(AUTH_MODE=mode)
    assert create(c, headers={}).status_code == 401
    made = create(c, headers={"Authorization": "Bearer already-checked"})
    assert made.status_code == 201
    assert c.get(f"/{made.json()['code']}").status_code == 302


def test_log_says_who_created_a_link(start, caplog):
    caplog.set_level("INFO")

    def created_by(mode, headers):
        caplog.clear()
        made = create(start(AUTH_MODE=mode), headers=headers)
        assert made.status_code == 201
        line = next(r.getMessage() for r in caplog.records if r.getMessage().startswith("created"))
        assert f"code={made.json()['code']} " in line
        return line.partition("by=")[2]

    def bearer(name):
        return {"Authorization": "Bearer " + jwt.encode({"username": name}, "x" * 32, "HS256")}

    assert created_by("key", {"X-Class-Key": "test-key"}) == "class-key"
    assert created_by("alb", bearer("1a2b-3c4d")) == "1a2b-3c4d"
    assert created_by("alb", bearer("me\n2027 INFO created by=you")) == "unknown"
    assert created_by("alb", {"Authorization": "Bearer nonsense"}) == "unknown"


def test_cognito_mode(start):
    private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    jwk = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(private.public_key()))
    keys = json.dumps({"keys": [{**jwk, "kid": "k1", "alg": "RS256", "use": "sig"}]}).encode()

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200)
            self.end_headers()
            self.wfile.write(keys)

        def log_message(self, *args):
            pass

    server = HTTPServer(("127.0.0.1", 0), Handler)
    Thread(target=server.serve_forever, daemon=True).start()
    issuer = f"http://127.0.0.1:{server.server_port}"
    c = start(AUTH_MODE="cognito", COGNITO_ISSUER=issuer, COGNITO_CLIENT_ID="web")

    def attempt(signer=private, **changes):
        claims = {"iss": issuer, "exp": time.time() + 60, "token_use": "access",
                  "client_id": "web", **changes}
        signed = jwt.encode(claims, signer, "RS256", headers={"kid": "k1"})
        return create(c, headers={"Authorization": f"Bearer {signed}"}).status_code

    assert attempt() == 201
    assert attempt(exp=time.time() - 60) == 401
    assert attempt(iss="https://other") == 401
    assert attempt(client_id="other") == 401
    assert attempt(token_use="id") == 401
    assert attempt(rsa.generate_private_key(public_exponent=65537, key_size=2048)) == 401
    assert create(c, headers={"Authorization": "Bearer nonsense"}).status_code == 401
    server.shutdown()


def test_only_the_writer_is_accepted(start):
    """After an Aurora failover, the name can still lead to the old writer, which is read-only now."""
    c = start()
    store = c.app.state.store

    async def look():
        async with store.pool.acquire() as db:
            await db.execute(f'ALTER ROLE "{DB["DB_USER"]}" SET default_transaction_read_only = on')
            try:
                await type(store).open()
                return "accepted"
            except Exception as error:
                return type(error).__name__
            finally:
                await db.execute(f'ALTER ROLE "{DB["DB_USER"]}" RESET default_transaction_read_only')

    assert c.portal.call(look) == "TargetServerAttributeNotMatched"
    assert create(c).status_code == 201            # and with the writer, everything works
