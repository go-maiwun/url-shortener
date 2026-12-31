# Lab 3: Security notes

**In one sentence:** the cache is a new place where data lives, so it gets the same protection as the database.

Everything from [lab 2](../lab-2/SECURITY.md) still applies. This page covers what the cache adds.

## Security group chain

| Group | Accepts | From |
|---|---|---|
| `shortener-alb` | 80, 443 | Anywhere |
| `shortener-app` | 8000 | `shortener-alb` |
| `shortener-db` | 5432 | `shortener-app` |
| `shortener-cache` **(new)** | 6379 | `shortener-app` |

## How the cache is protected

| Control | Setting |
|---|---|
| Network | Private subnets and its own security group |
| Data in transit | **Encryption in transit** is on, so `CACHE_URL` starts with `rediss://` (two s's) |
| Data at rest | **Encryption at rest** is on |
| Contents | Only short codes and their addresses. No passwords or personal accounts |
| Lifetime | Entries are removed after one hour |

## Why the cache matters to an attacker

The app trusts what the cache says. Someone who can **write** to the cache could change where a popular link goes and send its visitors to a fake site. The database would still look correct.

That is why "it's only a cache" is not a reason to protect it less.

## Availability is part of security

The cache also protects the database when traffic suddenly rises. But this has two sides:

- **Known links** are answered by the cache, so a flood of requests for one link barely reaches the database.
- **Unknown codes** are never cached. Someone requesting random codes makes every request reach the database. Lab 4's WAF can limit this.

## Known gaps

| Gap | What production would do |
|---|---|
| The cache has no password. Only the network protects it | Use ElastiCache user accounts, or sign in with IAM |
| Requests for unknown codes always reach the database | Briefly cache "not found", and limit request rates |
| The gaps from lab 2 remain | See [lab 2](../lab-2/SECURITY.md) |

## Try it

1. On an app server, run the command below with your cache's endpoint. Then run it in CloudShell, which is outside your network. Give two reasons why the results differ.

   ```bash
   timeout 3 bash -c '</dev/tcp/CACHE-ENDPOINT/6379' && echo reachable || echo blocked
   ```
2. If you removed `shortener-cache`'s only inbound rule, would visitors notice? Test it, and look at the cache column on the web page. Restart the app container first with `sudo docker restart app`, because security groups don't cut connections that are already open. Afterwards, start **Terraform run** with **apply**, and Terraform puts the rule back.
