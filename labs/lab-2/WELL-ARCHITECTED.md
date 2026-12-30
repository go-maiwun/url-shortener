# Lab 2: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgement, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating | Lab 1 |
|---|---|---|
| Operational excellence | **Good** | Fair |
| Security | **Fair** | Fair |
| Reliability | **Good** | Weak |
| Performance efficiency | **Fair** | Weak |
| Cost optimization | **Fair** | Good |
| Sustainability | **Fair** | Fair |

## Why, and what to do next

### Operational excellence: Good

Failed servers are replaced automatically, and alarms email you about unhealthy servers, errors and the database. The whole design is code, so it can be reviewed, repeated and rebuilt. Changes go through a pull request that shows the plan first, and the app is tested before it is stored. A bad version can be rolled back with one line.

This rating is for the design **after lab 2h**. Built by hand, as in lab 2c, we would rate it **Fair**.

**Next step:** Require a second person to approve every change. Watch for changes made outside Terraform.

### Security: Fair

Much better: private subnets, a chain of security groups, and the password in Secrets Manager. The shared class key remains, and it can be read in the launch template.

**Next step:** Use individual sign-ins and add WAF (lab 4). Turn on image scanning in ECR.

### Reliability: Good

A server, or the database primary, can fail and the site recovers by itself. This rating needs the standby database. Without it, the database is a single point of failure, and we would rate this **Fair**. The single NAT Gateway is a weak point, and everything is in one Region.

**Next step:** Use one NAT Gateway per zone. Practise a database failover.

### Performance efficiency: Fair

You can add servers when traffic grows, but every request still reaches one database.

**Next step:** Add a cache for popular links (lab 3).

### Cost optimization: Fair

You pay about $109 a month for safety. That is reasonable for a business and too much for a hobby. Over half is networking, with or without visitors.

**Next step:** Lower the number of servers at quiet times. Add an S3 gateway endpoint.

### Sustainability: Fair

Two servers and a standby database run even when there is no traffic.

**Next step:** Match the number of servers to real demand with a scaling policy.

## The main trade-off

This design **buys reliability with money**. The bill is about eight times higher than in lab 1, and most visitors will never notice a difference, until the day something fails.

Performance improves only a little here. More servers help only when the servers are the bottleneck.

## Questions

1. Reliability rose from Weak to Good. Which single part contributed most?
2. Why is reliability not rated Strong?
3. A company has 50 visitors a day. Is this design well-architected **for them**?
