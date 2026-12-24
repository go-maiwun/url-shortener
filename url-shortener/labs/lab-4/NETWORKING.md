# Lab 4: Networking notes

**In one sentence:** visitors connect to a nearby CloudFront location, and CloudFront reaches a private load balancer through a VPC origin.

## What changed since lab 3

| Item | Lab 3 | Lab 4 |
|---|---|---|
| DNS points to | Load balancer | CloudFront |
| Load balancer | Internet-facing, public subnets | Internal, private subnets |
| Internet Gateway | Visitors come in, servers go out | Servers go out only |
| Public subnets contain | Load balancer, NAT Gateway | NAT Gateway only |

You can't change an internet-facing load balancer into an internal one. You create a new one.

## Address plan

VPC: `10.0.0.0/16`

| Layer | Zone a | Zone b | Zone c | Contains |
|---|---|---|---|---|
| Public | `10.0.0.0/24` | `10.0.1.0/24` | `10.0.2.0/24` | NAT Gateway (zone a) |
| App (private) | `10.0.10.0/24` | `10.0.11.0/24` | `10.0.12.0/24` | EC2 servers |
| Data (private) | `10.0.20.0/24` | `10.0.21.0/24` | `10.0.22.0/24` | Aurora, ElastiCache |
| Load balancer (private) **(new)** | `10.0.30.0/24` | `10.0.31.0/24` | `10.0.32.0/24` | Internal load balancer |

## Route tables

| Destination | Public | App | Load balancer | Data |
|---|---|---|---|---|
| `10.0.0.0/16` | local | local | local | local |
| `0.0.0.0/0` | Internet Gateway | NAT Gateway | NAT Gateway | *No route* |

The load balancer has a way out because it must fetch Cognito's public keys from a public address.

> **To confirm in the lab:** AWS's page on token checking does not describe private load balancers. If the keys can't be fetched, set `AUTH_MODE=cognito` and the app checks tokens instead.

## CloudFront settings

| Path | Origin | Caching |
|---|---|---|
| `/app/*` | S3 | On |
| `/api/*` | Load balancer (VPC origin) | Off |
| Default | Load balancer (VPC origin) | Off. The app also sends `Cache-Control: no-store` |

- **Allowed methods:** `/api/*` must allow `POST`.
- **Load balancer paths:** use the managed policies `CachingDisabled` and `AllViewer`. They pass on the `Authorization` header, which carries the token, and the visitor's host name, which must match the load balancer's certificate.
- **S3 path:** do **not** forward the host name. S3 would reject the request.
- **After you change a file in S3,** create an invalidation for `/app/*`. Otherwise CloudFront keeps sending its old copy for a while.
- **VPC origin:** the VPC must have an Internet Gateway attached, even though this traffic does not use it.

## DNS

Your name has alias records that point to the CloudFront distribution. CloudFront answers with the address of a location near the visitor.

## Why distant visitors get faster

Starting an HTTPS connection takes several round trips. With CloudFront, those trips go to a nearby location, not to the region. CloudFront then reuses its own open connections to the region.

- **Web page files** are usually answered nearby, without contacting the region.
- **Redirects** still go to the region once, because we count clicks.

## Limits of this design

- The app and database are still in one region. If the region has a problem, short links stop.
- The NAT Gateway is still in a single zone.

## Try it

1. Run `curl -sI https://YOUR-ADDRESS/app/index.html` twice. What does the `x-cache` header say each time?
2. Do the same with a short link. Why does `x-cache` never say it was a hit?
3. Try to open the load balancer's own DNS name from your computer. Why does it fail?
