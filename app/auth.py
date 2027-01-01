"""Decides who may create links and see click counts (every address under /api/).

Opening a short link never needs any of this. Anyone can do that.

There are four ways to check, chosen by AUTH_MODE. See config.py for which lab uses which.
"""
import asyncio
import hmac
import re

import jwt
from fastapi import HTTPException, Request

from . import config

# Cognito signs its tokens with a private key that only Cognito has. Anyone can check the
# signature with the matching public key, which Cognito publishes at this address.
_keys = jwt.PyJWKClient(f"{config.COGNITO_ISSUER}/.well-known/jwks.json", timeout=5) \
    if config.AUTH_MODE == "cognito" else None


def _check_token(token):
    """Raise an error unless this is a real, unexpired Cognito token made for this app."""
    key = _keys.get_signing_key_from_jwt(token).key
    claims = jwt.decode(token, key, algorithms=["RS256"], issuer=config.COGNITO_ISSUER,
                        options={"require": ["exp", "iss"], "verify_aud": False})
    # The signature is good. Now make sure it is the right kind of token, for the right app.
    if claims.get("token_use") != "access" or claims.get("client_id") != config.COGNITO_CLIENT_ID:
        raise jwt.InvalidTokenError("not an access token for this app")


def _name_in(token):
    """The person a token belongs to, for the log. Only call this AFTER the token was checked."""
    try:
        name = str(jwt.decode(token, options={"verify_signature": False}).get("username", ""))
    except jwt.PyJWTError:
        return "unknown"
    # Only plain characters, so that nobody can write fake lines into the log.
    return name if re.fullmatch(r"[\w.@+-]{1,128}", name) else "unknown"


async def require_access(request: Request):
    """Runs before every /api/ request. An error here stops the request.

    Returns who is asking. With a shared key, nobody can know."""
    # Labs 1 to 3: compare the key that was sent with the one in the settings.
    if config.AUTH_MODE == "key":
        given = request.headers.get("x-class-key", "")
        # compare_digest always takes the same time. An ordinary == stops at the first wrong
        # letter, and an attacker could measure that to guess the key bit by bit.
        if not hmac.compare_digest(given.encode(), config.CLASS_KEY.encode()):
            raise HTTPException(401, "Wrong or missing class key")
        return "class-key"

    # From lab 4b: the browser sends "Authorization: Bearer <token>".
    scheme, _, token = request.headers.get("authorization", "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise HTTPException(401, "Sign in first")
    if config.AUTH_MODE == "cognito":
        try:
            # This can wait for the network, so it runs on the side and blocks nobody else.
            await asyncio.to_thread(_check_token, token)
        except jwt.PyJWKClientConnectionError:
            raise HTTPException(503, "Could not reach Cognito to check your sign-in")
        except jwt.PyJWTError:
            raise HTTPException(401, "Your sign-in is not valid or has expired")
    # AUTH_MODE=alb: the load balancer rule on /api/* has already checked the token.
    # AUTH_MODE=gateway: API Gateway has done the same. Nothing else can reach the app.
    return _name_in(token)
