# Lab 2: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** surviving a failed server raises the bill from about $13 to about $109 a month, and the biggest single item is the NAT Gateway, not a server.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| NAT Gateway | 1, plus its public address | $0.05 | $36.50 |
| RDS database | `db.t4g.micro`, Multi-AZ | $0.032 | $23.36 |
| EC2 servers | 2 × `t3.micro` | $0.0208 | $15.18 |
| Load balancer | 1 | $0.0225 | $16.43 |
| Load balancer addresses | 3 public addresses, one per zone | $0.015 | $10.95 |
| RDS storage | 20 GB, Multi-AZ | monthly charge | $4.60 |
| EBS disks | 2 × 8 GB | monthly charge | $1.28 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| Secrets Manager | 1 secret | monthly charge | $0.40 |
| **Total** | | **$0.1403** | **about $109** |

Leaving it on costs **about $109 a month**. Running it only for a 3-hour class costs **about $0.42** in hourly charges.

Terraform and its state bucket add almost nothing. GitHub Actions is free at this size: a private repository on a free plan includes 2,000 minutes a month, and one build of the lab takes about 15.

Each version of the app stays in ECR until you delete it. Ten versions cost only a few cents a month.

ECR storage ($0.10 per gigabyte a month) and logs add a few cents at this size. The ACM certificate is free.

Without the standby database, the total is **about $95 a month**, or about 13 cents an hour. You build the lab that way first, and add the standby last if your account allows it.

## Look at where the money goes

| Group | Per month | Share |
|---|---|---|
| Running the app (servers and disks) | $16.46 | 15% |
| Networking (load balancer, NAT Gateway, addresses) | $63.88 | 58% |
| Database | $27.96 | 26% |
| Other | $0.90 | 1% |

More than half the bill is **networking**. New engineers often compare only server prices and miss this.

## What you get for the money

- **Multi-AZ doubles the database price.** You pay for a standby that does no visible work until the day the primary fails.
- **Two servers instead of one** means a failure does not stop the site.
- **One NAT Gateway per zone** would add about $73.00 a month. We accept that risk in the lab.

## What grows with traffic

- NAT Gateway: $0.045 for each gigabyte that passes through it.
- Load balancer: $0.008 per capacity unit per hour. A quiet site uses almost none.
- Traffic between zones: $0.01 per gigabyte in each direction.
- Auto Scaling: each extra `t3.micro` is $0.0104 an hour, only while it runs.

## When you pause

**If you built it with Terraform, destroy it.** You can have it back in about 12 minutes, but your links are lost. If you built it by hand:

1. Set the Auto Scaling group to zero servers.
2. Delete the NAT Gateway **and release its Elastic IP**. An unused address is still charged.
3. Delete the load balancer.
4. Stop RDS. Its storage is still charged, and it **starts again by itself after seven days**. For longer breaks, take a snapshot and delete it.

## How to spend less

- Use a Single-AZ database for practice. This halves its price, but the database becomes a single point of failure.
- Add a free S3 gateway endpoint, so image downloads skip the NAT Gateway's per-gigabyte charge.

## Questions

1. Your manager asks you to cut this bill by a third without adding a single point of failure for visitors. What would you change?
2. Which items could you remove for a test copy of this system? Which must stay?
3. Is paying double for Multi-AZ worth it? What would you need to know about the business to answer?
