# Lab reading

Read the page for each lab before you build it. Each one explains every service in the diagram and why it is there.

The app stays almost the same from the first lab to the last. Each lab changes what runs **around** it, to fix a problem you saw in an earlier design.

**How you build also changes.** Lab 1 and the first half of lab 2 are by hand. Then you build lab 2 again with [Terraform](../terraform/README.md), and a [pipeline](../terraform/pipeline/README.md) runs it from there on.

![The course at a glance: labs 1 and 2a to 2c by hand, 2d to 2f with Terraform, 2g and 2h with pipelines, then labs 3 to 6 through GitHub only. Below it: what you keep between classes.](course-map.png)

Your instructor gives you a step-by-step guide for each lab. The pages here explain **why**. The guides tell you **how**. If you are not in a class, see [Use this repository without the course](ON-YOUR-OWN.md).

| Lab | Problem it solves | New services |
|---|---|---|
| [1. One server](lab-1/README.md) | Get a working site online, look after it, and recover it | EC2, EBS, VPC, Route 53, IAM, Systems Manager, CloudWatch, SNS, Data Lifecycle Manager |
| [2. Load balancer and RDS](lab-2/README.md) | One failed server takes everything down | Elastic Load Balancing, Auto Scaling, RDS, NAT Gateway, ACM, Secrets Manager, ECR. New tools: Terraform, GitHub Actions |
| [3. Cache](lab-3/README.md) | Popular links overload the database | ElastiCache |
| [4. CloudFront and Aurora](lab-4/README.md) | Distant users are slow, and there is no real sign-in | CloudFront, WAF, S3, Cognito, Aurora |
| [5. DynamoDB](lab-5/README.md) | Do we need a relational database at all? | DynamoDB, VPC gateway endpoint |
| [6. Serverless](lab-6/README.md) | The servers and the network cost the same, even when nobody visits | Lambda, API Gateway |

## The sessions

Each session ends at a safe place to stop.

| Session | What you do | How |
|---|---|---|
| 1a: Build it | One server, with your own address and HTTPS | By hand |
| 1b: Run it | Logs, alarms and backups, and then you break it | By hand |
| 1c: Bake it | Make a server image, and replace the server | By hand |
| 1d: Recover it | Lose a whole Region, and come back in another one | By hand |
| 2a: Network | VPC, subnets, routes and security groups | By hand |
| 2b: Data and image | Database, app image and roles | By hand |
| 2c: App | Load balancer, servers and alarms. Then **delete all of lab 2** | By hand |
| 2d: First steps | The network again | Terraform |
| 2e: The whole system | Everything else | Terraform |
| 2f: Living with it | Unwanted changes, a leaked key, and a full rebuild | Terraform |
| 2g: Infrastructure pipeline | GitHub runs Terraform, after a review | Pull requests |
| 2h: App pipeline | Release a new version, and roll it back | Pull requests |
| 3a: Add a cache | Measure the database, add a cache, and measure again | Pipeline |
| 3b: Live with a cache | A wrong answer, a shorter memory, and a lost cache | Pull requests |
| 4a: Move to the edge | Measure from far away, add CloudFront, WAF and S3, and measure again | Pipeline |
| 4b: A sign-in for everyone | Replace the class key with Cognito, try false tokens, and disable an account | Pull requests |
| 4c: A stronger database | Move the links to Aurora in small steps, then make the writer fail | Pull requests |
| 5a: One table | Move the links to DynamoDB without losing any, and delete what you no longer need | Pull requests |
| 5b: Live with one table | Ask the table a hard question, try to steal the links from a server, and get a deleted link back | Pipeline |
| 6a: Remove the servers | Run the same app on Lambda, switch the visitors over, and delete the servers and the network | Pull requests |
| 6b: Live with it, and finish | Find the limits, close a second door, release with care, compare all six designs, and clean up for good | Pull requests |

## Every solution brings a new challenge

No design is simply "better". Each one removes a problem and hands you another. Look for both in every lab.

| Lab | The solution | The new challenge |
|---|---|---|
| 1 | One server. Simple and cheap | Everything fails together |
| 2 | Several servers and a managed database | Shared data, more parts to connect, and a much bigger bill |
| 2, as code | Terraform and a pipeline. Anyone can rebuild and review the system | One command can delete everything, and the pipeline is a new way into your account |
| 3 | A cache in front of the database | Two copies of the data. Which one is right, and what happens when the cache is down? |
| 4 | Edge locations, a real sign-in, and a database that repairs itself | A problem can hide in many more places, and it costs the most |
| 5 | A database with no servers to manage | You must know your questions before you design the table |
| 6 | No servers at all, and almost nothing to pay when nobody visits | A slow first visit, limits, and no server to log in to |

When someone recommends a solution, ask: **what new problem will it give me, and is that one easier to live with?**

## More notes for every lab

Each lab also has four shorter pages. Each ends with questions or exercises.

| Lab | Security | Networking | Cost | Well-Architected |
|---|---|---|---|---|
| 1 | [Security](lab-1/SECURITY.md) | [Networking](lab-1/NETWORKING.md) | [Cost](lab-1/COST.md) | [Ratings](lab-1/WELL-ARCHITECTED.md) |
| 2 | [Security](lab-2/SECURITY.md) | [Networking](lab-2/NETWORKING.md) | [Cost](lab-2/COST.md) | [Ratings](lab-2/WELL-ARCHITECTED.md) |
| 3 | [Security](lab-3/SECURITY.md) | [Networking](lab-3/NETWORKING.md) | [Cost](lab-3/COST.md) | [Ratings](lab-3/WELL-ARCHITECTED.md) |
| 4 | [Security](lab-4/SECURITY.md) | [Networking](lab-4/NETWORKING.md) | [Cost](lab-4/COST.md) | [Ratings](lab-4/WELL-ARCHITECTED.md) |
| 5 | [Security](lab-5/SECURITY.md) | [Networking](lab-5/NETWORKING.md) | [Cost](lab-5/COST.md) | [Ratings](lab-5/WELL-ARCHITECTED.md) |
| 6 | [Security](lab-6/SECURITY.md) | [Networking](lab-6/NETWORKING.md) | [Cost](lab-6/COST.md) | [Ratings](lab-6/WELL-ARCHITECTED.md) |

- **Security** is written for future security engineers, and **Networking** for future network engineers.
- **Cost** and **Well-Architected** are for everyone.

## Compare the designs

![Six designs for the same app. Lab 1 costs $13 a month, lab 2 $109, lab 3 $119, lab 4 $175, lab 5 $77 and lab 6 $8. Each one is good at something, and brings a challenge.](designs.png)

| | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 | Lab 6 |
|---|---|---|---|---|---|---|
| **Per month, left on** | about $13 | about $109 | about $119 | about $175 | about $77 | about $8 |
| **Per 3-hour class** | about $0.05 | about $0.42 | about $0.46 | about $0.71 | about $0.31 | about $0.03 |

Labs 2 and 3 include the standby database here. It is optional, and off at first in Terraform. Without it, lab 2 costs about 13 cents an hour and lab 3 about 14. Labs 4a and 4b cost about 14 cents an hour too, because Aurora comes only in lab 4c.

**How good is each design?** See [all the ratings side by side](WELL-ARCHITECTED.md). The prices behind this table are in the [price list](PRICES.md).
