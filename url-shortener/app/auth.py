"""Decides who may call /api/*. Opening a short link never needs any of this."""
import asyncio
import hmac

import jwt
from fastapi import HTTPException, Request

from . import config

_keys = jwt.PyJWKClient(f"{config.COGNITO_ISSUER}/.well-known/jwks.json", timeout=5) \
    if config.AUTH_MODE == "cognito" else None


def _check_token(token):
    key = _keys.get_signing_key_from_jwt(token).key
    claims = jwt.decode(token, key, algorithms=["RS256"], issuer=config.COGNITO_ISSUER,
                        options={"require": ["exp", "iss"], "verify_aud": False})
    if claims.get("token_use") != "access" or claims.get("client_id") != config.COGNITO_CLIENT_ID:
        raise jwt.InvalidTokenError("not an access token for this app")


async def require_access(request: Request):
    if config.AUTH_MODE == "key":
        given = request.headers.get("x-class-key", "")
        if not hmac.compare_digest(given.encode(), config.CLASS_KEY.encode()):
            raise HTTPException(401, "Wrong or missing class key")
        return
    scheme, _, token = request.headers.get("authorization", "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise HTTPException(401, "Sign in first")
    if config.AUTH_MODE == "cognito":
        try:
            await asyncio.to_thread(_check_token, token)
        except jwt.PyJWKClientConnectionError:
            raise HTTPException(503, "Could not reach Cognito to check your sign-in")
        except jwt.PyJWTError:
            raise HTTPException(401, "Your sign-in is not valid or has expired")
    # AUTH_MODE=alb: the load balancer rule on /api/* has already checked the token.
