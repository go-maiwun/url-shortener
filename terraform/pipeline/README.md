# Let GitHub run Terraform

In lab 2g, GitHub Actions takes over the job of running Terraform. This small project tells your AWS account to trust **one** GitHub repository. You run it once, by hand, and keep it.

There is no password and no access key. Each time a workflow runs, GitHub shows a signed identity, and AWS gives it a temporary sign-in.

![A pull request runs the plan with a role that can only look. After you merge, you choose apply, which uses a role that may build.](delivery.png)

## The three workflows

They are in `.github/workflows/`.

| Workflow | What starts it | What it does |
|---|---|---|
| **Hello** | You | Prints the identity of your repository. It does not touch AWS |
| **Terraform plan** | A pull request that changes a `terraform/lab-` folder | Writes the plan on the pull request |
| **Terraform run** | You, from the `main` branch | Plans, applies or destroys |

The two Terraform workflows do nothing until the variable `DOMAIN` exists, so they stay quiet in the public course repository.

## The two roles

| Role | Who can use it | What it can do |
|---|---|---|
| `shortener-github-plan` | Pull requests in your repository | Read only |
| `shortener-github-apply` | The `main` branch of your repository | Build and delete, but not change its own permissions |

## What GitHub needs to know

In your **private** repository, under **Settings**, **Secrets and variables**, **Actions**:

| Name | Kind | Value |
|---|---|---|
| `AWS_ACCOUNT_ID` | Secret | Your 12-digit account number |
| `CLASS_KEY` | Secret | Your class key |
| `LAB` | Variable | The folder to run, such as `lab-2`. Change it when you move to the next lab |
| `ZONE_NAME` | Variable | Your hosted zone, such as `example.com` |
| `DOMAIN` | Variable | The address of your site, such as `maria.example.com` |
| `ALERT_EMAIL` | Variable | Where alarm emails go |

## Set it up

1. Run the **Hello** workflow, and copy the line that it prints.
2. In this folder, copy `terraform.tfvars.example` to `terraform.tfvars`, and replace the example with your line.
3. Run `terraform init -backend-config=../backend.hcl`, then `terraform apply`. It adds 6 resources.
4. Add the values above to GitHub.

If your account already has a GitHub identity provider, AWS refuses a second one. Bring in the one you have, and apply again:

```bash
terraform import aws_iam_openid_connect_provider.github \
  arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com
```

## Know the risks

- **Whoever can merge to `main` can change your AWS account.** Protect your GitHub account with two-factor authentication.
- **Keep the repository private.** The plans show details of your account.
- **The apply role is strong.** It can create the role of the app servers, so a determined attacker could use that role to get further. Companies limit this with a **permissions boundary**.
- **The actions are fixed to exact copies.** The long code after each `@` means that nobody can change an action without you noticing.
