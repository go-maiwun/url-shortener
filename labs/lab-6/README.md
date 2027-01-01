# Lab 6: Serverless

![Architecture for lab 6](architecture.png)

> **How you build it:** with Terraform, through pull requests, as in labs 2g and 2h. The code is in [`terraform/lab-6`](../../terraform/README.md).

| Session | What you do | After it |
|---|---|---|
| **6a: Remove the servers** | Run the same app on Lambda, switch the visitors over, then delete the servers and the whole network | You pay almost nothing when nobody visits |
| **6b: Live with it, and finish** | Find the limits, close a second door and release with care. Then compare all six designs, and clean up for good | You can choose a design, and say why |

**Go deeper:** [Security](SECURITY.md) · [Networking](NETWORKING.md) · [Cost](COST.md) · [Well-Architected](WELL-ARCHITECTED.md)

**The question from lab 5:** the servers, the load balancer and the NAT Gateway cost about $69 a month, even when nobody visits. Do we need them at all?

**The answer:** not for this app. **Serverless** does not mean that there are no servers. It means that they are not yours. AWS starts your app when a visitor comes, and stops it after the answer.

## How a request travels

Steps 1 to 5 in the diagram are the same as in lab 5. Then:

6. CloudFront passes short links and `/api/*` to API Gateway. For `/api/*`, API Gateway first checks the sign-in.
7. API Gateway starts the Lambda function, which runs the app.
8. The app reads from or writes to DynamoDB, and answers.

## New services

### AWS Lambda: the app without a server

- **What it is:** a service that runs your code for each request. You give it the app and a role, and no server, disk or network.
- **Why we use it:** you pay only while the app works, and it grows by itself. Ten visitors at the same moment get ten copies of the app.
- **Remember:**
  - Each copy answers **one visitor at a time**, and is then **frozen** until the next one.
  - A new copy must first start the app. This is a **cold start**, and that visitor waits longer: about two seconds in our test. The next visitors get a copy that is already warm. The very first start of a new function can take much longer. We once saw 9.6 seconds.
  - Your account has a limit for how many copies may run at the same time. New accounts start with a low one.

### Amazon API Gateway: the door

- **What it is:** a managed door for web requests. It checks them, counts them and passes them on.
- **Why we use it:** it does what the load balancer did, including the check of the sign-in, but it charges for each request and not for each hour.
- **Remember:** it has a public address of its own. Somebody who finds it can go around CloudFront and WAF. In session 6b, you try this, and close the door.

![One quiet day. Two servers cost money for all 24 hours. Lambda costs money only in the moments when somebody visits. With very many visitors all day long, servers can become cheaper again.](pay-for-work.png)

## The same app, with one change

The app is a normal web app, and Lambda does not send web requests. It sends messages. A small helper from AWS, the **Lambda Web Adapter**, turns each message into a web request, and the answer back into a message. It is one line in the [`Dockerfile`](../../Dockerfile). On a server, nobody starts it. So the same image runs in every lab.

But one habit of the app had to change:

![On a server, the app notes a click in memory and saves it later. Lambda freezes the app right after the answer, so the click can be lost. In lab 6, the app saves every click before it answers.](lost-click.png)

**Before you move an app to Lambda, ask: does it do anything after it has answered?**

## How the app moves

The links stay where they are. The servers and Lambda use the same table, so both can run at the same time.

![Three steps. Add: Lambda is built next to the servers. Switch: CloudFront sends the visitors to Lambda, and the servers are still there. Remove: the servers and the whole network are deleted.](move-to-lambda.png)

In our test, half of the visitors waited less than 36 ms with Lambda, and 10 ms with the servers. The app itself was as quick as before. The rest is the longer way: every visit now goes over the internet to API Gateway, which then starts the function.

## What disappeared, and who does its work now

| Removed | Who does it now |
|---|---|
| Load balancer | API Gateway checks the sign-in and passes visitors on |
| Servers and Auto Scaling | Lambda starts as many copies as it needs |
| Updates of the operating system | AWS does them. You still update your image |
| VPC, subnets and security groups | Nobody. There is nothing of yours to put in a network |
| NAT Gateway and gateway endpoint | Nobody. Lambda reaches AWS services directly |
| Session Manager | Nobody. There is no server to log in to. You have only the logs |

## A flood of visits

Lambda grows by itself, so something else must say "enough". Each service on the way has its own limit:

![WAF counts each address. API Gateway counts all visits together, and refuses those above your limit. Lambda refuses when your account's limit is reached. DynamoDB takes them all, and charges for each.](flood.png)

The setting is `visits_per_second`. In session 6b, you set it very low, and see who gets refused.

## The second door

API Gateway's own address goes around CloudFront and WAF. You close it with a secret, in two steps:

![First everybody gets in through both doors. Then CloudFront starts to show a secret. Then the app lets in only who shows it, and an attacker gets 403.](second-door.png)

## A careful release

Lambda keeps every version of the function. So you can let a few visitors try the new one, while the others stay with the version that you trust:

![Before: everybody gets version 4. Then 10 percent try version 5. If something is wrong, everybody goes back to version 4 in a few seconds. If all is well, everybody gets version 5.](careful-release.png)

## Services you already know

| Service | Its job in this lab |
|---|---|
| Route 53, ACM | Your name and its certificate |
| CloudFront, WAF, S3 | Receive and filter visitors, and send the web page |
| Cognito | Sign-in |
| DynamoDB | Keeps the links. Nothing changed |
| IAM | A new, smaller role: three actions on the table, and writing logs |
| ECR | Holds the app image. Now Lambda downloads it |
| CloudWatch, SNS | Logs, alarms and emails |

## Every solution brings a new challenge

| You gained | It brought |
|---|---|
| Almost nothing to pay when nobody visits | The first visitor after a quiet time waits longer |
| It grows by itself | It can also grow until your account's limit, or until the bill hurts |
| No servers to update or repair | You can't log in and look. You have only logs and numbers |
| No network to build | API Gateway has a public door of its own, and WAF does not guard it |
| A bill that follows the visitors | With very many visitors, servers are cheaper |

## The last cleanup

After session 6b, the things that you kept during the course go too. The order matters:

![First the lab, then the GitHub roles, then the images and the state bucket, and last the hosted zone, if you want.](last-cleanup.png)

## Check your understanding

1. Serverless does not mean "no servers". What does it mean?
2. Why did the app lose clicks on Lambda with its old setting? Name another kind of work that would have the same problem.
3. In lab 5, two servers stood in two zones, so that one could fail. Who takes care of that now?
4. Your app needs 40 seconds to start. What would your first visitor see? Would you move it to Lambda?
