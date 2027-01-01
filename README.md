# URL shortener

A small Python app for learning AWS. It makes short links, such as `https://maria.example.com/aB3xK9p`, and sends visitors on to the long address.

You run this **same app in six different ways**, from one server to no servers at all. Each design solves a problem of the one before, and brings a new one. The course is about AWS, not about writing code.

![Six designs for the same app. Lab 1 costs $13 a month, lab 2 $109, lab 3 $119, lab 4 $175, lab 5 $77 and lab 6 $8. Each one is good at something, and brings a challenge.](labs/designs.png)

## Why I built this course

I teach cloud engineering, and these are the labs I use in my own class.

Many people can launch a server in AWS. Far fewer know what to do when it stops at night, when a password leaks, or when somebody deletes the wrong thing. **That second part is the job,** so that is what I teach.

In these labs, getting it to work is only the beginning. You break it, find out why, repair it, measure it, pay for it, and take it down again.

You also learn to choose. The biggest design here is not the best one, and you will delete most of it. **Every solution brings a new challenge,** and an engineer knows which one is easier to live with.

I built and ran every lab on a real AWS account before giving it to my students. This is the course I wish somebody had given me.

## What you will be able to do

**You arrive able to launch a server. You leave able to be responsible for a system.**

By the end, you can:

- **Build** the same system by hand, with Terraform, and through a pipeline, and say when each one makes sense.
- **Notice** that something is wrong, even when every alarm is green.
- **Recover** from a dead server, a deleted link, a leaked key and a lost Region.
- **Change** a running system safely: read the plan first, release in small steps, and go back when it fails.
- **Protect** it: give each part only the permissions it needs, and check that the locks really hold.
- **Measure** before you decide, and explain what a design costs and why.
- **Choose** between six designs for a real company, and defend your choice.

This course does not prepare you for a certification, and you will not know every AWS service. You will know how to ask the question that matters for any of them: **what new problem does this give me, and is it easier to live with than the old one?**

## Start here

| You are | Start with |
|---|---|
| **A student** | The [lab reading](labs/README.md). It shows all the labs in order, and explains every AWS service and why it is used. Your instructor gives you a step-by-step guide for each lab |
| **Here without a class** | [Use this repository without the course](labs/ON-YOUR-OWN.md) |
| **Only curious about the app** | [Run it on your computer](#run-it-on-your-computer). It is free, and needs no AWS account |

> **Everything that you build in AWS costs money until you delete it,** from 1 to 26 cents an hour. Set a budget alert before you begin, and clean up after every session. `deploy/check-cleanup.sh` shows what is left.

## Find your way around

| Folder | What is in it |
|---|---|
| [`labs/`](labs/README.md) | A reading page, a diagram and notes for each lab |
| [`terraform/`](terraform/README.md) | The AWS design as code, with one complete folder per lab |
| [`deploy/`](deploy/README.md) | Scripts that set up servers and check your work |
| `.github/workflows/` | The pipelines, which are [explained here](terraform/pipeline/README.md) |
| `app/`, `static/` | The app and its web page. The same in every lab |
| `local/`, `compose.yaml` | For running the app on your own computer |
| `tests/` | Checks that the app works |

## How you build each lab

| Lab | How |
|---|---|
| 1, 2a to 2c | By hand in the AWS console, with help from the scripts |
| 2d to 2f | The same lab 2, with [Terraform](terraform/README.md) on your own computer |
| 2g and later | With Terraform, run by GitHub Actions |
| 2h and later | New versions of the app are also tested, built and released through GitHub |

## The course repository, and yours

This repository is **public**, and it is never connected to an AWS account. From lab 2g, you work in a **private copy** of your own:

1. Choose **Use this template**, then **Create a new repository**, and make it **Private**.
2. Connect it to your account, as [explained here](terraform/pipeline/README.md).

### Get new course files into your copy

**Only once,** tell your copy where the course repository is:

```bash
git remote add course GITHUB-ADDRESS-OF-THIS-REPOSITORY
```

**Every time,** bring in the new files on a new branch:

```bash
git switch main && git pull --prune && git switch -c course-update-1 \
  && git fetch course \
  && git archive course/main | tar x --exclude=terraform/app-version.txt
git status
```

`git status` must begin with the name of your new branch, not with `main`. If Git says:

- **the branch already exists:** choose another name, such as `course-update-2`.
- **'course' does not appear to be a git repository:** do the "only once" step. You are already on the new branch, so then run only the lines from `git fetch` on.

**Two folders have almost the same name.** Check that you are in your private copy: `git remote get-url origin` must end in `url-shortener-lab.git`.

Read what changed, then add it, commit it and open a pull request. The command leaves out `app-version.txt`, so you keep running your own version of the app. **It replaces course files that you edited,** but not files that only you have. So settings that you changed in `variables.tf`, such as `sign_in`, `storage` or `compute`, go back to the course's value. Look for them in `git diff`.

## What the app does

- **Create a link:** `POST /api/links` (needs the class key or a sign-in)
- **Open a link:** `GET /{code}` (public, replies with a 302 redirect)
- **See how a link is served:** `GET /{code}+` (public, shows the server, zone and cache result)
- **See clicks:** `GET /api/links/{code}/stats` (needs the class key or a sign-in)
- **Health check:** `GET /healthz`
- **Web page:** `/app/index.html`

Every reply from the app has `X-Instance-Id`, `X-Zone` and `X-App-Version` headers. Links also have `X-Cache-Status`: `HIT`, `MISS`, `OFF`, or `ERROR` if the cache can't be reached.

## Run it on your computer

You need [Docker Desktop](https://www.docker.com/products/docker-desktop/), but no AWS account. In a terminal, in this folder, run:

```bash
docker compose up --build
```

The first start takes a few minutes while Docker downloads what it needs. When you see `Uvicorn running` twice, open:

- http://localhost:8000 for Postgres with a cache, like lab 3
- http://localhost:8001 for DynamoDB with no cache, like labs 5 and 6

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

## Read the code

Start with `app/main.py`. It lists every address the app answers and what happens when someone opens a link. `app/__init__.py` says what each of the other files does. Notes in the code explain why things are done the way they are.

## Settings for each lab

You rarely set these yourself. In lab 1, `lab1-setup.sh` fills them in. In labs 2b and 2c, you change them in `deploy/user-data.sh`. From lab 2d, Terraform fills them in. In lab 6, they are environment variables of the Lambda function.

| Setting | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 | Lab 6 |
|---|---|---|---|---|---|---|
| `BASE_URL` | your https address | same | same | same | same | same |
| `AUTH_MODE` | `key` | `key` | `key` | 4a: `key`, then `alb` | `alb` | `gateway` |
| `CLASS_KEY` | class key | class key | class key | 4a only | | |
| `STORAGE` | `postgres` | `postgres` | `postgres` | `postgres` | `dynamodb` | `dynamodb` |
| `DB_HOST` | `postgres` (the container) | RDS endpoint | RDS endpoint | RDS endpoint, and Aurora's from 4c | | |
| `DB_PASSWORD` | created by the script | | | | | |
| `DB_SECRET_ID` | | secret name or ARN | same | same, and Aurora's from 4c | | |
| `CACHE_URL` | | | `rediss://endpoint:6379` | same | | |
| `TABLE_NAME` | | | | | `links` | `links` |
| `CLICK_FLUSH_SECONDS` | | | | | | `0` |
| `ORIGIN_SECRET` | | | | | | from 6b |

`DB_NAME` and `DB_USER` are both `shortener` unless you set them. `AWS_REGION` is `us-east-1` unless you set it. `rediss://` (two s's) means an encrypted connection, which Terraform turns on for the cache. On your own computer, the address starts with `redis://`.

**Database secret:** JSON with a `password` field, which is what RDS creates. The app picks up a changed password by itself.

**DynamoDB table:** partition key `code`, type String.

**IAM role of the servers:** `AmazonSSMManagedInstanceCore` and `CloudWatchAgentServerPolicy` (all), `AmazonEC2ContainerRegistryPullOnly` (2 to 5), `secretsmanager:GetSecretValue` on the secret (2 to 4), and `dynamodb:GetItem`, `PutItem` and `UpdateItem` on the table (5). Lambda has a role of its own (6), with the same three DynamoDB actions, and two for writing logs.

### From lab 4b: sign-in

**You don't do any of this yourself.** Terraform does it, when you change the setting `sign_in` to `cognito` in lab 4b. This is what it does:

- It stores the web page in S3, with a file `config.json` that tells the page how people sign in, and where.
- It makes a Cognito client for the page, without a secret. After a sign-in, Cognito sends people back to `https://your-address/app/index.html`, and nowhere else.
- It sets `AUTH_MODE=alb`. **Then the app trusts the load balancer.** That is safe only because the load balancer checks the token on `/api/*`, and nothing else can reach the servers. In lab 6, API Gateway takes over this check, and the setting is `gateway`.

If the load balancer can't check tokens, set `token_check` to `app` in Terraform. That means `AUTH_MODE=cognito`: the app then checks them itself, using `COGNITO_ISSUER` (`https://cognito-idp.REGION.amazonaws.com/POOL_ID`) and `COGNITO_CLIENT_ID`.

## Design choices worth discussing

- **Clicks are counted in memory and saved every 5 seconds.** Opening a link never waits for a write, but a crash loses the last few seconds of counts. On Lambda, each click is saved at once, because Lambda freezes the app after every answer.
- **Redirects are 302, not 301.** Browsers can remember a 301 and stop asking the server, so later clicks would not be counted.
- **If the cache fails, links still work.** They are read from the database instead.
- **The health check ignores the database.** Otherwise one database problem would make Auto Scaling replace every server.

## Tests

You need Postgres (user, password and database all `shortener`) and Redis running locally. DynamoDB, Secrets Manager and Cognito are simulated.

```bash
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest
```

## License

You may use, change and share everything in this repository, also in your own classes, under the [MIT License](LICENSE). Keep the license text with your copy. It comes without any warranty: **you pay for what you build in your own AWS account.**

AWS and the names of its services belong to Amazon. This is an independent course, and AWS has not reviewed it.
