# Lab 5: DynamoDB

![Architecture for lab 5](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h. The folder `terraform/lab-5` and the step-by-step guide are not ready yet. Read this page now to understand the design.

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

### VPC gateway endpoint: the private route

- **What it is:** an entry in your route table that sends DynamoDB traffic directly from your VPC to DynamoDB.
- **Why we use it:** DynamoDB is not inside your VPC. Without the endpoint, this traffic would go through the NAT Gateway, which charges for each gigabyte. The gateway endpoint is free.
- **Remember:** gateway endpoints exist only for DynamoDB and S3.

## What disappeared, and why

| Removed | Why it is not needed |
|---|---|
| Aurora | DynamoDB stores the links |
| ElastiCache | DynamoDB is fast enough here without a cache |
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

## Which design is better?

| | Lab 4: Aurora and cache | Lab 5: DynamoDB |
|---|---|---|
| Finding a link by its code | Fast | Fast |
| New kinds of question later | Easy, with SQL | Needs planning |
| Cost with no visitors | Hourly charges continue | Close to nothing for the database |
| Parts to manage | Database, cache and password | One table |
| Moving to another provider | Postgres runs almost anywhere | DynamoDB exists only on AWS |

Neither is always right. Start from the questions your app needs to ask.

## Check your understanding

1. Why is `code` a good partition key? Would the creation date be a good one?
2. Your manager wants a weekly report of clicks by country. Which design would you choose, and why?
3. Lab 5 still pays for some things by the hour. Which ones?
