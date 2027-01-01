# Lab 5: Networking notes

**In one sentence:** the database leaves the VPC, and a gateway endpoint gives servers a free, direct route to it.

CloudFront, DNS and the load balancer are the same as in [lab 4](../lab-4/NETWORKING.md).

## Address plan

VPC: `10.0.0.0/16`

| Layer | Zone a | Zone b | Zone c | Contains |
|---|---|---|---|---|
| Public | `10.0.0.0/24` | `10.0.1.0/24` | `10.0.2.0/24` | NAT Gateway (zone a) |
| App (private) | `10.0.10.0/24` | `10.0.11.0/24` | `10.0.12.0/24` | EC2 servers |
| Load balancer (private) | `10.0.30.0/24` | `10.0.31.0/24` | `10.0.32.0/24` | Internal load balancer |

The data subnets are gone. They disappear in the last step of lab 5a, together with Postgres and the cache.

## Route table for the app subnets

| Destination | Target |
|---|---|
| `10.0.0.0/16` | local |
| DynamoDB prefix list (`pl-...`) **(new)** | Gateway endpoint (`vpce-...`) |
| `0.0.0.0/0` | NAT Gateway |

A **prefix list** is a list of address ranges that AWS keeps up to date. Here it holds DynamoDB's public addresses in your Region.

AWS uses the **most specific** matching route. DynamoDB's ranges are more specific than `0.0.0.0/0`, so this traffic uses the endpoint and not the NAT Gateway.

## How a gateway endpoint works

- It is a **route**, not a device. It has no address in your subnet and no security group.
- The app still uses DynamoDB's normal public name. DNS does not change.
- It is regional. It reaches only tables in the same Region as the VPC.
- Attach it to the **right route table**. If you choose the wrong one, nothing breaks: traffic quietly uses the NAT Gateway, and you pay for it.

## Gateway and interface endpoints

| | Gateway endpoint | Interface endpoint |
|---|---|---|
| Works with | S3 and DynamoDB only | Many AWS services |
| How | An entry in the route table | A network interface with a private address in your subnet |
| Security group | No | Yes |
| Cost | Free | By the hour and by the gigabyte |

## What still uses the NAT Gateway

ECR, CloudWatch and Systems Manager. With interface endpoints for these, plus an S3 gateway endpoint for ECR's image layers, the app servers would need no internet access. Compare the hourly cost before deciding: several interface endpoints can cost more than one NAT Gateway. The load balancer would still need a way to fetch Cognito's keys.

## Limits of this design

- The NAT Gateway is still in a single zone, but it matters less. Reading and writing links no longer depends on the public internet route.
- The table is in one Region. DynamoDB **global tables** can copy it to others.

## Try it

1. Open the app route table and find the `pl-` entry. Who keeps it up to date?
2. Detach the endpoint from the route table. Does the site still work? Which path is it using now? Attach it again.
3. Why does the app need no security group rule for DynamoDB, although it needed one for Aurora?
