# Lab 4: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgment, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating | Lab 3 |
|---|---|---|
| Operational excellence | **Good** | Good |
| Security | **Good** | Fair |
| Reliability | **Good** | Good |
| Performance efficiency | **Strong** | Good |
| Cost optimization | **Weak** | Fair |
| Sustainability | **Fair** | Fair |

## Why, and what to do next

### Operational excellence: Good

Most parts are managed by AWS, so there is less to maintain. But there are many of them, and only the code makes a design like this possible to review and rebuild.

New alarms report visitors who get errors from CloudFront, many requests that WAF refuses, and an Aurora that can't grow any more.

**Next step:** Make a dashboard that shows a request at every stage: CloudFront, load balancer, app and database.

### Security: Good

Several layers of defense: WAF, a private load balancer, individual sign-ins and a private bucket. Any signed-in user can still see the statistics of any link.

**Next step:** Record who owns each link. Keep the logs from CloudFront, WAF and the load balancer.

### Reliability: Good

Aurora keeps data in three zones, and a reader can take over in less than a minute. You test this in lab 4c, because a failover that nobody tested is only a hope. CloudFront absorbs sudden traffic. The single NAT Gateway and single Region remain.

**Next step:** Use one NAT Gateway per zone. Decide how much downtime is acceptable before you pay for a second Region.

### Performance efficiency: Strong

Visitors connect to a location near them, page files come from there, and the cache answers most look-ups.

**Next step:** Measure from several countries, to confirm that it helps your real visitors.

### Cost optimization: Weak

About $175 a month with no visitors. Half of that is Aurora, which can't pause while the app stays connected. This is far more than a small URL shortener needs.

**Next step:** Match the design to the traffic: use RDS, or DynamoDB (lab 5), until Aurora is needed.

### Sustainability: Fair

CloudFront avoids sending the same files across the world. But many parts stay on, waiting for work.

**Next step:** Remove what the measurements show you don't use.

## The main trade-off

This is the best design for a **busy, worldwide** service, and a poor one for a small site. The same choices that make performance strong make cost weak at low traffic.

A design is not "better" because it has more services. It is better when it fits the need.

## Questions

1. Cost is rated Weak here. At what kind of traffic would you change it to Good?
2. Operational excellence did not improve, although AWS manages more. Why?
3. Remove two services from this design. Which pillars change?
