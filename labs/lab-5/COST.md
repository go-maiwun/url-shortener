# Lab 5: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** the database bill drops to almost nothing, so the whole design costs about $77 a month, less than half of lab 4.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| NAT Gateway | 1, plus its public address | $0.05 | $36.50 |
| EC2 servers | 2 × `t3.micro` | $0.0208 | $15.18 |
| Load balancer | 1 | $0.0225 | $16.43 |
| WAF | 1 protected resource | $0.01 | $7.30 |
| EBS disks | 2 × 8 GB | monthly charge | $1.28 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| **Total** | | **$0.1033** | **about $77** |

Leaving it on costs **about $77 a month**. Running it only for a 3-hour class costs **about $0.31** in hourly charges.

DynamoDB does not appear in the table because an idle table costs almost nothing. The first 25 GB of storage is free, which is enough for tens of millions of links. Keeping backups for every second of the last 35 days costs $0.20 per GB a month, so less than a cent for us. Restoring a table costs $0.15 per GB, once.

While the links move in lab 5a, Postgres and the cache still run, and it is about 14 cents an hour.

## What disappeared since lab 4

| Removed | Saved per month |
|---|---|
| Aurora and its storage | $87.70 |
| ElastiCache | $9.34 |
| Secrets Manager | $0.40 |
| **Total** | **$97.44** |

## What grows with traffic

DynamoDB on-demand charges for each request:

| Action | Price per million | Notes |
|---|---|---|
| Opening a link | about $0.06 | A normal read of a small item uses half a read unit |
| Creating a link | $0.63 | One write unit |
| Saving clicks | up to $0.63 | Clicks are batched, so a popular link needs far fewer writes |

So a million opened links cost **between $0.06 and $0.69** in DynamoDB. For most small systems, this is far below the price of a database that is always on.

**It can also go the other way.** With steady, heavy traffic, paying per request can cost more than a fixed server. DynamoDB's provisioned mode is cheaper for steady traffic.

**And one question can read everything.** A list of the most popular links reads the whole table. With 10 million links, one such list costs between 1 and 2 cents. On a screen that asks again every minute, that is about $600 a month.

## What is left

The servers, NAT Gateway and load balancer now make up almost the whole bill, and they charge with or without visitors. Moving the app to Lambda would remove most of that too. That is a different design, and a good topic to explore after this course.

## When you pause

The simplest way is to destroy the lab with **Terraform run**, as in lab 2h. Your links are lost. To keep some parts instead:

Set the Auto Scaling group to zero, delete the NAT Gateway (and release its address) and the load balancer, and remove WAF. You can keep the table, the gateway endpoint, CloudFront, S3 and Cognito.

## Questions

1. An attacker sends 100 million requests for random codes. The app reads twice before it says "not found". What would that cost in DynamoDB, and which service should stop it earlier?
2. Compare labs 4 and 5 with no visitors, then with 100 million visits a month. Does the cheaper one change?
3. The NAT Gateway is now the largest item. What is it still used for, and what could replace it?
