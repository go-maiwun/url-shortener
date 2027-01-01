# Lab 5: Security notes

**In one sentence:** there is no database password any more. IAM decides exactly what each server may do to one table.

CloudFront, WAF, S3, Cognito and the load balancer are the same as in [lab 4](../lab-4/SECURITY.md).

## Two ways to protect a database

| | Aurora (lab 4) | DynamoDB (lab 5) |
|---|---|---|
| Who may connect? | Security group: anything in the app group | No connection to control. Every request is checked |
| How does it prove who it is? | User name and password | Signed with the IAM role's temporary credentials |
| What may it do? | Whatever that database user can do | Only the actions in the IAM policy |
| Secret to store and change | Yes, in Secrets Manager | None |

## The IAM policy

The app needs three actions on one table:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem"],
    "Resource": "arn:aws:dynamodb:us-east-1:ACCOUNT-ID:table/links"
  }]
}
```

Look at what is missing. Without `Scan` and `Query`, a broken-into server can't list every link. Without `DeleteItem` and `DeleteTable`, it can't delete them. It could still overwrite a link whose code it knows, so the role still matters.

Also **remove** the permission to read the Aurora secret. Permissions that nobody uses are a risk.

## Security group chain

| Group | Accepts | From |
|---|---|---|
| `shortener-alb` | 443 | The security group that CloudFront creates for VPC origins |
| `shortener-app` | 8000 | `shortener-alb` |

The database and cache groups are gone. DynamoDB is not in your VPC, so it has no security group.

## Encryption

- **At rest:** DynamoDB always encrypts tables.
- **In transit:** the app uses HTTPS for every DynamoDB request.

## Extra control: the endpoint policy

A gateway endpoint has its own policy. By default it allows everything. You can limit it to the `links` table, so a broken-into server can't use it to copy data to a table in someone else's account.

## Known gaps

| Gap | What production would do |
|---|---|
| The endpoint policy is open by default | Limit it to this table |
| The table can be deleted by an administrator's mistake. We leave it so, because `terraform destroy` must work in class | Turn on deletion protection |
| Reads and writes of items are not in CloudTrail by default | Turn on data events for the table |
| The sign-in gaps from lab 4 remain | See [lab 4](../lab-4/SECURITY.md) |

## Try it

1. On an app server, try `aws dynamodb scan --table-name links --region us-east-1`. What does the error tell you?
2. Remove `dynamodb:PutItem` from the policy for a minute. What still works on the site? Put it back.
3. An attacker takes over one app server. Compare what they could do to the data in lab 4 and in lab 5.
