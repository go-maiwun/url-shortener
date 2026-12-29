# URL shortener

A small Python app for learning AWS. The same code runs in all five labs in the course. Only its settings change.

**Students:** start with the [lab reading](labs/README.md). It explains every AWS service in each lab and why it is used.

- **Create a link:** `POST /api/links` (needs the class key or a sign-in)
- **Open a link:** `GET /{code}` (public, replies with a 302 redirect)
- **See how a link is served:** `GET /{code}+` (public, shows the server, zone and cache result)
- **See clicks:** `GET /api/links/{code}/stats` (needs the class key or a sign-in)
- **Health check:** `GET /healthz`
- **Web page:** `/app/index.html`

Every reply from the app has `X-Instance-Id` and `X-Zone` headers. Links also have `X-Cache-Status`: `HIT`, `MISS`, `OFF`, or `ERROR` if the cache can't be reached.

## Run it on your computer

You need [Docker Desktop](https://www.docker.com/products/docker-desktop/), but no AWS account. In a terminal, in this folder, run:

```bash
docker compose up --build
```

The first start takes a few minutes while Docker downloads what it needs. When you see `Uvicorn running` twice, open:

- http://localhost:8000 for Postgres with a cache, like lab 3
- http://localhost:8001 for DynamoDB with no cache, like lab 5

The class key for both is `classroom`.

### Things to try

1. Create a link, open it, wait about 5 seconds, then select **Refresh count**. It should show 1.
2. On port 8000, select **Look up link** twice. The cache column should show `MISS` or `HIT` first, then `HIT`. On port 8001 it always shows `OFF`.
3. Enter a wrong class key. The page should refuse to create the link.
4. In a second terminal, run `docker compose stop cache`. Links on port 8000 still open, and the cache column shows `ERROR`. Run `docker compose start cache` to bring it back.

Press Ctrl+C to stop. To also delete the test data, run `docker compose down -v`.

### Without Docker

You need Python 3.11 or newer and Postgres, with a database and user both named `shortener`. These commands are for macOS and Linux.

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
export CLASS_KEY=choose-a-key DB_PASSWORD=your-password
.venv/bin/uvicorn app.main:app --port 8000
```

The app creates its Postgres table when it starts.

## Deploy to EC2

You build the AWS parts by hand in the console first. From lab 2d on, [Terraform](terraform/README.md) builds them. These scripts do the rest. Unless the table says otherwise, they run on the server, which must be Amazon Linux 2023:

| Script | Used in | What it does |
|---|---|---|
| `deploy/lab1-setup.sh` | Lab 1 | Installs Docker, then runs the app, Postgres and Caddy (HTTPS) |
| `deploy/setup-monitoring.sh` | Lab 1 | Installs the CloudWatch agent, which reports memory and disk space |
| `deploy/bake.sh` | Lab 1, on a temporary server | Prepares a clean server to make an AMI from, and refuses one that holds secrets |
| `deploy/check.sh` | All labs | Checks DNS, the app, the server and the certificate, and suggests fixes |
| `deploy/check-network.sh` | Lab 2a, in AWS CloudShell | Checks your VPC, subnets, routes and security groups, and names anything wrong |
| `deploy/push-image.sh` | Labs 2 to 5, on a temporary build server | Builds the image and stores it in Amazon ECR |
| `deploy/create-state-bucket.sh` | Lab 2d, on your computer | Makes the private bucket that holds Terraform's state |
| `deploy/check-cleanup.sh` | Labs 2 to 5, on your computer or in CloudShell | Lists anything that is still there after you delete everything |
| `deploy/user-data.sh` | Labs 2b and 2c | Goes in the launch template that you make by hand, so new servers set themselves up. Terraform has its own copy. Lab 1 has a shorter script in the guide |

For lab 1, run this on the server:

```bash
sudo ./deploy/lab1-setup.sh maria.example.com CLASS-KEY
```

You can run it again at any time. Links and the database password are kept.

[Lab 1](labs/lab-1/README.md#backups-the-options-and-when-to-use-each) also explains how to back up, restore and monitor the server.

## Read the code

Start with `app/main.py`. It lists every address the app answers and what happens when someone opens a link. `app/__init__.py` says what each of the other files does. Notes in the code explain why things are done the way they are.

## Settings for each lab

In lab 1, `lab1-setup.sh` fills these in for you. From lab 2, change them in the settings block of `user-data.sh`.

| Setting | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 |
|---|---|---|---|---|---|
| `BASE_URL` | your https address | same | same | same | same |
| `AUTH_MODE` | `key` | `key` | `key` | `alb` | `alb` |
| `CLASS_KEY` | class key | class key | class key | | |
| `STORAGE` | `postgres` | `postgres` | `postgres` | `postgres` | `dynamodb` |
| `DB_HOST` | `postgres` (the container) | RDS endpoint | RDS endpoint | Aurora writer endpoint | |
| `DB_PASSWORD` | created by the script | | | | |
| `DB_SECRET_ID` | | secret name or ARN | same | Aurora's secret | |
| `CACHE_URL` | | | `rediss://endpoint:6379` | same | |
| `TABLE_NAME` | | | | | `links` |

`DB_NAME` and `DB_USER` are both `shortener` unless you set them. `AWS_REGION` is `us-east-1` unless you set it. `rediss://` (two s's) means an encrypted connection, so turn on encryption in transit when you create the cache. Without it, use `redis://`.

**Database secret:** JSON with a `password` field, which is what RDS creates. The app picks up a changed password by itself.

**DynamoDB table:** partition key `code`, type String.

**IAM role:** `AmazonSSMManagedInstanceCore` and `CloudWatchAgentServerPolicy` (all), `AmazonEC2ContainerRegistryPullOnly` (2 to 5), `secretsmanager:GetSecretValue` on the secret (2 to 4), and `dynamodb:GetItem`, `PutItem` and `UpdateItem` on the table (5).

### Labs 4 and 5

- Upload everything in `static/` to S3 under `app/`. Edit `config.json` first: set `auth` to `cognito`, and fill in `cognitoDomain` (starting with `https://`) and `clientId`.
- Create the Cognito app client without a secret. Allow the authorization code flow and the `openid` scope. Set the callback and sign-out addresses to `https://your-address/app/index.html`.
- **With `AUTH_MODE=alb`, the app trusts the load balancer.** Only use it when the load balancer checks the token on `/api/*` and nothing else can reach the servers.
- If the load balancer can't check tokens, use `AUTH_MODE=cognito`. The app then checks them itself, using `COGNITO_ISSUER` (`https://cognito-idp.REGION.amazonaws.com/POOL_ID`) and `COGNITO_CLIENT_ID`.

## Design choices worth discussing

- **Clicks are counted in memory and saved every 5 seconds.** Opening a link never waits for a write, but a crash loses the last few seconds of counts.
- **Redirects are 302, not 301.** Browsers can remember a 301 and stop asking the server, so later clicks would not be counted.
- **If the cache fails, links still work.** They are read from the database instead.
- **The health check ignores the database.** Otherwise one database problem would make Auto Scaling replace every server.

## Tests

You need Postgres (user, password and database all `shortener`) and Redis running locally. DynamoDB, Secrets Manager and Cognito are simulated.

```bash
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest
```
