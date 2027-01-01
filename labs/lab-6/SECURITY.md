# Lab 6: Security notes

**In one sentence:** there is no server to break into any more, but there is a second door to watch.

CloudFront, WAF, S3 and Cognito are the same as in [lab 4](../lab-4/SECURITY.md), and the table is the same as in [lab 5](../lab-5/SECURITY.md).

## What you no longer protect

| Gone | What could go wrong with it |
|---|---|
| The operating system | A missing update |
| Session Manager access | A person with too many permissions logs in |
| Security groups and subnets | A rule that is open too wide |
| A server that runs for weeks | An attacker who gets in, and stays |

**You still protect:** the code of your app, the libraries in its image, its role, and who may sign in. AWS takes care of more than before, but not of everything. This is the **shared responsibility model**.

## The role of the function

The function may do five things, and nothing else:

| Action | On what |
|---|---|
| `dynamodb:GetItem`, `PutItem`, `UpdateItem` | The table `links` |
| `logs:CreateLogStream`, `PutLogEvents` | The log group `shortener` |

It can't even download its own image. The Lambda service does that.

## Who may start the function

Only one API Gateway may. The function has no public address, and a **resource policy** on it names that one API.

## The check of the sign-in

| | Lab 5 | Lab 6 |
|---|---|---|
| Who checks the token? | The load balancer | API Gateway |
| The right user pool and the right page? | A rule about the issuer and `client_id` | The same, called `issuer` and `audience` |
| An access token, and not an "id" token? | A rule about `token_use` | A rule about the word `openid` in the token's scope, which only an access token has |

The app then trusts the door. That is safe only because nothing else can start the function.

## The second door

CloudFront reaches API Gateway over the internet, at an address like `https://abc123.execute-api.us-east-1.amazonaws.com`. That address is not secret, and it works for everybody. In labs 4 and 5, the load balancer was private, so this was impossible.

**What an attacker can do there:** send visits that WAF never sees. They still can't create links without a sign-in.

**What limits it now:** API Gateway refuses more than 200 visits a second. In session 6b, you also close the door, with a secret that CloudFront adds to every request. The app refuses everyone who doesn't show it.

![Three steps: open, key, locked. CloudFront learns the secret first, and only then does the app ask for it.](second-door.png)

Two limits of this way:

- The app itself refuses, so each refused visit still costs a little.
- The secret is in the settings of the function and of CloudFront. Everyone who may look at those settings can read it. To change it, you change the class key, and repeat the two steps.

## Known gaps

| Gap | What production would do |
|---|---|
| The second door needs a secret, and refuses late | Use a private connection, such as a Lambda function address that only CloudFront may use |
| The environment variables of a function are visible to everyone who may look at it | Keep real secrets in Secrets Manager. Ours holds one from session 6b: the secret of the second door |
| Nobody checks the image for known problems | Turn on image scanning in ECR |
| The sign-in gaps from lab 4 remain | See [lab 4](../lab-4/SECURITY.md) |

## Try it

1. Open your site through API Gateway's own address. Which of your protections still work, and which don't?
2. In the console, open the function and choose **Configuration**, then **Permissions**. Find the role, and the policy that says who may start the function.
3. Compare what an attacker could do with a stolen server in lab 5, and with a mistake in the app's code in lab 6.
