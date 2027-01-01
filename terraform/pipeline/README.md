# Let GitHub build and deploy

In lab 2g, GitHub Actions takes over the job of running Terraform. In lab 2h, it also tests, builds and stores new versions of the app. This small project tells your AWS account to trust **one** GitHub repository. You run it once, by hand, and keep it.

There is no password and no access key. Each time a workflow runs, GitHub shows a signed identity, and AWS gives it a temporary sign-in.

![A pull request runs the plan with a role that can only look. After you merge, you choose apply, which uses a role that may build.](delivery.png)

## The four workflows

They are in `.github/workflows/`.

| Workflow | What starts it | What it does |
|---|---|---|
| **Hello** | You | Prints the identity of your repository. It does not touch AWS |
| **Terraform plan** | A pull request that changes a `terraform/lab-` folder, `app-version.txt` or the web page in `static/` | Writes the plan on the pull request |
| **Terraform run** | You, from the `main` branch | Plans, applies or destroys |
| **App** | A pull request or a merge that changes the app, or you | Tests the app, builds the image and starts it once. After a merge, stores it in ECR |

Until the variable `DOMAIN` exists, the two Terraform workflows do nothing, and **App** only tests and builds. So the public course repository never touches AWS.

## The three roles

| Role | Who can use it | What it can do |
|---|---|---|
| `shortener-github-plan` | Pull requests in your repository | Read only |
| `shortener-github-apply` | The `main` branch of your repository | Build and delete, but not change its own permissions. Of all roles, it may make only the two that the app uses |
| `shortener-github-image` | The `main` branch of your repository | Store images in the `url-shortener` repository, and nothing else |

## Release a new version of the app

![You change the app, and the App workflow stores a new version. You change app-version.txt to release it. You undo that change to roll back.](release.png)

The file [`terraform/app-version.txt`](../app-version.txt) holds one line: the version that your servers run, and from lab 6, Lambda.

1. **Build:** merge a change to the app. The summary of the **App** run shows the new version, such as `a1b2c3d`.
2. **Release:** put that version in `app-version.txt`, open a pull request, read the plan, merge, and start **Terraform run** with **apply**.
3. **Roll back:** put the old version back in the same way. On GitHub, the **Revert** button on the merged pull request does it for you.

`latest` is the image that you built by hand in lab 2b. The pipeline never changes it.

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

Work in your **private** copy of this repository.

1. Run the **Hello** workflow, and copy the line that it prints.
2. In this folder, copy `terraform.tfvars.example` to `terraform.tfvars`, and replace the example with your line.
3. Run `../../deploy/create-state-bucket.sh`. It is safe to run again, and it writes the file `backend.hcl` that the next step needs.
4. Run `terraform init -backend-config=../backend.hcl`, then `terraform apply`. It adds 8 resources. It needs the ECR repository from lab 2b.
5. Add the values above to GitHub.

If your account already has a GitHub identity provider, AWS refuses a second one. Bring in the one you have, and apply again:

```bash
terraform import aws_iam_openid_connect_provider.github \
  arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com
```

## Take it away at the end of the course

Session 6b shows the whole last cleanup. For this project, the order matters: first destroy the lab with **Terraform run**, because that needs the roles. Then, in this folder, on your own computer:

```bash
terraform init -backend-config=../backend.hcl
terraform destroy
```

It removes 8 resources. Delete the ECR repository and the state bucket only after that, because this step still needs both.

## Know the risks

- **Whoever can merge to `main` can change your AWS account.** Protect your GitHub account with two-factor authentication.
- **Keep the repository private.** The plans show details of your account.
- **The apply role is strong.** It can create the roles of the app servers and of Lambda, so a determined attacker could use them to get further. Companies limit this with a **permissions boundary**.
- **The actions are fixed to exact copies.** The long code after each `@` means that nobody can change an action without you noticing.
