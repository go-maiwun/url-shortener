# Terraform

From lab 2d on, you describe AWS in files, and Terraform builds it.

![How Terraform works: plan compares your files, the state and your AWS account. After you type yes, apply makes the changes and updates the state.](how-it-works.png)

## The folders

| Folder | What it is | When you delete it from AWS |
|---|---|---|
| `lab-2/` | The complete lab 2 system | After every class |
| `lab-3/` | Lab 2, plus a cache. The new parts are in `cache.tf` | After every class |
| `lab-4/` | Lab 3, behind CloudFront and WAF, with Cognito and Aurora. The new parts are in `edge.tf`, `page.tf`, `signin.tf` and `aurora.tf` | After every class |
| `lab-5/` | Lab 4, with one DynamoDB table in place of Postgres and the cache. The new parts are in `dynamodb.tf` | After every class |
| `lab-6/` | Lab 5, with Lambda and API Gateway in place of the servers and the network. The new parts are in `lambda.tf` | After every class |
| `pipeline/` | Lets your GitHub repository sign in to AWS ([read more](pipeline/README.md)) | Never, until the course is over |
| `app-version.txt` | One line: which version of the app runs, on the servers or on Lambda ([how to release](pipeline/README.md)) | |
| `mine/` | Your own work from labs 2d to 2f. You create it, and it is not in the course repository | After every class |

**Each lab has a folder that is complete by itself.** To see exactly what a lab adds, compare two folders.

**All labs share one state,** because they are the same system at different stages, and only one can run at a time. If lab 2 is running and you plan the next lab, Terraform shows only the difference.

## The files in a lab folder

| File | What it builds |
|---|---|
| `versions.tf` | Nothing. It fixes the versions and says where the state is kept |
| `variables.tf` | Nothing. It lists the values that you can change |
| `network.tf` | VPC, subnets, route tables, internet gateway and NAT Gateway |
| `security.tf` | The security groups |
| `database.tf` | The RDS database |
| `aurora.tf` | Lab 4c only: Aurora, and the steps to move the links to it. Nothing in it is built until `database` says `copy` |
| `dynamodb.tf` | Lab 5: the table, its private route, the permission to use it, and the steps to move the links to it |
| `lambda.tf` | Lab 6: the function, its role, API Gateway, and the steps to move the app to them |
| `iam.tf` | The role that the app servers use |
| `loadbalancer.tf` | Load balancer, listeners and target group |
| `servers.tf` | Launch template, Auto Scaling group and log group |
| `dns.tf` | The certificate and your DNS records |
| `alarms.tf` | The alarms, and the emails they send |
| `cache.tf` | From lab 3: the cache, its security group and its alarms |
| `edge.tf` | From lab 4: CloudFront, WAF, and their alarms |
| `page.tf` | From lab 4: the bucket for the web page, and the files in it |
| `signin.tf` | From lab 4b: Cognito, and the token check on the load balancer. Nothing in it is built until `sign_in` says `cognito` |
| `outputs.tf` | Nothing. It shows useful values at the end |
| `user-data.sh.tftpl` | The script that each new server runs |

In lab 2e, you add these files in stages:

![Building the system in stages: the network with 33 resources, then a way out, data and roles, the front door, the servers and the alarms, 60 in total.](stages.png)

### Settings that you change in the labs

They are in `variables.tf`, and you change their `default` in a pull request.

| Setting | Lab | What it does |
|---|---|---|
| `database_standby` | 2e, optional | `true` adds a standby database. It doubles the price |
| `cache_ttl` | 3b | How many seconds a link stays in the cache |
| `visits_per_minute` | 4a | How many visits WAF allows from one address |
| `sign_in` | 4b | `key` is the shared class key. `cognito` gives each person a sign-in |
| `token_minutes` | 4b | How long one sign-in works |
| `token_check` | 4b | Who checks the tokens: `load-balancer`, or `app` if that fails |
| `database` | 4c | The steps of the move to Aurora: `rds`, `copy`, `switch`, `aurora`. **Set it back to `rds` before you build from nothing** |
| `storage` | 5a | The steps of the move to DynamoDB: `copy`, `switch`, `dynamodb` |
| `compute` | 6a | The steps of the move to Lambda: `add`, `switch`, `lambda` |
| `memory` | 6b | How much memory each copy of the app gets on Lambda |
| `visits_per_second` | 6b | API Gateway refuses visits above this number |
| `second_door` | 6b | The steps to close API Gateway's own address: `open`, `key`, `locked` |
| `trusted_version`, `new_version_percent` | 6b | A careful release: who keeps the old version, and how many visitors try the new one |

**To do a lab again from its beginning,** first set its settings back, with a pull request:

| Lab | Set back to |
|---|---|
| 3b | `cache_ttl` to `3600` |
| 4 | `sign_in` to `"key"`, and `database` to `"rds"` |
| 5 | `storage` to `"copy"` |
| 6 | `compute` to `"add"`, `memory` to `512`, `visits_per_second` to `200`, `second_door` to `"open"`, `trusted_version` to `""`, and `new_version_percent` to `10` |

In labs 2d to 2f, you put your own values in `terraform.tfvars` instead.

## What you need first

- Terraform 1.17 or newer, and the AWS CLI 2.32 or newer
- A Route 53 hosted zone
- An ECR repository named `url-shortener`, with the app image in it. You build the image by hand in lab 2b, and GitHub builds it from lab 2h

Terraform only looks up the zone and the repository. It never deletes them.

## Use it by hand (labs 2d to 2f)

In the guides, you do this in your own folder, `terraform/mine`. These are the same commands for the finished folder:

```bash
aws login                                       # sign in, with us-east-1 as the Region
./deploy/create-state-bucket.sh                 # only the first time
cd terraform/lab-2
cp terraform.tfvars.example terraform.tfvars    # only the first time, then put in your values
terraform init -backend-config=../backend.hcl   # only the first time in each folder
terraform plan                                  # shows what would change, and changes nothing
terraform apply                                 # shows it again, and waits for you to type "yes"
```

When you finish for the day, `terraform destroy` deletes all of it, **including the database and your links**. Then run `./deploy/check-cleanup.sh` from the main folder.

## Use it through GitHub (from lab 2g)

GitHub Actions runs the same commands for you, and somebody can read the plan before anything changes. See [Let GitHub build and deploy](pipeline/README.md). **From then on, stop running `apply` on your own computer.** Two places that change the same system get in each other's way.

## Five rules

1. **Read the plan before you say yes.** Look for the words **destroy** and **replaced**.
2. **Do not change these resources in the console.** Terraform puts them back the next time you apply.
3. **"No changes" does not mean "nobody touched anything".** Terraform only watches what it built.
4. **Never commit `terraform.tfvars` or a state file.** Git already ignores both. The first holds your class key, and the state holds details of everything you built.
5. **Do commit `.terraform.lock.hcl`.** It makes everyone use the same provider version. If you update the provider, record it for every kind of computer:

```bash
terraform providers lock -platform=linux_amd64 -platform=darwin_arm64 \
  -platform=darwin_amd64 -platform=windows_amd64
```

Rule 3 surprises many people, so here it is as a picture:

![Terraform compares only what is in your files and its state. A changed alarm is found. A new rule that somebody else added is not.](drift.png)

## The state

Terraform keeps a record of what it built, called the **state**. Without it, Terraform does not know that your resources exist. It lives in a private, encrypted S3 bucket that keeps old versions, and it is locked while someone is changing things.

If Terraform says that the state is locked, check first that nobody else is running it. Only then use `terraform force-unlock` with the ID in the message.
