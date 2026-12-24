# Lab 2: Load balancer and RDS

![Architecture for lab 2](architecture.png)

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The problem from lab 1:** when you stopped the server, the site went down.

**The fix:** run several identical servers in different Availability Zones, and move the data off them. Now any server can fail without losing the site or its data.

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
- **Remember:** it calls `/healthz` on each server and stops sending requests to any that fail. It also replaces Caddy: it holds the certificate and handles HTTPS.

### Amazon EC2 Auto Scaling: the server manager

- **What it is:** a service that keeps the number of servers you ask for running.
- **Why we use it:** if a server fails, it starts a new one. It can also add servers when traffic grows and remove them when traffic falls.
- **Remember:** new servers are built from a **launch template**, which includes a startup script. Nobody signs in to set them up, so no server should hold anything you can't afford to lose.

### Amazon RDS: the managed database

- **What it is:** a database that AWS runs for you. Ours is Postgres, the same as in lab 1.
- **Why we use it:** all servers must share the same data, so it can't live on any one of them. RDS also handles backups, updates and failover.
- **Remember:** with **Multi-AZ**, RDS keeps a standby copy in another zone. Every write is saved in both places. If the primary fails, the standby takes over. You can't read from this standby; it exists for safety, not speed.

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
- **Remember:** to update the app, push a new image and then replace the servers.

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53 | Points your name to the load balancer instead of one server |
| VPC | Now your own network, with public and private subnets in three zones |
| Security groups | One per layer: the database accepts only the app servers, which accept only the load balancer |
| IAM | The role now also allows downloading the image and reading the secret |
| Systems Manager | Opens a terminal on servers that have no public address |
| CloudWatch | Collects the logs of all servers in one place |

## What this design does not solve

- Every link opened is a database query. One very popular link can keep the database busy with the same question.
- All servers are in one region, so users far away wait longer.
- Anyone with the class key can create links.

## Check your understanding

1. The load balancer is in public subnets and the servers are in private ones. Why?
2. What is the difference between an Internet Gateway and a NAT Gateway?
3. A server fails its health check. What does the load balancer do, and what does Auto Scaling do?

**Next:** [Lab 3](../lab-3/README.md) takes pressure off the database.
