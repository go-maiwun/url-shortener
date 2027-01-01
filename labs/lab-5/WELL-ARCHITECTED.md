# Lab 5: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgment, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating | Lab 4 |
|---|---|---|
| Operational excellence | **Good** | Good |
| Security | **Good** | Good |
| Reliability | **Good** | Good |
| Performance efficiency | **Strong** | Strong |
| Cost optimization | **Good** | Weak |
| Sustainability | **Good** | Fair |

## Why, and what to do next

### Operational excellence: Good

The easiest database to run: no servers, versions or failovers. The rest is the same as lab 4, and there is less code to look after.

One alarm reports requests that the table refuses. There is no CPU or disk to watch.

**Next step:** Add an alarm for unusual activity, because every request costs money.

### Security: Good

No database password exists. IAM limits each server to three actions on one table. The sign-in gaps from lab 4 remain.

**Next step:** Limit the endpoint policy to this table. Turn on deletion protection.

### Reliability: Good

DynamoDB spreads data across three zones without any setup, and you can go back to any second of the last 35 days. The single NAT Gateway and single Region remain.

**Next step:** If you need a second Region, look at global tables.

### Performance efficiency: Strong

Look-ups by key stay fast at almost any size, without a cache, and CloudFront is still in front.

**Next step:** Watch for a single link that is popular enough to strain one part of the table.

### Cost optimization: Good

The database costs almost nothing when idle and grows with use. The servers, NAT Gateway and load balancer still cost about $69 a month with no visitors.

**Next step:** Replace the NAT Gateway if endpoints are cheaper for you, or remove the servers, as in lab 6.

### Sustainability: Good

The database uses resources only when there is work to do. The servers are the only large part still always on.

**Next step:** Scale the servers to match demand, or remove them, as in lab 6.

## The main trade-off

This design gives up **flexible questions** for **simplicity and low idle cost**. Finding a link by its code is ideal. A new report that nobody planned for may need a redesign, or a second system.

The framework has no pillar for flexibility. Ratings help you think, but they do not make the decision for you.

## Questions

1. Labs 4 and 5 score the same for reliability, for different reasons. Explain both.
2. Which of the designs so far would you choose for a new company with little money and big plans?
3. Write your own ratings for the labs so far, then compare them with a classmate's. Where do you differ most?
