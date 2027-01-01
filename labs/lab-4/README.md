# Lab 4: CloudFront, Cognito and Aurora

![Architecture for lab 4](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h, in three sessions. The code is in [`terraform/lab-4`](../../terraform/README.md).

| Session | What changes | After it |
|---|---|---|
| **4a: Move to the edge** | CloudFront, WAF and S3. The load balancer becomes private | Distant visitors wait less |
| **4b: A sign-in for everyone** | Cognito replaces the class key | You know who creates links |
| **4c: A stronger database** | Aurora replaces RDS, and the links move with it | A reader can take over quickly |

The picture above shows the end of 4c. In yours, the writer may be in zone b, because the first one ready gets the job. These pictures show the end of [4a](after-lab-4a.png) and [4b](after-lab-4b.png).

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The problems from lab 3:** users far away wait longer, app servers waste time sending files that never change, everyone shares one class key, and all links are in one database on one computer.

**The fix:** receive visitors at AWS locations around the world, filter bad traffic there, give each person their own sign-in, and use a database that can repair itself.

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
- **Why we use it:** each visitor connects to a nearby location. CloudFront keeps copies of the web page's files there and sends them immediately. Other requests travel to your Region over AWS's own network.
- **Remember:** we tell CloudFront *not* to keep copies of redirects. If it did, clicks would not reach the app and could not be counted.

![Without CloudFront, a visitor in Sydney waits for three long round trips, about 600 ms. With CloudFront, a short link needs one long trip, about 215 ms, and the web page comes from a copy nearby, about 20 ms.](distance.png)

The numbers are an example, for one round trip of 200 ms. You measure your own in lab 4a.

- **VPC origin:** this feature lets CloudFront reach a load balancer in a private subnet. The load balancer no longer has a public address, so nobody can go around CloudFront.

### AWS WAF: the filter

- **What it is:** a web application firewall. It inspects each request and can block it.
- **Why we use it:** it stops common attacks, and visitors who send too many requests, before they reach your servers.
- **Remember:** WAF is attached to CloudFront. It is a set of rules, not a separate stop on the journey. A security group checks addresses and ports; WAF looks inside the web request. It can also be wrong, and block a real visitor.

![WAF sees a request, not a person. It lets a normal visitor in and blocks a known attack. It also blocks your own load test, and a big office on a busy day, because both send too many visits from one address.](what-waf-sees.png)

### Amazon S3: file storage

- **What it is:** storage for files of any kind, with no server to manage.
- **Why we use it:** the web page is only a few files that rarely change. S3 stores them cheaply and leaves the app servers free for real work.
- **Remember:** keep the bucket **private**. Only CloudFront is given permission to read it. When you change a file in S3, CloudFront still has its old copy, for up to one day.

![Terraform uploads a new page to S3, but CloudFront and the visitors still have the old one, for up to one day or until you clear the copies.](stale-page.png)

### Amazon Cognito: sign-in

- **What it is:** a service that manages user accounts and sign-in.
- **Why we use it:** storing passwords safely is difficult, and mistakes are serious. Cognito does it for us and gives each user a **token**, which is a signed, short-lived proof of who they are.
- **Remember:** the load balancer does not ask Cognito about every request. It gets Cognito's public keys and uses them to check each token's signature.

### Amazon Aurora: the stronger database

- **What it is:** a database built by AWS that works like Postgres, so the app talks to it in the same way.
- **Why we use it:** its storage keeps copies of the data across three Availability Zones and grows by itself. A **reader** in another zone shares that storage and can quickly take over from the **writer**.
- **Remember:** unlike the RDS standby in lab 2, a reader can also answer queries. Our app uses only the writer, so here the reader is for failover.

![The app always calls one name. When the writer in zone a fails, the reader in zone b becomes the writer, and the name follows. The shared storage does not move. Links in the cache keep working, and the others can fail for some seconds.](failover.png)

**The links move in small steps.** Aurora starts with a copy of the links, from a snapshot of RDS. One word in `variables.tf` says which step you are at, so each step can be reviewed, and you can stop in the middle:

![Four steps: rds, copy, switch, aurora. First only RDS, then Aurora is built next to it from a snapshot, then the app uses Aurora, and at the end RDS is deleted.](move-to-aurora.png)

**The app must know about failover too.** For some seconds after it, the database's name can still lead to the old writer, which is only a reader now. An app that keeps this connection can open links, but can't create any, until somebody restarts it. Ours accepts only the writer. See `target_session_attrs` in `app/storage.py`.

![After a failover, a simple app stays connected to the old writer, which refuses new links. Our app hangs up and tries again, until it finds the new writer.](old-address.png)

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53 | Points your name to CloudFront |
| ACM | Provides the certificate for both CloudFront and the load balancer. CloudFront accepts only certificates from `us-east-1`, the Region we use |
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

## Every solution brings a new challenge

| You gained | It brought |
|---|---|
| A front door near every visitor | One more place where an old copy can hide |
| A filter against attacks | It can also refuse real visitors, and your own tests |
| A load balancer that nobody can reach | You can't open it directly either, when you look for a fault |
| A page that needs no server | The page and the app are now released separately, and must fit together |
| A sign-in for each person | A list of people to look after, and tokens that nobody can take back before they end |
| A database that repairs itself in seconds | An app that must notice it, and the largest line on the bill, even with no visitors |
| A move without a long break | Links made after the snapshot stay behind, unless you stop people from creating links first |

## What this design does not solve

- It has many parts. Each one costs money and needs to be understood.
- Several of them are billed by the hour, even with no visitors.
- The app only ever looks up one link by its code. That is a very simple job for a relational database.

## Check your understanding

1. Why must short links work without a sign-in, while `/api/*` requires one?
2. What could an attacker do if the load balancer still had a public address?
3. CloudFront does not keep copies of redirects. What does it still improve for someone opening a link from far away?
4. The writer fails. Which links still open, and which do not? Why?

**Next:** [Lab 5](../lab-5/README.md) asks whether we need a relational database at all.
