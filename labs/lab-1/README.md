# Lab 1: One server

![Architecture for lab 1](architecture.png)

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The goal:** put a working app on the internet in the simplest way that is still safe, then **look after it**: watch it, back it up, and get it back after a mistake.

One EC2 server runs everything: the app, its database, and the program that provides HTTPS. This is cheap and easy to understand. It also means that if the server stops, everything stops.

The lab has four sessions. In **1a** you build the server. In **1b** you run it. In **1c** you bake an image, so you can replace it. In **1d** you lose the whole Region, and recover in another one.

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
- **Remember:** a volume lives in one Availability Zone. By default, the server's main volume is deleted when you **terminate** the server.

### Amazon Machine Image (AMI): the template

- **What it is:** a template for starting servers. It holds a snapshot of a disk with everything already installed.
- **Why we use it:** a new server is ready sooner, because it doesn't download and build everything again.
- **Remember:** an AMI does not include the instance type, security group or IAM role. You still choose those at launch.

### EBS snapshots and Data Lifecycle Manager: the backups

- **What they are:** a **snapshot** is a copy of a whole disk at one moment. **Data Lifecycle Manager** takes snapshots on a schedule and deletes the old ones.
- **Why we use them:** they are the only copy of your links outside the server's disk. A schedule remembers when people forget.
- **Remember:** a snapshot stays when the server is terminated. After the first one, each snapshot stores only what has changed.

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

### Amazon CloudWatch: logs, metrics and alarms

- **What it is:** AWS's service for watching your systems.
- **Why we use it:** it tells you about problems before your users do, and it keeps the evidence even when the server is gone.
- **Remember:** EC2 reports CPU and health by itself. Memory and disk space need the **CloudWatch agent**, a small program on the server.

### Amazon SNS: the messenger

- **What it is:** a service that sends messages to people or programs that have subscribed to a **topic**.
- **Why we use it:** an alarm can't send email by itself. It tells a topic, and the topic emails everyone subscribed.
- **Remember:** nobody receives anything until they confirm the subscription in their email.

## Backups: the options, and when to use each

| Option | What it copies | Use it when | Watch out for |
|---|---|---|---|
| **Snapshot by hand** | The whole disk, at one moment | You are about to do something risky, such as an update | It only happens if you remember |
| **Data Lifecycle Manager** | The whole disk, on a schedule | You want routine backups of EC2 servers or disks. **We use this** | It covers EC2 disks and images, not other services |
| **AWS Backup** | Many services: EBS, RDS, DynamoDB, S3 and more | A company needs one set of rules and reports for everything | More to set up than one server needs |
| **`pg_dump`** | Only the database, as a file | You want to move the data, restore one table, or change Postgres version | The file starts on the same disk, so copy it somewhere else |
| **AMI** | The disk, as a template for new servers | You want to launch more servers just like this one | Goes out of date as soon as the server changes |

To make a `pg_dump` file on the server:

```bash
sudo docker exec postgres pg_dump -U shortener shortener > ~/links.sql
```

### Two ways to restore a snapshot

| Way | Use it when |
|---|---|
| **Replace the root volume** | The server still exists. It keeps its ID, address and alarms. **We use this** |
| **Create a new volume or server from the snapshot** | The server is gone, you need another Availability Zone, or you want to look inside a backup without touching the live server |

### Three questions to ask about any backup

1. **How much can we lose?** With daily snapshots, up to a day of links. This is the **recovery point objective (RPO)**.
2. **How long can we be down?** Here, as long as it takes to notice, decide and restore. This is the **recovery time objective (RTO)**.
3. **Have we ever restored it?** Until you have, you don't know that it works.

A snapshot of a running server looks like the disk after a sudden power cut. Postgres is built to recover from that, so it works well here. Other programs may need to be stopped first.

## Images: baking an AMI

You have already used an AMI. Amazon Linux 2023 is one that AWS made. **Baking** means making your own.

| | Snapshot | AMI |
|---|---|---|
| **What it's for** | Getting **data** back | Starting new **servers** |
| **Contains** | One disk | A snapshot of the disk, plus the details needed to start from it |
| **Should hold your links?** | Yes, that is the point | No. A good image has no data and no secrets |

### Bake a clean server, not the running one

It is tempting to make an image of the server that already works. Every server started from it would then have the same links, database password, class key and certificate.

Instead, start a **temporary** server, install only the software, make the image, and terminate the server. `deploy/bake.sh` does the installing. It stops if it finds secrets or data.

### Bake it, or install it at startup?

| Way | Good | Bad |
|---|---|---|
| **Install at startup** (user data, session 1a) | Always gets current software. Nothing to store | Slow to start, and fails if a download fails |
| **Bake an AMI** (session 1c) | Starts sooner, and every server is the same | Goes out of date. Every change needs a new image |
| **A mix** (lab 2) | A standard AMI runs a container image from ECR. A new app version needs no new AMI | One more service to run |

Companies rebuild their images on a schedule, with tools such as **EC2 Image Builder** or **Packer**. New servers then start with current security updates.

### What an image can't do

In session 1c you replace the server with one made from your image. The site comes back, but the links do not. **An image brings back the server. Only a backup brings back the data.**

## Disaster recovery: losing everything in one place

Backups in the same Region don't help if the whole Region has a problem. Disaster recovery is the plan for that day.

### Two ideas that are often confused

| | High availability | Disaster recovery |
|---|---|---|
| **The question** | Can we keep running when one part fails? | Can we get back after losing everything in one place? |
| **Protects against** | A failed server or zone | A lost Region, a deleted system, an attack |
| **Where** | Lab 2 | Session 1d |

Lab 2 is highly available, but it still lives in one Region. **You can have one without the other.**

### What the session does

![Recovering lab 1 in another Region](dr-recovery.png)

You copy an image of the whole server to `us-west-2` **before** the disaster. Then you pretend that `us-east-1` is gone, rebuild from the copy, and measure how long it takes.

This image **does** hold data and secrets, unlike the clean one in session 1c. It is a private backup for getting *this* server back, not a template. Never share it.

### What survives, and what does not

| Belongs to one Region | Global |
|---|---|
| Servers, disks, snapshots, AMIs | Route 53 zones and records |
| Security groups, Elastic IPs, VPCs | IAM users and roles |
| Alarms, dashboards, logs, backup policies, SNS topics | |

"Global" has a catch. Route 53 and IAM keep **answering** during a problem in `us-east-1`, but the systems that let you **change** them run there. In a real failure of that Region, step 5 might not work. Companies prepare for this by creating both records in advance, with a health check that switches between them.

### Four ways to prepare

![Four disaster recovery strategies compared](dr-strategies.png)

The right one depends on two numbers: how much data you can afford to lose (**RPO**), and how long you can be down (**RTO**). Lab 1 uses the first.

### Every solution here brings a new challenge

| Solution | What it solves | The new challenge |
|---|---|---|
| Snapshots | Deleted data, a lost disk | You lose everything since the last one |
| An AMI | Replacing a server quickly | It goes out of date, and it has no data |
| A copy in another Region | Losing the whole Region | You pay for two copies, and must keep the second one fresh |
| Moving to the other Region | The site is back | Both sides now hold links that the other doesn't. Going back is hard |

## Monitoring: what each part tells you

| | What it is | The question it answers |
|---|---|---|
| **Metric** | A number, measured again and again | How much memory is in use? |
| **Log** | A line of text about one event | What did this visitor ask for? |
| **Alarm** | A rule about a metric | Should somebody, or something, act now? |

A **dashboard** shows metrics side by side, so you can see what happened at the same time.

### The alarms in this lab

| Alarm | Watches | What it catches | What it does |
|---|---|---|---|
| `shortener-down` | `StatusCheckFailed` | The server is broken or stopped | Emails you |
| `shortener-cpu` | `CPUUtilization` above 80% for 10 minutes | Too much work, or a stuck program | Emails you |
| `shortener-memory` | `mem_used_percent` above 85% for 10 minutes | Linux may soon start closing programs | Emails you |
| `shortener-disk` | `disk_used_percent` above 80% for 10 minutes | Postgres stops working when the disk is full | Emails you |
| `shortener-reboot` | `StatusCheckFailed_Instance` for 3 minutes | The operating system is stuck | **Reboots** the server and emails you |
| `shortener-idle` | `CPUUtilization` below 10% for an hour | A server that nobody is using | **Stops** the server. For practice only: delete it afterwards |

### What an alarm can do to a server

| Action | Use it when |
|---|---|
| **Reboot** | The operating system is stuck, but AWS's hardware is fine |
| **Recover** | AWS's hardware has failed. The server moves to other hardware with the same ID, address and disk. AWS already does this by default for many server types, including ours |
| **Stop** | A server is idle and costing money |
| **Terminate** | The server is temporary and holds nothing you need |

There is no **start** action. Starting a server needs something else, such as a schedule or an Auto Scaling group.

### No data can mean two things

A stopped server sends no measurements, so you must tell each alarm what silence means:

- **An alarm that tells you** the server is down should treat missing data as **bad**.
- **An alarm that acts** on the server should treat missing data as **missing**. Otherwise it could act on a server that you stopped on purpose.

### What these alarms can't see

If only the app's container stops, the server is still healthy, so every alarm stays green while visitors see an error. Lab 2 fixes this with a load balancer that checks the app itself.

## Tools that are not AWS services

- **Docker** packages the app with everything it needs, so it runs the same way on your laptop and on EC2.
- **Postgres** is the database. In this lab it runs on your server, so looking after it is your job.
- **Caddy** receives HTTPS requests, decrypts them and passes them to the app.
- **Let's Encrypt** is the certificate authority. It issues the certificate that Caddy uses.

## What this design does not solve

- The server is a **single point of failure**.
- To handle more visitors, you can only move to a bigger server.
- Losing the whole Region means rebuilding by hand in another one.
- A restore is done by hand, and links created since the last snapshot are lost.
- Software updates and database care are still your job.
- Nothing checks the app itself, only the server under it.

## Check your understanding

1. Why does the security group have no rule for Postgres, even though the app uses it?
2. What is the difference between what Route 53 does and what Let's Encrypt does?
3. If you terminated this server and lost its volume, what would you need to rebuild the site?
4. You take a snapshot every night at 2:00. At 1:00 the next night, someone deletes all the links by mistake. What can you get back?
5. Memory use grows a little every day. Which is more useful, a metric or a log, and why?
6. **Repair or replace?** Our alarms try to repair a sick server. When would it be better to throw it away and start a new one?
7. A serious bug is fixed in Postgres. What must happen to your image, and to the servers already started from it?
8. You copy your recovery image to another Region once a week. What is the most data you can lose?
9. After a disaster, you run in `us-west-2` for two days. What must you do before you go back to `us-east-1`?

**Next:** [Lab 2](../lab-2/README.md) removes the single point of failure.
