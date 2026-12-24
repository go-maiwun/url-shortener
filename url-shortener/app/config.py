"""All settings come from environment variables, so one app fits all five labs."""
import os


def _env(name, default=""):
    return os.environ.get(name, default).strip()


BASE_URL = _env("BASE_URL").rstrip("/")            # e.g. https://maria.example.com
AWS_REGION = _env("AWS_REGION", "us-east-1")

# Storage: "postgres" (labs 1 to 4) or "dynamodb" (lab 5)
STORAGE = _env("STORAGE", "postgres")
DB_HOST = _env("DB_HOST", "localhost")
DB_PORT = int(_env("DB_PORT", "5432"))
DB_NAME = _env("DB_NAME", "shortener")
DB_USER = _env("DB_USER", "shortener")
DB_PASSWORD = _env("DB_PASSWORD")                  # lab 1 only
DB_SECRET_ID = _env("DB_SECRET_ID")                # Secrets Manager, labs 2 to 4
DB_POOL_SIZE = int(_env("DB_POOL_SIZE", "5"))      # per worker process
TABLE_NAME = _env("TABLE_NAME", "links")           # DynamoDB, lab 5

# Cache: leave empty to run without one
CACHE_URL = _env("CACHE_URL")                      # e.g. rediss://my-cache:6379
CACHE_TTL = int(_env("CACHE_TTL", "3600"))         # seconds

# Who may call /api/*:
#   key     - callers send the shared class key (labs 1 to 3)
#   alb     - the load balancer has already checked the Cognito token (labs 4 and 5)
#   cognito - the app checks the Cognito token itself (fallback for labs 4 and 5)
AUTH_MODE = _env("AUTH_MODE", "key")
CLASS_KEY = _env("CLASS_KEY")
COGNITO_ISSUER = _env("COGNITO_ISSUER").rstrip("/")
COGNITO_CLIENT_ID = _env("COGNITO_CLIENT_ID")

CLICK_FLUSH_SECONDS = float(_env("CLICK_FLUSH_SECONDS", "5"))


def check():
    """Stop at startup with a clear message instead of failing on the first request."""
    if STORAGE not in ("postgres", "dynamodb"):
        raise SystemExit(f"STORAGE must be 'postgres' or 'dynamodb', not '{STORAGE}'")
    if AUTH_MODE not in ("key", "alb", "cognito"):
        raise SystemExit(f"AUTH_MODE must be 'key', 'alb' or 'cognito', not '{AUTH_MODE}'")
    if AUTH_MODE == "key" and not CLASS_KEY:
        raise SystemExit("Set CLASS_KEY, or anyone could create links")
    if AUTH_MODE == "cognito" and not (COGNITO_ISSUER and COGNITO_CLIENT_ID):
        raise SystemExit("AUTH_MODE=cognito needs COGNITO_ISSUER and COGNITO_CLIENT_ID")
