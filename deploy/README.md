# Scripts

Each script starts with a note that says what it does and how to run it. Run them from the main folder, for example `./deploy/check.sh maria.example.com`.

## Lab 1: on the server

| Script | What it does |
|---|---|
| `lab1-setup.sh` | Installs Docker, then runs the app, Postgres and Caddy (HTTPS) |
| `setup-monitoring.sh` | Installs the CloudWatch agent, which reports memory and disk space |
| `bake.sh` | Prepares a clean, temporary server to make an AMI from, and refuses one that holds secrets |

## Lab 2, built by hand (2a to 2c)

| Script | Where it runs | What it does |
|---|---|---|
| `check-network.sh` | CloudShell | Checks the VPC, subnets, routes and security groups, and names anything wrong |
| `push-image.sh` | A temporary build server | Builds the app image and stores it in ECR. From lab 2h, GitHub does this |
| `user-data.sh` | Every new server, by itself | Sets up a server. You fill in four values and paste it in the launch template. From lab 2d, Terraform has its own copy |

## Lab 2 with Terraform, and later labs

| Script | Where it runs | What it does |
|---|---|---|
| `create-state-bucket.sh` | Your computer, once | Makes the private bucket that holds Terraform's state |
| `load-test.py` | CloudShell | From lab 3: sends your own site many visits, and shows how much work the database had. In lab 4, WAF blocks it |
| `change-link.sh` | CloudShell | Lab 3b: corrects a link in the database without telling the cache |
| `check-cloudfront.sh` | CloudShell | A week before lab 4: checks that AWS lets your account use CloudFront |
| `try-token.py` | CloudShell | Lab 4b: sends false tokens and your real one, and shows who refuses them |
| `check-database-version.sh` | CloudShell | Before lab 4c: checks that RDS and Aurora both offer the database version in our code |
| `watch-failover.py` | CloudShell | Lab 4c: opens links once a second while the database fails over, and measures how long they fail or wait |
| `copy-links.sh` | CloudShell | Lab 5a: copies the links from Postgres to DynamoDB. You can run it again, and it adds only what is missing |
| `sample-links.py` | CloudShell | Lab 5b: fills the table with sample links, so that there is something to search |
| `popular-links.py` | CloudShell | Lab 5b: finds the ten most popular links, and shows what that question costs |
| `measure-distance.sh` | CloudShell, in a Region far away | Lab 4a: measures how long a distant visitor waits |

## Every lab

| Script | Where it runs | What it does |
|---|---|---|
| `check.sh` | Lab 1: the server. Later: CloudShell | Checks DNS, the app, the server and the certificate, and suggests fixes |
| `check-cleanup.sh` | CloudShell or your computer | From lab 2: lists anything that is left after you delete everything. With `--all`, after the last class, it also lists what you kept during the course |
| `finish-course.sh` | CloudShell | The very last step of the course: deletes the app images, the state bucket and the server images from lab 1. It asks first, and there is no way back. Never run it between two labs |

The `check` scripts only look, and never change anything. The one exception is `check-cloudfront.sh`: it makes one CloudFront distribution that is switched off, and deletes it again.
