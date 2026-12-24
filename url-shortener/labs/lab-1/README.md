# Lab 1: One server

![Architecture for lab 1](architecture.png)

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The goal:** put a working app on the internet in the simplest way that is still safe.

One EC2 server runs everything: the app, its database, and the program that provides HTTPS. This is cheap and easy to understand. It also means that if the server stops, everything stops.

## How a request travels

1. A user opens a short link in a browser.
2. The browser asks Route 53 for the server's address.
3. The browser sends an HTTPS request to that address.
4. The request enters the VPC through the Internet Gateway and reaches the server.
5. The app looks up the link in Postgres, which stores its data on the EBS volume, and replies with a redirect.

## The services

### Amazon EC2: the server

- **What it is:** a virtual server that you pay for only while it runs.
- **Why we use it:** the app needs a computer to run on, and EC2 gives us full control of one.
- **Remember:** you are responsible for what runs on it, including software updates. A stopped server costs nothing for computing, but you still pay for its disk.

### Amazon EBS: the disk

- **What it is:** a network disk attached to your server.
- **Why we use it:** the links must survive when the server stops. Data on EBS stays; data in the server's memory does not.
- **Remember:** a volume lives in one Availability Zone. A **snapshot** is a backup copy, and you can use it to create a new volume in another zone.

### Amazon VPC: the private network

- **What it is:** your own isolated network inside AWS. This lab uses the default one in your account.
- **Why we use it:** every EC2 server must be in a network, and the network controls what can reach it.
- **Its parts in this lab:**
  - **Public subnet:** a section of the network with a route to the internet.
  - **Internet Gateway:** the connection between the VPC and the internet, in both directions.
  - **Security group:** a firewall around the server. We open only ports 80 (HTTP) and 443 (HTTPS). Replies to allowed traffic are let through automatically.

### Elastic IP: the fixed address

- **What it is:** a public address that belongs to your account until you release it.
- **Why we use it:** a server's normal public address changes when you stop and start it, which would break your DNS record.
- **Remember:** you pay for it by the hour, even while the server is stopped.

### Amazon Route 53: DNS

- **What it is:** AWS's DNS service. It turns a name such as `maria.example.com` into an address.
- **Why we use it:** people remember names, not numbers. HTTPS certificates are also issued for names.
- **Remember:** Route 53 tells browsers where to go. It does not issue certificates.

### AWS IAM: permissions

- **What it is:** the service that decides who can do what in your account.
- **Why we use it:** the server needs permission to send logs and accept terminal sessions. An **IAM role** gives it temporary credentials that AWS renews automatically.
- **Remember:** never store access keys on a server. If someone copies a key, they can use it from anywhere.

### AWS Systems Manager: the terminal

- **What it is:** a set of tools for managing servers. We use one of them, **Session Manager**.
- **Why we use it:** it opens a terminal in your browser. We need no SSH key and no open port 22, which attackers scan for constantly.
- **Remember:** the server connects *out* to Systems Manager. Nothing connects in.

### Amazon CloudWatch: the logs

- **What it is:** AWS's service for logs, measurements and alarms.
- **Why we use it:** logs stored only on the server disappear with it. In CloudWatch, you can read them even when the server is gone.

## Tools that are not AWS services

- **Docker** packages the app with everything it needs, so it runs the same way on your laptop and on EC2.
- **Postgres** is the database. In this lab it runs on your server, so looking after it is your job.
- **Caddy** receives HTTPS requests, decrypts them and passes them to the app.
- **Let's Encrypt** is the certificate authority. It issues the certificate that Caddy uses.

## What this design does not solve

- The server is a **single point of failure**.
- To handle more visitors, you can only move to a bigger server.
- Backups, updates and database care are all manual.

## Check your understanding

1. Why does the security group have no rule for Postgres, even though the app uses it?
2. What is the difference between what Route 53 does and what Let's Encrypt does?
3. If you terminated this server and lost its volume, what would you need to rebuild the site?

**Next:** [Lab 2](../lab-2/README.md) removes the single point of failure.
