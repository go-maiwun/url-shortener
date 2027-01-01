# Use this repository without the course

In the course, an instructor gives you a step-by-step guide for each lab. You don't have those guides, but everything else is here. There are three ways to use it. Start with the first.

| Way | What you need | Cost |
|---|---|---|
| **1. Read** | Nothing | Free |
| **2. Run the app on your computer** | Docker Desktop | Free |
| **3. Build one design in AWS** | An AWS account, a domain name and a GitHub account | From 1 to 24 cents an hour |

## 1. Read

Open the [lab reading](README.md), and read the pages from lab 1 to lab 6 in order. Each one starts with a problem, and ends with the new problems that its solution brought.

## 2. Run the app on your computer

Follow [Run it on your computer](../README.md#run-it-on-your-computer). One command starts everything.

## 3. Build one design in AWS

> **This costs money until you delete it.** First set a budget alert in **Billing and Cost Management**. Read the cost page of the lab, and do **Delete it again**, below, on the same day.

You don't have to build the labs in order. Each folder in `terraform/` builds a complete system. GitHub builds the app and runs Terraform for you.

**Prepare once:**

1. In Route 53, make a public hosted zone for your domain. At the company where you bought the domain, enter the zone's four name servers.
2. In Amazon ECR, in `us-east-1`, create a private repository with the name `url-shortener`.
3. Install the AWS CLI, Terraform and Git. The versions are [listed here](../terraform/README.md#what-you-need-first). On Windows, use Git Bash.
4. Make a **private** copy of this repository, with **Use this template**, and download it.
5. In your copy, run `aws login`, and then `./deploy/create-state-bucket.sh`.
6. Follow [Set it up](../terraform/pipeline/README.md#set-it-up), so that GitHub may work in your account. Set the variable `LAB` to the folder that you want, such as `lab-2`.
7. Only for labs 4 to 6: run `./deploy/check-cloudfront.sh`. AWS does not let every new account use CloudFront. Only AWS Support can change that, and it can take several days.

**Build:**

1. On GitHub, under **Actions**, run **App** on `main`. Its summary shows a version, such as `a1b2c3d`.
2. On a new branch, put that version in `terraform/app-version.txt`. For labs 4 to 6, also change these settings in the `variables.tf` of the lab:

   | Lab | Setting | Change it to | If you don't |
   |---|---|---|---|
   | 4 | `sign_in` | `"cognito"` | Everybody uses the class key, as in lab 4a |
   | 5 | `storage` | `"dynamodb"` | Postgres and the cache are built too |
   | 6 | `compute` | `"lambda"` | The servers and the network are built too |

   In lab 4, leave `database` on `"rds"`. Aurora can't be built from nothing, because it starts from a snapshot of RDS.
3. Open a pull request, and read the plan. Then merge it.
4. Run **Terraform run** on `main` with **apply**. It takes 10 to 25 minutes.
5. Confirm the email from AWS, so that alarms can reach you. Then open your address.

**Invite yourself,** if people sign in with Cognito. Run this in CloudShell, with your own email address:

```bash
EMAIL=you@example.com
POOL=$(aws cognito-idp list-user-pools --max-results 60 --output text \
  --query "UserPools[?Name=='shortener'].Id")
aws cognito-idp admin-create-user --user-pool-id $POOL \
  --username $EMAIL --user-attributes \
  Name=email,Value=$EMAIL Name=email_verified,Value=true
```

You get an email with a temporary password.

**Delete it again:**

1. Run **Terraform run** with **destroy**, and type `destroy` in the second box.
2. Run `./deploy/check-cleanup.sh`. Every line should say `gone`, except the three `shortener-github-` roles.
3. If you don't want to build anything again, [take the pipeline away](../terraform/pipeline/README.md#take-it-away-at-the-end-of-the-course), and then run `./deploy/finish-course.sh`. Delete the hosted zone yourself, if you no longer need it.
