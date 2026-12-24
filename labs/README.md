# Lab reading

Read the page for each lab before you build it. Each one explains every service in the diagram and why it is there.

The app never changes. Each lab changes what runs around it, to fix a problem you saw in an earlier design.

| Lab | Problem it solves | New services |
|---|---|---|
| [1. One server](lab-1/README.md) | Get a working site online | EC2, EBS, VPC, Route 53, IAM, Systems Manager, CloudWatch |
| [2. Load balancer and RDS](lab-2/README.md) | One failed server takes everything down | Elastic Load Balancing, Auto Scaling, RDS, NAT Gateway, ACM, Secrets Manager, ECR |
| [3. Cache](lab-3/README.md) | Popular links overload the database | ElastiCache |
| [4. CloudFront and Aurora](lab-4/README.md) | Distant users are slow, and there is no real sign-in | CloudFront, WAF, S3, Cognito, Aurora |
| [5. DynamoDB](lab-5/README.md) | Do we need a relational database at all? | DynamoDB, VPC gateway endpoint |

## Notes for each role

Every lab also has two shorter pages. Read the one closest to the work you want to do, then try the exercises at the end.

| Lab | Security engineers | Network engineers |
|---|---|---|
| 1 | [Security](lab-1/SECURITY.md) | [Networking](lab-1/NETWORKING.md) |
| 2 | [Security](lab-2/SECURITY.md) | [Networking](lab-2/NETWORKING.md) |
| 3 | [Security](lab-3/SECURITY.md) | [Networking](lab-3/NETWORKING.md) |
| 4 | [Security](lab-4/SECURITY.md) | [Networking](lab-4/NETWORKING.md) |
| 5 | [Security](lab-5/SECURITY.md) | [Networking](lab-5/NETWORKING.md) |
