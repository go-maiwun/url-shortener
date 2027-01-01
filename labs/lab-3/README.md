# Lab 3: Adding a cache

![Architecture for lab 3](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h. The code is in [`terraform/lab-3`](../../terraform/README.md).

| Session | What you do | After it |
|---|---|---|
| **3a: Add a cache** | Measure the database, add the cache, and measure again | You know what the cache is worth |
| **3b: Live with a cache** | Repair a wrong answer, shorten the cache's memory, and lose the cache | You know what it costs you |

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The problem from lab 2:** a URL shortener reads far more than it writes, and a few links get most of the visits. The database answers the same question again and again.

**The fix:** keep the answers to recent questions in memory, in front of the database.

## How a request travels

Steps 1 to 5 are the same as in lab 2. Then:

6. The server asks the cache for the link.
   - **Hit:** the cache has it. The database is not used at all.
   - **Miss:** the cache does not have it, so the server continues to step 7.
7. The server reads the link from RDS, then saves it in the cache for next time.

This pattern is called **cache-aside**. New links and click counts always go to the database, which remains the source of truth.

![Who answers, in four cases: a hit is answered by the cache, a miss by the database once, and with no cache or an unknown code the database is asked every time.](who-answers.png)

## New service

### Amazon ElastiCache: the cache

- **What it is:** a managed in-memory data store. The app talks to it using the Redis protocol, which ElastiCache's Valkey and Redis OSS engines both support.
- **Why we use it:** reading from memory is quick, and each hit is one query the database does not have to answer. The database can then serve more users without a bigger, more expensive server.
- **Remember:**
  - Links stay in the cache for one hour. This is the **time to live (TTL)**. A longer TTL means more hits, but changes take longer to appear.
  - Treat a cache as temporary. If it fails, the app reads from the database, so links still work.
  - It sits in a private subnet. Only the app servers can reach it.

## What to expect in the load test

Watch the **database's CPU**, not only the response time. Finding one link in Postgres is already fast, so the time per request may improve only a little. The big change is how much work the database no longer does.

We sent 1,000 visits a second to one short link, for three minutes:

![Before and after: the database CPU went from 25% to 5%, which is what it uses with no visitors. Half of the visits took under 3 ms before and under 2 ms after.](results.png)

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53 and ACM | Your name and its certificate |
| Elastic Load Balancing | Handles HTTPS and spreads requests across servers |
| EC2 Auto Scaling | Keeps the servers running. The launch template now includes the cache address |
| RDS | Stores every link. Now it is asked only on a cache miss, and for every write. The standby from lab 2c is optional, and off at first |
| VPC, subnets, NAT Gateway | Keep servers, cache and database private, with a way out |
| Security groups | A new one lets only the app servers reach the cache |
| ECR | Holds the app image. You keep the version from lab 2h |
| Secrets Manager | Holds the database password |
| IAM | Gives servers permission to use other AWS services |
| Systems Manager | Terminal access |
| CloudWatch | Logs, plus the database and cache measurements you compare in this lab |

## Every solution brings a new challenge

The cache is a second copy of your data. If a link is corrected in the database, visitors can still get the old address until the cache forgets it:

![Two copies of one link. After a correction in the database, the cache still sends visitors to the old address for up to one hour.](two-copies.png)

| You gained | It brought |
|---|---|
| Less work for the database | Two copies, which can disagree. No alarm sees it |
| Room for more visitors | The database must still cope if the cache stops |
| A price that does not grow with traffic | A cost with no benefit while the site is quiet |

## What this design does not solve

- Users far from the Region still wait for every request to cross the world.
- The app servers still send the web page's files, which never change.
- One shared class key protects link creation. You can't tell who created what, or remove one person's access.

## Check your understanding

1. Why does the app save a link in the cache only after reading it from the database?
2. What happens to a visitor if the cache fails? What happens to the database?
3. For which kind of app would a cache like this help very little?

**Next:** [Lab 4](../lab-4/README.md) brings the app closer to its users and adds real sign-in.
