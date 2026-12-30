# Lab 4: CloudFront, Cognito and Aurora

![Architecture for lab 4](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h. The folder `terraform/lab-4` and the step-by-step guide are not ready yet. Read this page now to understand the design.

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The problems from lab 3:** users far away wait longer, app servers waste time sending files that never change, and everyone shares one class key.

**The fix:** receive visitors at AWS locations around the world, filter bad traffic there, and give each person their own sign-in.

## Two kinds of request

**Opening a short link** is most of the traffic. It is public:

browser → CloudFront → load balancer → server → cache → database, if the link is not cached

**Creating a link** needs a sign-in:

1. CloudFront sends the web page, which is stored in S3.
2. The user signs in with Cognito and receives a token.
3. The browser sends the token with its request.
4. The load balancer checks the token, then forwards the request to a server.

CloudFront chooses where to send each request by its path:

| Path | Goes to | Sign-in needed |
|---|---|---|
| `/app/*` | S3 | No |
| `/api/*` | Load balancer, which checks the token | Yes |
| Everything else, such as `/aB3xY9z` | Load balancer | No |

## New services

### Amazon CloudFront: the worldwide front door

- **What it is:** a content delivery network (CDN), with locations around the world.
- **Why we use it:** each visitor connects to a nearby location. CloudFront keeps copies of the web page's files there and sends them immediately. Other requests travel to your region over AWS's own network.
- **Remember:** we tell CloudFront *not* to keep copies of redirects. If it did, clicks would not reach the app and could not be counted.
- **VPC origin:** this feature lets CloudFront reach a load balancer in a private subnet. The load balancer no longer has a public address, so nobody can go around CloudFront.

### AWS WAF: the filter

- **What it is:** a web application firewall. It inspects each request and can block it.
- **Why we use it:** it stops common attacks, and visitors who send too many requests, before they reach your servers.
- **Remember:** WAF is attached to CloudFront. It is a set of rules, not a separate stop on the journey. A security group checks addresses and ports; WAF looks inside the web request.

### Amazon S3: file storage

- **What it is:** storage for files of any kind, with no server to manage.
- **Why we use it:** the web page is only a few files that rarely change. S3 stores them cheaply and leaves the app servers free for real work.
- **Remember:** keep the bucket **private**. Only CloudFront is given permission to read it.

### Amazon Cognito: sign-in

- **What it is:** a service that manages user accounts and sign-in.
- **Why we use it:** storing passwords safely is difficult, and mistakes are serious. Cognito does it for us and gives each user a **token**, which is a signed, short-lived proof of who they are.
- **Remember:** the load balancer does not ask Cognito about every request. It gets Cognito's public keys and uses them to check each token's signature.

### Amazon Aurora: the stronger database

- **What it is:** a database built by AWS that works like Postgres, so the app needs no changes.
- **Why we use it:** its storage keeps copies of the data across three Availability Zones and grows by itself. A **reader** in another zone shares that storage and can quickly take over from the **writer**.
- **Remember:** unlike the RDS standby in lab 2, a reader can also answer queries. Our app uses only the writer, so here the reader is for failover.

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53 | Points your name to CloudFront |
| ACM | Provides the certificate for both CloudFront and the load balancer. CloudFront accepts only certificates from `us-east-1`, the region we use |
| Elastic Load Balancing | Now private. Checks tokens on `/api/*` and spreads requests |
| EC2 Auto Scaling | Keeps the servers running |
| ElastiCache | Answers most link look-ups |
| VPC, subnets | The load balancer is now in private subnets too |
| Internet Gateway, NAT Gateway | Only for outgoing connections. Visitors arrive through CloudFront |
| Security groups | The load balancer accepts traffic only from CloudFront |
| ECR | Holds the app image |
| Secrets Manager | Holds the Aurora password |
| IAM | Permissions for the servers |
| Systems Manager, CloudWatch | Terminal access and logs |

## What this design does not solve

- It has many parts. Each one costs money and needs to be understood.
- Several of them are billed by the hour, even with no visitors.
- The app only ever looks up one link by its code. That is a very simple job for a relational database.

## Check your understanding

1. Why must short links work without a sign-in, while `/api/*` requires one?
2. What could an attacker do if the load balancer still had a public address?
3. CloudFront does not keep copies of redirects. What does it still improve for someone opening a link from far away?

**Next:** [Lab 5](../lab-5/README.md) asks whether we need a relational database at all.
