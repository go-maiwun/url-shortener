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
| Out | All | `0.0.0.0/0` | Software, logs, metrics and Systems Manager |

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

The CloudWatch agent also goes out, over HTTPS. Nothing in AWS connects in to collect your metrics. The diagram draws a direct line to CloudWatch and Systems Manager, but this traffic really leaves through the Internet Gateway.

**An Elastic IP can't move to another Region.** In session 1d you need a new address, so you must change the A record. The low TTL of 60 seconds now pays off: most visitors follow the new address within a minute or two.

**Alarm actions don't use your network at all.** When an alarm reboots the server, AWS does it from outside, as if someone pressed the button. That is why it works even when the server's own network is broken.

**Moving the Elastic IP is a simple way to switch servers.** In session 1c, you move it to a new server. The DNS record doesn't change, so nobody waits for DNS to catch up. From lab 2, a load balancer does this job for you.

Snapshots don't use your network either. They are copied inside AWS.

The server only knows its private address. The Internet Gateway translates between the private address and the Elastic IP.

## Limits of this design

- The alarms watch the server from inside AWS. They would not notice a wrong DNS record or a closed port, because the server itself would look healthy.
- One server in one zone. If the zone has a problem, the site is down.
- Anyone can find the server's own address, because DNS points straight to it.
- Visitors far from the Region wait for every request to make the full trip.

## Try it

1. Run `getent hosts YOUR-ADDRESS`, then `hostname -I` on the server. Why do they show different addresses? (The extra addresses that start with `172.17` or `172.18` usually belong to Docker.)
2. Run `curl -I http://YOUR-ADDRESS`. Which status code do you see, and which container sent it?
3. From your own computer, run `curl -m 5 http://YOUR-ELASTIC-IP:8000`. Why does it time out?
