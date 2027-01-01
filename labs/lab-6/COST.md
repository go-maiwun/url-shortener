# Lab 6: Cost notes

> List prices for `us-east-1`, checked in December 2026. A month is 730 hours. See the [price list](../PRICES.md) for sources and assumptions.

**In one sentence:** with no visitors, the whole design costs about $8 a month, and almost all of that is WAF.

## The monthly bill if you leave it running

| Item | What | Per hour | Per month |
|---|---|---|---|
| WAF | 1 protected resource | $0.01 | $7.30 |
| Route 53 zone | 1 | monthly charge | $0.50 |
| Lambda, API Gateway, DynamoDB | No visitors | $0 | $0 |
| **Total** | | **$0.01** | **about $8** |

Running it only for a 3-hour class costs **about 3 cents**, plus the visits.

While the app moves in lab 6a, the servers still run, and it is about 10 cents an hour.

## What disappeared since lab 5

| Removed | Saved per month |
|---|---|
| NAT Gateway and its address | $36.50 |
| Load balancer | $16.43 |
| 2 servers and their disks | $16.46 |
| **Total** | **$69.39** |

## What grows with traffic

For **one million opened links**, before any free tier:

| Item | How we count | Cost |
|---|---|---|
| API Gateway | $1.00 per million requests | $1.00 |
| DynamoDB | One read and one write for each visit | about $0.69 |
| WAF | $0.60 per million requests | $0.60 |
| Lambda, time | 512 MB for about 12 thousandths of a second each, as in our test | about $0.10 |
| Lambda, requests | $0.20 per million | $0.20 |
| **Total** | | **about $2.59** |

Lambda's free tier covers the first million requests and 400,000 GB-seconds **every month**, so a small site pays nothing for Lambda.

## When are servers cheaper?

Lab 5 pays the DynamoDB and WAF parts too. So the extra price of lab 6 is API Gateway and Lambda: about $1.30 for each million visits. It saves $69.39 a month.

$69.39 ÷ $1.30 is about **53 million visits a month**, or 20 every second, day and night. Below that, lab 6 is cheaper. Above it, lab 5 is, as long as its two servers can do the work.

![One quiet day: servers cost money all day, and Lambda only when somebody visits.](pay-for-work.png)

## Surprises

- **A cold start is on the bill too.** In our test, a normal visit was billed as about 12 ms, and a cold one as 1,500 to 2,300 ms.
- **Every refused visit that reaches API Gateway costs money too.** WAF stops a flood before that, but only on the way through CloudFront. See [Security](SECURITY.md).
- **More memory costs more for each second, but the app may need fewer of them.** Measure both before you choose. In our test, 1769 MB instead of 512 made a cold start only a little faster (1.3 seconds, not 1.5 to 2.2), and normal visits no faster at all (35 ms, not 36). Each cold start cost two to three times as much.
- **Logs.** Lambda writes a few lines for every request. The first 5 GB a month are free, and then each GB costs $0.50.

## Questions

1. Your site has 100 visitors a day. What does lab 6 cost a month? And lab 1?
2. A news site mentions your link, and five million people open it in one day. Work out the cost for labs 5 and 6. Which one would still answer?
3. WAF is now 90% of the bill for a quiet site. Would you remove it?
