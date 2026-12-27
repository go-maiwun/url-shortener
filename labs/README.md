# Lab reading

Read the page for each lab before you build it. Each one explains every service in the diagram and why it is there.

The app never changes. Each lab changes what runs around it, to fix a problem you saw in an earlier design.

| Lab | Problem it solves | New services |
|---|---|---|
| [1. One server](lab-1/README.md) | Get a working site online, look after it, and be able to replace it | EC2, EBS, VPC, Route 53, IAM, Systems Manager, CloudWatch, SNS, Data Lifecycle Manager |
| [2. Load balancer and RDS](lab-2/README.md) | One failed server takes everything down | Elastic Load Balancing, Auto Scaling, RDS, NAT Gateway, ACM, Secrets Manager, ECR |
| [3. Cache](lab-3/README.md) | Popular links overload the database | ElastiCache |
| [4. CloudFront and Aurora](lab-4/README.md) | Distant users are slow, and there is no real sign-in | CloudFront, WAF, S3, Cognito, Aurora |
| [5. DynamoDB](lab-5/README.md) | Do we need a relational database at all? | DynamoDB, VPC gateway endpoint |

## More notes for every lab

Each lab also has four shorter pages. Each ends with questions or exercises.

| Lab | Security | Networking | Cost | Well-Architected |
|---|---|---|---|---|
| 1 | [Security](lab-1/SECURITY.md) | [Networking](lab-1/NETWORKING.md) | [Cost](lab-1/COST.md) | [Ratings](lab-1/WELL-ARCHITECTED.md) |
| 2 | [Security](lab-2/SECURITY.md) | [Networking](lab-2/NETWORKING.md) | [Cost](lab-2/COST.md) | [Ratings](lab-2/WELL-ARCHITECTED.md) |
| 3 | [Security](lab-3/SECURITY.md) | [Networking](lab-3/NETWORKING.md) | [Cost](lab-3/COST.md) | [Ratings](lab-3/WELL-ARCHITECTED.md) |
| 4 | [Security](lab-4/SECURITY.md) | [Networking](lab-4/NETWORKING.md) | [Cost](lab-4/COST.md) | [Ratings](lab-4/WELL-ARCHITECTED.md) |
| 5 | [Security](lab-5/SECURITY.md) | [Networking](lab-5/NETWORKING.md) | [Cost](lab-5/COST.md) | [Ratings](lab-5/WELL-ARCHITECTED.md) |

- **Security** is written for future security engineers, and **Networking** for future network engineers.
- **Cost** and **Well-Architected** are for everyone.

## Compare the five designs

| | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 |
|---|---|---|---|---|---|
| **Per month, left on** | about $13 | about $117 | about $127 | about $183 | about $85 |
| **Per 3-hour class** | about $0.05 | about $0.45 | about $0.49 | about $0.74 | about $0.34 |

| Pillar | Lab 1 | Lab 2 | Lab 3 | Lab 4 | Lab 5 |
|---|---|---|---|---|---|
| Operational excellence | Fair | Fair | Fair | Fair | Fair |
| Security | Fair | Fair | Fair | Good | Good |
| Reliability | Weak | Good | Good | Good | Good |
| Performance efficiency | Weak | Fair | Good | Strong | Strong |
| Cost optimization | Good | Fair | Fair | Weak | Good |
| Sustainability | Fair | Fair | Fair | Fair | Good |

See [how the ratings work](WELL-ARCHITECTED.md) and the [price list](PRICES.md).
