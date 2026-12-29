# Lab 2: Networking notes

**In one sentence:** your own VPC across three Availability Zones, with public subnets for the load balancer and NAT Gateway, and private subnets for everything else.

![The VPC, its nine subnets and three route tables](network.png)

## Address plan

VPC: `10.0.0.0/16`

| Layer | Zone a | Zone b | Zone c | Contains |
|---|---|---|---|---|
| Public | `10.0.0.0/24` | `10.0.1.0/24` | `10.0.2.0/24` | Load balancer, NAT Gateway (zone a) |
| App (private), servers in two zones at a time | `10.0.10.0/24` | `10.0.11.0/24` | `10.0.12.0/24` | EC2 servers |
| Data (private) | `10.0.20.0/24` | `10.0.21.0/24` | `10.0.22.0/24` | RDS |

AWS reserves five addresses in every subnet, so each `/24` has 251 you can use.

Each subnet is named after its layer and zone, such as `shortener-app-b`. In lab 2a, `deploy/check-network.sh` checks this whole page against your real network.

## Route tables

| Destination | Public | App | Data |
|---|---|---|---|
| `10.0.0.0/16` | local | local | local |
| `0.0.0.0/0` | Internet Gateway | NAT Gateway | *No route* |

By hand, you build this network in lab 2a and add the NAT Gateway in lab 2c. With Terraform, that is labs 2d and 2e. Until then, the app layer has no way out either.

This table is the whole difference between public and private. The data layer has no path to the internet in either direction.

## Load balancer settings

| Setting | Value |
|---|---|
| Type | Application Load Balancer, internet-facing |
| Subnets | All three public subnets. At least two zones are required |
| Listener 80 | Redirect to HTTPS |
| Listener 443 | Forward to the target group, with the ACM certificate |
| Target group | HTTP, port 8000 |
| Health check | `/healthz`, expects status 200 |

## DNS

Your name now has an **alias** `A` record that points to the load balancer. Always use its name, because its IP addresses can change. A normal `CNAME` record is not allowed at the top of a zone; an alias is.

RDS also gives you a **name**, called an endpoint. After a failover, the same name points to the new primary, so the app only has to reconnect.

## Paths through the network

- **Visitor:** Internet Gateway → load balancer → app server → RDS
- **Server going out:** app server → NAT Gateway → Internet Gateway → ECR, Secrets Manager, CloudWatch, Systems Manager

The NAT Gateway replaces the server's private address with its own public one. It accepts replies, but nobody outside can start a connection through it.

## Limits of this design

- **One NAT Gateway in zone a.** If that zone fails, servers in b and c lose their way out. New servers could not download the app. Production would use one per zone.
- Traffic between zones is charged by the gigabyte.
- The NAT Gateway charges by the hour and by the gigabyte. Free **S3 gateway endpoints** can reduce this, because ECR stores image layers in S3.

## Try it

1. On an app server, run `curl -s https://checkip.amazonaws.com`. Whose address is it?
2. Remove the `0.0.0.0/0` route from the app route table for a minute. Does the site still work? What would fail when Auto Scaling starts a new server? Put it back.
3. Run `getent ahostsv4 YOUR-ADDRESS`. Why are there several addresses?
