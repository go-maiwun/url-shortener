# Build lab 2 with Terraform

The same design that you built by hand in [lab 2](../labs/lab-2/README.md), written as code. Terraform reads the files in `shortener/`, compares them with your AWS account, and makes the difference.

![How Terraform works: plan compares your files, the state and your AWS account. After you type yes, apply makes the changes and updates the state.](how-it-works.png)

In class, you write your own copy in a new folder, `terraform/mine`. The files here are the finished version, for when you are stuck.

## The files

| File | What it builds |
|---|---|
| `versions.tf` | Nothing. It fixes the versions and says where the state is kept |
| `variables.tf` | Nothing. It lists the values that you can change |
| `network.tf` | VPC, subnets, route tables, internet gateway and NAT Gateway |
| `security.tf` | The three security groups |
| `database.tf` | The RDS database |
| `iam.tf` | The role that the app servers use |
| `loadbalancer.tf` | Load balancer, listeners and target group |
| `servers.tf` | Launch template, Auto Scaling group and log group |
| `dns.tf` | The certificate and your DNS records |
| `alarms.tf` | Three alarms, and the emails they send |
| `outputs.tf` | Nothing. It shows useful values at the end |
| `user-data.sh.tftpl` | The script that each new server runs |

## What you need first

- Terraform 1.17 or newer, and the AWS CLI 2.32 or newer
- A Route 53 hosted zone
- An ECR repository named `url-shortener`, with the app image in it (lab 2b)

Terraform only looks up the zone and the repository. It never deletes them.

## Use it

```bash
aws login                                       # sign in, with us-east-1 as the Region
./deploy/create-state-bucket.sh                 # only the first time
cd terraform/shortener
cp terraform.tfvars.example terraform.tfvars    # only the first time, then put in your values
terraform init -backend-config=backend.hcl      # only the first time
terraform plan                                  # shows what would change, and changes nothing
terraform apply                                 # shows it again, and waits for you to type "yes"
```

When you finish for the day, `terraform destroy` deletes all of it, **including the database and your links**. Then run `./deploy/check-cleanup.sh` from the main folder.

## Four rules

1. **Read the plan before you type "yes".** Look for the words **destroy** and **replaced**.
2. **Do not change these resources in the console.** Terraform puts them back the next time you apply.
3. **Never commit `terraform.tfvars` or a state file.** Git already ignores both. The first holds your class key, and the state holds details of everything you built.
4. **Do commit `.terraform.lock.hcl`.** It makes everyone use the same provider version.

## From your computer to GitHub

From lab 2g on, GitHub Actions runs these files for you. See [Let GitHub run Terraform](pipeline/README.md).

## The state

Terraform keeps a record of what it built, called the **state**. Without it, Terraform does not know that your resources exist. It lives in a private, encrypted S3 bucket that keeps old versions, and it is locked while someone is changing things.

If Terraform says that the state is locked, check first that nobody else is running it. Only then use `terraform force-unlock` with the ID in the message.
