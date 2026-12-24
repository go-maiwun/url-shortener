# Lab 3: Networking notes

**In one sentence:** the same network as lab 2, with the cache added to the data subnets.

The address plan, route tables, load balancer and DNS are the same as in [lab 2](../lab-2/NETWORKING.md).

## What is new

| Item | Value |
|---|---|
| Location | The data subnets: `10.0.20.0/24`, `10.0.21.0/24`, `10.0.22.0/24` |
| Subnet group | Lists the subnets ElastiCache may use |
| Port | 6379 |
| Name | A private endpoint, used in `CACHE_URL` |
| Allowed source | The `shortener-app` security group |

No route table changes. The cache and servers are in the same VPC, so the **local** route already connects them.

## How the connections behave

- **Connections stay open.** Each server keeps a few connections to the cache and the database and reuses them. Opening a new one for every request would add extra round trips.
- **Short timeouts.** The app waits at most half a second for the cache, then uses the database. A slow cache must not make the whole site slow.
- **Distance matters.** A server in zone a talking to a cache in zone b is slightly slower than one in the same zone. The time is small, but it happens on every request.

## Where the time goes

For a cache hit, most of the total time is the visitor's trip to the region. The cache look-up inside the VPC is tiny in comparison. This is why the cache helps the **database** more than it helps a distant **visitor**. Lab 4 works on the visitor's distance.

## Limits of this design

- If the cache has a single node, it is in one zone. If that zone fails, the app uses the database until the cache is back.
- Every visitor still travels to one region.
- The NAT Gateway is still in a single zone.

## Try it

1. On an app server, run `getent hosts CACHE-ENDPOINT`. Which subnet is the address in?
2. Use the web page's **Look up link** button from your own computer. Compare the time for `MISS` and `HIT`. Why is the difference so small?
