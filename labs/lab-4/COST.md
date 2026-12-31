# Lab 4: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** this is the most expensive design at about $175 a month, and half of that is Aurora waiting for work.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| Aurora | Writer and reader, 0.5 ACU each (the minimum while in use) | $0.12 | $87.60 |
| NAT Gateway | 1, plus its public address | $0.05 | $36.50 |
| EC2 servers | 2 × `t3.micro` | $0.0208 | $15.18 |
| Load balancer | 1 | $0.0225 | $16.43 |
| ElastiCache | 1 × `cache.t4g.micro`, Valkey | $0.0128 | $9.34 |
| WAF | 1 protected resource | $0.01 | $7.30 |
| EBS disks | 2 × 8 GB | monthly charge | $1.28 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| Secrets Manager | 1 secret | monthly charge | $0.40 |
| Aurora storage | 1 GB | monthly charge | $0.10 |
| **Total** | | **$0.2361** | **about $175** |

**Lab 4a and 4b cost less,** because Aurora comes last. With RDS and no standby in its place, the total is about $101 a month, or **about 14 cents an hour**. While the links move in lab 4c, both databases run, and it is about 26 cents.

Leaving all of it on costs **about $175 a month**. Running it only for a 3-hour class costs **about $0.71** in hourly charges.

**These cost nothing at our size:**

| Service | Free allowance each month |
|---|---|
| CloudFront | 1 TB of data and 10 million requests |
| Cognito | 10,000 active users (Lite and Essentials plans) |
| S3 | No permanent free allowance, but a few small files cost less than a cent |

The load balancer is private now, so its three public addresses from lab 2 are gone. That saves $10.95 a month.

## The Aurora surprise

Aurora serverless charges per **ACU** (Aurora capacity unit), at $0.12 an hour. If you set the minimum to 0, it can pause and stop charging for capacity.

But it pauses only when **nobody is connected**. Our app keeps connections open so that requests are fast. So Aurora **never pauses while the app servers run**, and it charges for at least 0.5 ACU on the writer and 0.5 on the reader.

You can see it in CloudWatch: the metric `ServerlessDatabaseCapacity` of `shortener-aurora` never goes below 0.5.

"Serverless" does not always mean "free when idle". Check what keeps it awake.

## What grows with traffic

| For each extra million short links opened | Cost |
|---|---|
| WAF | $0.60 |
| CloudFront requests, after the first 10 million | about $1.00 |
| Aurora | More ACUs, plus $0.20 per million storage requests. The cache removes most reads |

## WAF pricing is changing

From 1 February 2027, WAF charges $0.01 an hour for each protected resource, and rules are free. That is the price used here. Until then, accounts on the older pricing pay $5 a month for each web ACL and $1 for each rule. We have one and four, so $9 a month, or about 1 cent an hour. That is almost the same. **Always check the date on a price.**

## When you pause

The simplest way is to destroy the lab with **Terraform run**, as in lab 2h. Your links are lost. To keep some parts instead:

1. Set the Auto Scaling group to zero. If Aurora's minimum is 0, it pauses after its idle time.
2. Delete the NAT Gateway and release its address. Delete the load balancer and the cache.
3. Remove WAF from CloudFront. You can keep CloudFront, S3 and Cognito: they cost almost nothing when idle.

## Things that stay behind

`terraform destroy` does not delete the snapshot `shortener-move`, because you made it by hand. A snapshot costs only cents a month, but it holds a copy of every link. Delete it when you no longer need it.

## Questions

1. New AWS customers get $100 in credits at sign-up. How many days would this design last on that?
2. For our traffic, would you choose Aurora or RDS? What would have to change for your answer to change?
3. Which parts of this design cost nothing with no visitors? Which cost the same with none or a thousand?
