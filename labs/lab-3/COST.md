# Lab 3: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** the cache adds about $9.34 a month and can save you from buying a bigger database.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| NAT Gateway | 1, plus its public address | $0.05 | $36.50 |
| RDS database | `db.t4g.micro`, Multi-AZ | $0.032 | $23.36 |
| EC2 servers | 2 × `t3.micro` | $0.0208 | $15.18 |
| Load balancer | 1 | $0.0225 | $16.43 |
| Load balancer addresses | 3 public addresses, one per zone | $0.015 | $10.95 |
| ElastiCache | 1 × `cache.t4g.micro`, Valkey | $0.0128 | $9.34 |
| RDS storage | 20 GB, Multi-AZ | monthly charge | $4.60 |
| EBS disks | 2 × 8 GB | monthly charge | $1.28 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| Secrets Manager | 1 secret | monthly charge | $0.40 |
| **Total** | | **$0.1531** | **about $119** |

Leaving it on costs **about $119 a month**. Running it only for a 3-hour class costs **about $0.46** in hourly charges.

The table includes the standby database. In the Terraform folder it is off at first, so you pay about **14 cents an hour**.

## Is the cache worth it?

Compare two ways to handle more traffic:

| Option | Extra per month |
|---|---|
| Add one `cache.t4g.micro` | $9.34 |
| Double the database to `db.t4g.small`, Multi-AZ | $23.36 |

The cache is cheaper, and it helps more when a few links get most of the visits. It helps much less when every request is for a different link.

**At low traffic, the cache saves nothing.** It is a cost with no benefit until the database is busy. Measure first, then add it.

## What grows with traffic

The cache has a fixed price per hour, however many requests it answers. That is a good match for a popular link: a million more visits cost nothing extra here, until the node is too small.

## Choices that change the price

- **Engine:** Valkey is 20% cheaper than Redis OSS for the same node. The app works with both.
- **A second node** in another zone doubles the price and survives a zone failure. Our app can run without the cache, so one node is a reasonable choice.
- **Serverless** caches charge for data stored and work done, with a minimum of about $6 a month for Valkey.

## When you pause

Destroy the lab with **Terraform run**, as in lab 2h. You **can't stop** a cache node, only delete it. Deleting the cache loses nothing, because it fills again from the database. Deleting the database loses your links.

## Questions

1. At what point would you add the cache? Which CloudWatch measurement would tell you?
2. Your load test shows a hit rate of 20%. Would you keep paying for the cache?
3. Why is it safe to delete the cache when you pause, but not the database?
