# Lab 2: Security notes

**In one sentence:** the servers and database move to private subnets, and each layer accepts traffic only from the layer in front of it.

## What improved since lab 1

| Lab 1 | Lab 2 |
|---|---|
| The server has a public address | Only the load balancer does |
| Database password in a file | Fetched from Secrets Manager using the IAM role |
| Certificate and private key on the server | Held by ACM. The private key never reaches your servers |
| A broken-into server exposes the whole database disk | The database runs separately. An attacker still gets the app's access to it |

## Security group chain

| Group | Accepts | From |
|---|---|---|
| `shortener-alb` | 80, 443 | Anywhere |
| `shortener-app` | 8000 | `shortener-alb` |
| `shortener-db` | 5432 | `shortener-app` |

The last two name a **security group** as the source, not an address. New servers get access automatically, and nothing else in the VPC does.

## Permissions the servers have

This is the role `shortener-server`:

| Permission | Limit it to |
|---|---|
| `AmazonSSMManagedInstanceCore` | |
| `CloudWatchAgentServerPolicy` | |
| `AmazonEC2ContainerRegistryPullOnly` | Can download images but not change them |
| `secretsmanager:GetSecretValue` | The ARN of this one secret |

In lab 2b, the temporary build server uses a **different role**, `shortener-builder`, which can push images but can't read the secret. If an app server is broken into, the attacker must not be able to replace the image that every server runs.

## Who can change the system

This table matters as much as the firewall rules. An attacker who can change the system does not need to break into it.

| Who | Can do | Protected by |
|---|---|---|
| You, in the console or with `aws login` | Everything | Your password and a second factor |
| GitHub, on a pull request | Look at everything | The role `shortener-github-plan` trusts only pull requests in your repository |
| GitHub, on `main` | Build and delete the lab | The role `shortener-github-apply` trusts only `main` in your repository |
| GitHub, when it stores an image | Add images to one ECR repository | The role `shortener-github-image` trusts only `main`, and can do nothing else |
| Anyone who can read the state bucket | Read the class key and details of everything | The bucket is private and encrypted |

GitHub has **no stored password or access key**. It shows a signed identity each time, and AWS gives it a sign-in that soon ends. See [how it works](../../terraform/pipeline/README.md).

## Encryption

| Path or place | Encrypted? |
|---|---|
| Browser to load balancer | Yes, HTTPS |
| Load balancer to server | **No**, plain HTTP on port 8000 inside the VPC |
| Server to RDS | Yes, when RDS offers it. The app does not verify the database's certificate |
| RDS storage and backups | Yes, if chosen when you create the database. It can't simply be switched on later |
| Secrets Manager and ECR | Yes, always |

## Known gaps

| Gap | What production would do |
|---|---|
| Nobody is **forced** to review a plan. A private repository on a free GitHub plan can't require it | Require a review and an approval before every apply |
| The apply role can create the servers' role, and an attacker could use that to get further | Add a permissions boundary |
| Changes in the console can go unseen | Use AWS Config to watch for them |
| The class key is in the launch template's user data, which is **not secret** | Store it in Secrets Manager too |
| Plain HTTP between load balancer and servers | Use HTTPS there if your rules require it |
| The database certificate is not verified | Give the app the RDS certificate bundle and require verification |
| The database gets new versions only when somebody changes the code. We do this so that the move to Aurora works in lab 4c | Let AWS install small updates by itself, because they repair security problems |
| Images are not checked for known weaknesses | Turn on ECR image scanning |
| A stored version could be replaced by another image with the same name | Turn on **tag immutability** in ECR |
| No request limits, and still one shared key | Lab 4 |

## Try it

1. Find an app server's private address. Why can't you open it from your computer, even if you allow port 8000 from anywhere?
2. Change the source of `shortener-db` from the app group to your own IP address. What stops working? **Security groups don't cut connections that are already open**, so replace the app servers, or restart the app container with `sudo docker restart app`, to see the effect. Then change it back.
3. Look at the launch template as an administrator. What sensitive value can you read, and what can't you find?
4. Try to start **Terraform run** with "apply" from a branch that is not `main`. Two separate things stop you. Which are they?
