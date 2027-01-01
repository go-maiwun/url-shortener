# Lab 5: DynamoDB

![Architecture for lab 5](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h. The code is in [`terraform/lab-5`](../../terraform/README.md).

| Session | What you do | After it |
|---|---|---|
| **5a: One table** | Move the links to DynamoDB without losing any, then delete Postgres, the cache and the password | You know what you can leave out |
| **5b: Live with one table** | Ask a question that the table can't answer easily, try to steal the links from a server, and get a deleted link back | You know what one table costs you, and how to repair a mistake |

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The question from lab 4:** the app does one thing most of the time: it takes a code and finds its address. Is a relational database the right tool for that?

**The alternative:** replace Aurora and the cache with DynamoDB, which is built for exactly this kind of look-up. Everything in front of the servers stays the same.

## How a request travels

Steps 1 to 7 in the diagram are the same as in lab 4. Then:

8. The server reads from or writes to DynamoDB, through a gateway endpoint in the VPC.

## New services

### Amazon DynamoDB: the key-value database

- **What it is:** a database that stores items and finds them by key. There is no database server to choose, update or fail over.
- **Why we use it:** the short code is a perfect key. Look-ups stay fast whether the table holds a hundred links or a hundred million.
- **Remember:**
  - The **partition key** decides where each item is stored. Ours is `code`. Random codes spread the items evenly.
  - With **on-demand** billing, you pay for each read and write. An idle table costs only its storage.
  - Data is copied across three Availability Zones automatically. A normal read can miss a change made a moment ago, so the app checks once more with a **strongly consistent** read before it says a link does not exist.
  - You must know your questions in advance. "Find the link for this code" is easy. "Show the ten most popular links this month" would need extra design. In Postgres, it is one query.

![The app asks for one code. The key tells DynamoDB which part of the table holds it, so it looks in one place. A question without a key, such as the most popular links, must read every part.](one-key.png)

### VPC gateway endpoint: the private route

- **What it is:** an entry in your route table that sends DynamoDB traffic directly from your VPC to DynamoDB.
- **Why we use it:** DynamoDB is not inside your VPC. Without the endpoint, this traffic would go through the NAT Gateway, which charges for each gigabyte. The gateway endpoint is free.
- **Remember:** gateway endpoints exist only for DynamoDB and S3.

## How the links move

A snapshot of Postgres can't become a DynamoDB table, because the two store data in completely different ways. So a script reads every link and writes it to the table. It can run again, and then it adds only what is missing. **That is how the move loses no link,** unlike the one in lab 4c.

![Four steps. Build the table and copy. Switch the app, and the links made since the first copy are missing. Copy again, and no link is lost. Then remove Postgres, the cache and the password.](move-to-dynamodb.png)

## The question that has no key

"Which ten links are the most popular?" does not start with a code. So a script must read **every** link to answer it, and you pay for each one. There are three ways to live with that:

![Read everything, which is right once a month. Add a second index, which is right when you ask all day. Keep a ready list, which is right for a public page. Each has its own price.](three-ways.png)

In session 5b, you try the first one with `deploy/popular-links.py`, and see what it costs.

## Getting a deleted link back

**Point-in-time recovery** can go back to any second of the last 35 days. But it never changes your table. It always builds a **new** one, even for a small change. That took 6 minutes in our test, but AWS says that it can take 20 or more. You take out only the link that you need, and delete the copy.

![Choose the second just before the mistake. DynamoDB builds a new table. Copy the one link back. Delete the new table.](restore-one-link.png)

Compare this with lab 1, where a restored disk took away every link made since the snapshot.

## What disappeared, and why

| Removed | Why it is not needed |
|---|---|
| Aurora | DynamoDB stores the links |
| ElastiCache | DynamoDB is fast enough here without a cache. In our test, half of the visits took less than 12 ms. With Postgres and a cache, it was 10 ms |
| Secrets Manager | There is no database password. The servers use their IAM role |
| Private subnets for the database | DynamoDB runs outside your VPC |

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53, ACM | Your name and its certificate |
| CloudFront, WAF, S3 | Receive and filter visitors, and send the web page |
| Cognito | Sign-in |
| Elastic Load Balancing | Checks tokens and spreads requests |
| EC2 Auto Scaling | Keeps the servers running |
| VPC, NAT Gateway, Internet Gateway | Keep servers private, with a way out for ECR, Systems Manager and CloudWatch |
| IAM | Now also allows reading and writing this one table |
| ECR | Holds the same app image. Only a setting changed |
| Systems Manager, CloudWatch | Terminal access and logs |

## Every solution brings a new challenge

| You gained | It brought |
|---|---|
| No database server, no version and no failover | You can't look inside, and it exists only on AWS |
| Fast answers without a cache | Only for questions that start with the key |
| No password to store or change | The IAM policy is now the only lock, so every word in it counts |
| A bill that follows the visitors | An attacker who sends many requests also makes the bill grow |

## Which design is better?

| | Lab 4: Aurora and cache | Lab 5: DynamoDB |
|---|---|---|
| Finding a link by its code | Fast | Fast |
| New kinds of question later | Easy, with SQL | Needs planning |
| Cost with no visitors | Hourly charges continue | Close to nothing for the database |
| Parts to manage | Database, cache and password | One table |
| Moving to another provider | Postgres runs almost anywhere | DynamoDB exists only on AWS |

Neither is always right. Start from the questions your app needs to ask.

**What comes next:** the servers, the load balancer and the NAT Gateway still cost about $69 a month, with or without visitors. [Lab 6](../lab-6/README.md) asks whether you need them.

## Check your understanding

1. Why is `code` a good partition key? Would the creation date be a good one?
2. Your manager wants a weekly report of clicks by country. Which design would you choose, and why?
3. Lab 5 still pays for some things by the hour. Which ones?
