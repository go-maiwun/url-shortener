# Price list

Every cost page uses these prices. They are list prices for US East (N. Virginia), `us-east-1`, in US dollars, checked in **December 2026** from published price summaries. AWS changes prices, so check the official page before you rely on one.

| Service | Price used | Official page |
|---|---|---|
| EC2 `t3.micro`, Linux | $0.0104 an hour | [EC2](https://aws.amazon.com/ec2/pricing/on-demand/) |
| EBS gp3 | $0.08 per GB a month | [EBS](https://aws.amazon.com/ebs/pricing/) |
| EBS snapshots | $0.05 per GB a month | [EBS](https://aws.amazon.com/ebs/pricing/) |
| Public IPv4 address, in use or idle | $0.005 an hour | [VPC](https://aws.amazon.com/vpc/pricing/) |
| NAT Gateway | $0.045 an hour, plus $0.045 per GB | [VPC](https://aws.amazon.com/vpc/pricing/) |
| Application Load Balancer | $0.0225 an hour, plus $0.008 per capacity unit per hour | [ELB](https://aws.amazon.com/elasticloadbalancing/pricing/) |
| RDS PostgreSQL `db.t4g.micro` | $0.016 an hour. Multi-AZ $0.032 | [RDS](https://aws.amazon.com/rds/postgresql/pricing/) |
| RDS gp3 storage | $0.115 per GB a month. Multi-AZ $0.23 | [RDS](https://aws.amazon.com/rds/postgresql/pricing/) |
| ElastiCache `cache.t4g.micro`, Valkey | $0.0128 an hour | [ElastiCache](https://aws.amazon.com/elasticache/pricing/) |
| Aurora serverless (Standard) | $0.12 per ACU an hour, $0.10 per GB a month, $0.20 per million I/O requests | [Aurora](https://aws.amazon.com/rds/aurora/pricing/) |
| DynamoDB on-demand | $0.125 per million read units, $0.625 per million write units | [DynamoDB](https://aws.amazon.com/dynamodb/pricing/) |
| DynamoDB storage | $0.25 per GB a month after the first 25 GB | [DynamoDB](https://aws.amazon.com/dynamodb/pricing/) |
| DynamoDB point-in-time recovery | $0.20 per GB a month | [DynamoDB](https://aws.amazon.com/dynamodb/pricing/) |
| DynamoDB restore of a table | $0.15 per GB, once | [DynamoDB](https://aws.amazon.com/dynamodb/pricing/) |
| Lambda, x86 | $0.20 per million requests, $0.0000166667 per GB-second. First million requests and 400,000 GB-seconds a month free | [Lambda](https://aws.amazon.com/lambda/pricing/) |
| API Gateway, HTTP API | $1.00 per million requests | [API Gateway](https://aws.amazon.com/api-gateway/pricing/) |
| AWS WAF, from 1 February 2027 | $0.01 an hour per protected resource, plus $0.60 per million requests | [WAF](https://aws.amazon.com/waf/pricing/) |
| CloudFront | First 1 TB and 10 million requests a month free | [CloudFront](https://aws.amazon.com/cloudfront/pricing/) |
| Cognito, Lite and Essentials | First 10,000 active users a month free | [Cognito](https://aws.amazon.com/cognito/pricing/) |
| Route 53 hosted zone | $0.50 a month | [Route 53](https://aws.amazon.com/route53/pricing/) |
| Secrets Manager | $0.40 per secret a month | [Secrets Manager](https://aws.amazon.com/secrets-manager/pricing/) |
| ECR private storage | $0.10 per GB a month | [ECR](https://aws.amazon.com/ecr/pricing/) |
| CloudWatch Logs | $0.50 per GB collected, first 5 GB a month free, plus $0.03 per GB a month stored | [CloudWatch](https://aws.amazon.com/cloudwatch/pricing/) |
| CloudWatch metrics and alarms | First 10 custom metrics, 10 alarms and 3 dashboards free. Then $0.30 per metric and $0.10 per alarm a month | [CloudWatch](https://aws.amazon.com/cloudwatch/pricing/) |
| SNS email | First 1,000 a month free, then $2 per 100,000 | [SNS](https://aws.amazon.com/sns/pricing/) |
| Data Lifecycle Manager | Free. You pay for the snapshots | [EBS](https://aws.amazon.com/ebs/pricing/) |
| S3 Standard | $0.023 per GB a month | [S3](https://aws.amazon.com/s3/pricing/) |

## Assumptions

- A month is 730 hours.
- Totals are for a system with **almost no traffic**. Charges for usage are explained separately on each page.
- App servers use the default 8 GB disk. The lab 1 server uses 16 GB.
- No credits, Free Tier allowances, Savings Plans or taxes are taken off, unless a page says so.

To check a design yourself, use the free [AWS Pricing Calculator](https://calculator.aws/).
