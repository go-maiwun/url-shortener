# Lab 1: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** one small server costs about $13 a month, and almost all of that is there whether or not anyone visits.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| EC2 server | 1 × `t3.micro` | $0.0104 | $7.59 |
| Elastic IP | 1 | $0.005 | $3.65 |
| EBS disk | 16 GB | monthly charge | $1.28 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| **Total** | | **$0.0154** | **about $13** |

**Snapshots** add a little: $0.05 per gigabyte a month for the data they store. The first one holds everything on the disk, a few gigabytes. Each later one adds only what changed, so seven daily snapshots cost far less than seven full copies.

Leaving it on costs **about $13 a month**. Running it only for a 3-hour class costs **about $0.05** in hourly charges.

**These are free:** the VPC, Internet Gateway, security group, IAM role, Session Manager and Let's Encrypt certificate. Data Lifecycle Manager is free too.

**These are free at this size:** CloudWatch gives every account 10 custom metrics, 10 alarms and 3 dashboards a month. We use 2, 6 and 1. SNS includes 1,000 emails a month. CloudWatch Logs has a free allowance of 5 GB a month, which this lab won't reach.

## What you still pay for when the server is stopped

| Item | Still charged? | Per month |
|---|---|---|
| Server | No | $0.00 |
| Elastic IP | **Yes** | $3.65 |
| Disk | **Yes** | $1.28 |
| Hosted zone | **Yes** | $0.50 |
| Snapshots | **Yes** | $0.05 per GB |
| **Total** | | **$5.43**, plus snapshots |

"Stopped" does not mean "free". This surprises many people.

## What grows with traffic

Very little. Data sent to the internet is free for the first 100 GB a month, and a redirect is less than 1 KB. You pay for the server's **time**, not its visitors. The limit is what one small server can handle.

## Logs cost money too

CloudWatch Logs charges twice: once to **collect** a line, and again to **store** it.

| Charge | Price |
|---|---|
| Collecting | $0.50 per GB, after the first 5 GB each month |
| Storing | $0.03 per GB a month |

On our test server, a log line used just under 1 KB, so the free 5 GB covers more than five million lines a month. This lab uses far less than that.

By default, CloudWatch keeps logs **forever**, so the storage charge only ever grows. Set a retention period when you create a log group. We use 7 days.

Bots add to your logs too. On a busy site, you pay to record people who were never your visitors.

## Monitoring can cost money or save it

- **It costs** when you measure a lot. Past the free allowance, each custom metric is $0.30 a month and each alarm $0.10. Two metrics on 1,000 servers would be about $600 a month.
- **It saves** when an alarm acts. An alarm that stops an idle server can save more than it will ever cost.

## Disaster recovery costs money every month

A copy in another Region is charged like any snapshot, $0.05 per gigabyte a month, plus a cent or two per gigabyte to move it there. For lab 1 that is cents. For a company with terabytes, it is a real decision, and it buys something that you hope never to use.

## Things people forget to delete

- **Anything in another Region.** The console shows one Region at a time, so forgotten items in `us-west-2` are easy to miss. Check your bill **by Region**.

- **Old volumes.** After a restore, the old disk stays in your account and is still charged, $1.28 a month here.
- **AMIs.** An AMI has no price of its own, but you pay for its snapshot, at $0.05 per gigabyte a month. When you deregister the AMI, choose to delete its snapshot too.
- **Snapshots.** Deleting a server or a snapshot policy does not delete the snapshots already taken.

## How to spend less

- Stop the server when you are not using it.
- Release the Elastic IP when you no longer need this server.
- Delete snapshots you no longer need.
- For a server that runs all year, a Savings Plan or Reserved Instance lowers the hourly price in return for a commitment.

## Questions

1. Which costs more over a month: the server's disk or its address?
2. The site has no visitors for a week. How much does the bill fall? What does that tell you about this kind of pricing?
3. What would an hour of downtime cost a business? Compare that with the extra price of lab 2.
