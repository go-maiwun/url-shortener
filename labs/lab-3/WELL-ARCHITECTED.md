# Lab 3: Well-Architected notes

The [AWS Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) looks at a design from six sides, called **pillars**. Here is how this lab's design rates if it had to run as a small public service, not only as a class exercise.

> These ratings are **our own judgment, for learning**. AWS does not give scores like these. See [how the ratings work](../WELL-ARCHITECTED.md).

## Ratings

| Pillar | Rating | Lab 2 |
|---|---|---|
| Operational excellence | **Good** | Good |
| Security | **Fair** | Fair |
| Reliability | **Good** | Good |
| Performance efficiency | **Good** | Fair |
| Cost optimization | **Fair** | Fair |
| Sustainability | **Fair** | Fair |

## Why, and what to do next

### Operational excellence: Good

The same as lab 2, with one more part to watch. You now have a useful number to track: the cache hit rate.

**Next step:** Create a dashboard with hit rate, database CPU and errors. There are already alarms for the cache's CPU and memory.

### Security: Fair

The cache has its own security group and encrypted connections. But it has no password of its own, and the gaps from lab 2 remain.

**Next step:** Require a sign-in for the cache. Add individual users and WAF (lab 4).

### Reliability: Good

If the cache fails, the app uses the database, so links still work. The database must be able to carry the full load when that happens. As in lab 2, this rating needs the standby database. Without it, we would rate this **Fair**.

**Next step:** Test it: remove the cache during a load test and see whether the database copes.

### Performance efficiency: Good

Popular links are answered from memory, and the database is free for other work. Distant visitors still wait for the trip to the Region.

**Next step:** Bring the edge closer to visitors with CloudFront (lab 4).

### Cost optimization: Fair

The cache costs about $9 a month and can delay buying a bigger database. With little traffic, it is money for nothing.

**Next step:** Keep it only if the measurements show that it helps.

### Sustainability: Fair

Less repeated work for the database, but one more machine that is always on.

**Next step:** Remove the cache if the hit rate is low.

## The main trade-off

A cache **trades freshness for less work**. If somebody corrects a link in the database, visitors get the old address until the entry expires. Our app has no editing on its web page, so this is rare, and a cache fits it unusually well.

It also adds one more part that can fail. The app handles that by going straight to the database.

## Questions

1. Performance improved, but cost did not. Is that a contradiction?
2. How would you prove that the cache deserves its place?
3. Which pillar would suffer if you relied on the cache so much that the database could not cope without it?
