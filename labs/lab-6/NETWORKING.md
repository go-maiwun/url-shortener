# Lab 6: Networking notes

**In one sentence:** you have no network of your own any more. Every connection goes from one AWS service to another, with its identity checked each time.

## What you built in lab 2, and what is left

| Part | Lab 5 | Lab 6 |
|---|---|---|
| VPC | 1 | 0 |
| Subnets | 9 | 0 |
| Route tables | 3 | 0 |
| Security groups | 2 | 0 |
| NAT Gateway and internet gateway | 1 each | 0 |
| DNS records, certificate, CloudFront | Yes | Yes, the same |

## How the parts find and trust each other

| From | To | How it finds it | Why it is let in |
|---|---|---|---|
| Visitor | CloudFront | DNS: your own address | Everybody may |
| CloudFront | API Gateway | The API's own public name | Everybody may. From lab 6b, CloudFront must show a secret |
| API Gateway | Lambda | The name of the function | A policy on the function names this API |
| Lambda | DynamoDB | DynamoDB's normal public name | The function's role |

In labs 1 to 5, the question was often "can this address reach that port?". Now it is always "**who** is asking, and may they?".

## Two details that catch people

- **The Host header.** API Gateway serves very many customers, and uses the address in the request to find yours. So CloudFront must send API Gateway's own address, and not the one that the visitor typed. In Terraform, this is the policy `Managed-AllViewerExceptHostHeader`. With the wrong policy, every visit gets `403`.
- **The Authorization header.** CloudFront passes it on, because this policy passes on everything else, and because nothing is kept in the cache. Without it, nobody could create links.

## When does Lambda need a VPC?

Only when it must reach something inside one, such as an RDS database. Then you connect the function to your subnets, and the security groups, routes and perhaps the NAT Gateway come back. With Postgres, our function would need all that. **The choice of DynamoDB in lab 5 is what makes this lab so simple.**

## Limits of this design

- The way from CloudFront to API Gateway goes over the internet. It is encrypted, but not private.
- Everything runs in one Region.

## Try it

1. Look for your VPC in the console after lab 6a. What is left there, and who made it?
2. Run `dig +short` on your address, and on API Gateway's own address. Who answers?
3. Your company wants to keep Postgres, and still use Lambda. Draw the network that you need.
