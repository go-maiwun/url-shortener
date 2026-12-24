# Lab 1: Networking notes

**In one sentence:** one server in a public subnet of the default VPC, reached through an Elastic IP.

## Configuration

| Item | Value |
|---|---|
| VPC | Default VPC, `172.31.0.0/16` |
| Subnet | A default public subnet (`/20`) in one Availability Zone |
| Public address | One Elastic IP |
| DNS | An `A` record for your name, TTL 60 seconds |
| IPv6 | Not used |

### Route table

| Destination | Target | Meaning |
|---|---|---|
| `172.31.0.0/16` | local | Traffic inside the VPC |
| `0.0.0.0/0` | Internet Gateway | Everything else goes to the internet |

The second route is what makes a subnet **public**. A server also needs a public address to use it.

### Security group: `shortener-web`

| Direction | Port | Source or destination | Purpose |
|---|---|---|---|
| In | 80 | `0.0.0.0/0` | Certificate check, and redirect to HTTPS |
| In | 443 | `0.0.0.0/0` | The app |
| Out | All | `0.0.0.0/0` | Software, logs and Systems Manager |

Security groups are **stateful**: a reply to allowed traffic is allowed automatically. Network ACLs, which work on whole subnets, are **stateless**. We leave the default network ACL in place, which allows everything.

## Inside the server

Docker has its own private network on the server:

| Container | Port | Reachable from |
|---|---|---|
| `caddy` | 80, 443 | The internet, because Docker publishes these ports |
| `app` | 8000 | Other containers only |
| `postgres` | 5432 | Other containers only |

Containers find each other by name. Caddy sends requests to `app:8000`, and the app connects to `postgres:5432`.

## Two directions to keep apart

- **Coming in:** browser → Internet Gateway → Elastic IP → Caddy → app.
- **Going out:** the server starts its own connections to GitHub, Docker Hub, CloudWatch and Systems Manager. No inbound rule is needed for these.

The server only knows its private address. The Internet Gateway translates between the private address and the Elastic IP.

## Limits of this design

- One server in one zone. If the zone has a problem, the site is down.
- Anyone can find the server's own address, because DNS points straight to it.
- Visitors far from the region wait for every request to make the full trip.

## Try it

1. Run `getent hosts YOUR-ADDRESS`, then `hostname -I` on the server. Why do they show different addresses? (The extra addresses that start with `172.17` or `172.18` usually belong to Docker.)
2. Run `curl -I http://YOUR-ADDRESS`. Which status code do you see, and which container sent it?
3. From your own computer, run `curl -m 5 http://YOUR-ELASTIC-IP:8000`. Why does it time out?
