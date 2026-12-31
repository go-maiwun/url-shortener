# Lab 2: Load balancer and RDS

![Architecture for lab 2](architecture.png)

> **Before you start:** new AWS accounts can often run only five vCPUs of standard servers at once, and each `t3.micro` uses two. That is why we run two servers here. If you still have your lab 1 server, stop it. This lab does not need it. You can ask for more in **Service Quotas**, which is free but can take a day or more.

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The problem from lab 1:** when you stopped the server, the site went down.

**The fix:** run several identical servers in different Availability Zones, and move the data off them. Now any server can fail without losing the site or its data.

## How you build it

You build this design **twice**: first by hand, so that you understand every part, and then as code, so that you never have to click through it again.

| Session | What you do |
|---|---|
| 2a: Network | VPC, subnets, route tables and security groups, by hand |
| 2b: Data and image | The database, the app image and the roles, by hand |
| 2c: App | Load balancer, servers and alarms, by hand. Then you break it |
| 2d: First steps | The network again, with Terraform |
| 2e: The whole system | Everything else, with Terraform |
| 2f: Living with it | Unwanted changes, a leaked key, and a full rebuild |
| 2g: Infrastructure pipeline | GitHub runs Terraform, after somebody has read the plan |
| 2h: App pipeline | GitHub tests and builds the app. You release a version, and roll it back |

The code is in [`terraform/lab-2`](../../terraform/README.md), and the pipeline is explained in [Let GitHub build and deploy](../../terraform/pipeline/README.md).

## How a request travels

1. A user opens the app.
2. The browser asks Route 53 for the address, which is now the load balancer's.
3. The browser sends an HTTPS request.
4. The request enters through the Internet Gateway and reaches the load balancer.
5. The load balancer decrypts it and forwards it to a healthy server.
6. The server reads from or writes to the RDS database.

## New services

### Elastic Load Balancing: the front door

- **What it is:** a managed service that spreads requests across servers. We use an **Application Load Balancer (ALB)**, which understands HTTP.
- **Why we use it:** visitors need one address, even though the servers behind it come and go.
- **Remember:** it calls `/healthz` on each server and stops sending requests to any that fail. In lab 1, stopping only the app left every alarm green. This is the fix. It also replaces Caddy: it holds the certificate and handles HTTPS.

### Amazon EC2 Auto Scaling: the server manager

- **What it is:** a service that keeps the number of servers you ask for running.
- **Why we use it:** if a server fails, it starts a new one. It can also add servers when traffic grows and remove them when traffic falls.
- **How many:** we keep **two** running, in different zones. If one zone fails, the replacement can start in the third.
- **Remember:** new servers are built from a **launch template**. It holds everything you chose by hand in lab 1: the image, server type, security group, IAM role and startup script. Nobody signs in to set them up, so no server should hold anything you can't afford to lose.

Three services work together to repair a failure. You test this in lab 2c:

![An app server stops working. The load balancer notices and stops sending visitors to it, Auto Scaling replaces it, and CloudWatch emails you.](self-repair.png)

### Amazon RDS: the managed database

- **What it is:** a database that AWS runs for you. Ours is Postgres, the same as in lab 1.
- **Why we use it:** all servers must share the same data, so it can't live on any one of them. RDS also handles backups, updates and failover.
- **Remember:** with **Multi-AZ**, RDS keeps a standby copy in another zone. Every write is saved in both places. If the primary fails, the standby takes over. You can't read from this standby; it exists for safety, not speed. We add it **last**, because some free accounts may not allow it.
- **Backups:** RDS takes one every day by itself. You choose how many days to keep. We keep one, because free accounts may not allow more. Restoring a backup creates a **new** database with a new address.

### Private subnets and the NAT Gateway

- **What they are:** a private subnet has no direct route to or from the internet. A **NAT Gateway** lets servers in it start connections *out*, while nothing outside can start a connection *in*.
- **Why we use them:** visitors only need to reach the load balancer. The servers and database are safer where nobody can reach them directly. The servers still need a way out, to download the app image and reach AWS services.
- **Remember:** the NAT Gateway must be in a **public** subnet. You pay for it by the hour, even when idle, so delete it when you pause. We use one to save money. In production, you would normally have one per zone.

### AWS Certificate Manager (ACM): the certificate

- **What it is:** a service that issues and renews certificates for use with AWS services.
- **Why we use it:** it replaces Let's Encrypt. The certificate is free, attaches to the load balancer and renews itself.
- **Remember:** you prove that you own the name by adding a record to your DNS zone. Leave the record there, because renewal needs it.

### AWS Secrets Manager: the password safe

- **What it is:** an encrypted store for passwords and other secrets.
- **Why we use it:** every new server needs the database password. Putting it in the launch template would show it to anyone who can view the template. Instead, the app fetches it using its IAM role.
- **Remember:** Secrets Manager can change the password automatically. The app picks up the new one by itself.

### Amazon ECR: the image store

- **What it is:** a private registry for Docker images.
- **Why we use it:** servers now start by themselves, so nobody is there to build the app. You build the image once, and every server downloads the same copy.
- **Who builds it:** a temporary **build server**. You launch it, build and push the image, and terminate it. It has its own IAM role, `shortener-builder`, because the servers that visitors reach must never be able to change the image.
- **From lab 2h,** GitHub Actions does this job, and the build server is no longer needed. Every image gets its own version, so you can go back to an older one.
- **Remember:** to update the app, store a new image and then replace the servers.

## New tools

These are not in the diagram, because no visitor ever reaches them.

### Terraform: the design as code

- **What it is:** a tool that reads files describing what you want, compares them with what is in AWS, and makes the difference.
- **Why we use it:** nobody has to remember the steps, anybody can read the design, and a lost system is back in minutes.
- **Remember:** it rebuilds your **system**, not your **data**. The links in the database still need backups.

### GitHub Actions: the pipeline

- **What it is:** a service that runs commands for you when something happens in your repository.
- **Why we use it:** changes no longer depend on one person's computer, and somebody reads the plan before anything changes.
- **Remember:** it signs in to AWS with a temporary identity, so there is no key to steal. But whoever can merge to `main` can change your AWS account.

![How a change travels from a pull request to AWS](../../terraform/pipeline/delivery.png)

The app has a pipeline of its own. It tests and builds every change, but **building is not releasing**. Visitors get a new version only when somebody changes one line, in a pull request:

![How a new version of the app reaches visitors, and how to roll it back](../../terraform/pipeline/release.png)

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53 | Points your name to the load balancer instead of one server |
| VPC | Now your own network, with public and private subnets in three zones |
| Security groups | One per layer: the database accepts only the app servers, which accept only the load balancer |
| IAM | The role now also allows downloading the image and reading the secret |
| Systems Manager | Opens a terminal on servers that have no public address |
| CloudWatch and SNS | Collect the logs of all servers in one place, and email you about unhealthy servers, errors and the database |

## Every solution brings a new challenge

This design solves lab 1's problem and brings new ones:

- Sharing data means a database that every server depends on.
- Two servers can run different versions of the app during an update.
- You can't fix a server by hand any more. The next one won't have your fix.
- There are many more parts to connect, watch and pay for.
- One Terraform command can delete everything, and its state must be protected.
- The pipeline is a new way into your AWS account.
- Tests only catch the mistakes that somebody thought of.

## What this design does not solve

- Every link opened is a database query. One very popular link can keep the database busy with the same question.
- Everything is in one Region. Users far away wait longer, and losing the Region takes the site down. **High availability is not disaster recovery.**
- Anyone with the class key can create links.

## Check your understanding

1. The load balancer is in public subnets and the servers are in private ones. Why?
2. What is the difference between an Internet Gateway and a NAT Gateway?
3. A server fails its health check. What does the load balancer do, and what does Auto Scaling do?
4. `terraform plan` says "No changes". Can somebody still have opened a port in the console?
5. Why does a pull request use a different role from an apply?
6. A new version of the app is in ECR. Why don't visitors see it yet, and why is that a good thing?

**Next:** [Lab 3](../lab-3/README.md) takes pressure off the database.
