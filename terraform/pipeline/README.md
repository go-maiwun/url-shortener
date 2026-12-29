# Let GitHub run Terraform

In lab 2g, GitHub Actions takes over the job of running Terraform. This small project tells your AWS account to trust **one** GitHub repository. You run it once, by hand, and keep it.

There is no password and no access key. Each time a workflow runs, GitHub shows a signed identity, and AWS gives it a temporary sign-in.

## The three workflows

They are in `.github/workflows/`.

| Workflow | What starts it | What it does |
|---|---|---|
| **Hello** | You | Prints the identity of your repository. It does not touch AWS |
| **Terraform plan** | A pull request that changes `terraform/shortener` | Writes the plan on the pull request |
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
| `ZONE_NAME` | Variable | Your hosted zone, such as `example.com` |
| `DOMAIN` | Variable | The address of your site, such as `maria.example.com` |
| `ALERT_EMAIL` | Variable | Where alarm emails go |

## Know the risks

- **Whoever can merge to `main` can change your AWS account.** Protect your GitHub account with two-factor authentication.
- **Keep the repository private.** The plans show details of your account.
- **The apply role is strong.** It can create the role of the app servers, so a determined attacker could use that role to get further. Companies limit this with a **permissions boundary**.
- **The actions are fixed to exact copies.** The long code after each `@` means that nobody can change an action without you noticing.
