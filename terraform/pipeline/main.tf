# Lab 2g: let one GitHub repository sign in to your AWS account, without any password or key.

data "aws_caller_identity" "me" {}

locals {
  account = data.aws_caller_identity.me.account_id

  # The only roles that the pipeline may create and change: one for the app servers,
  # and one for Lambda (from lab 6).
  app_roles = [
    "arn:aws:iam::${local.account}:role/shortener-server",
    "arn:aws:iam::${local.account}:role/shortener-function",
  ]
  server_profile = "arn:aws:iam::${local.account}:instance-profile/shortener-server"

  # Three roles. The last part of the identity says what GitHub was doing at that moment.
  roles = {
    plan  = "pull_request"        # any pull request in your repository
    apply = "ref:refs/heads/main" # only code that was merged to main
    image = "ref:refs/heads/main" # the same, but this role may only store app images (lab 2h)
  }
}

# "AWS, believe identity cards that GitHub signed."
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github" {
  for_each = local.roles

  name        = "shortener-github-${each.key}"
  description = "GitHub Actions: ${each.key}"

  # Who may use this role: only this repository, and only for this purpose.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "${var.github_identity}:${each.value}"
        }
      }
    }]
  })
}

# ---- Plan: may look at everything, and change nothing ----

resource "aws_iam_role_policy_attachment" "plan" {
  role       = aws_iam_role.github["plan"].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ---- Apply: may build and delete, but not hand out permissions ----

resource "aws_iam_role_policy_attachment" "apply" {
  role       = aws_iam_role.github["apply"].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess" # everything except users, roles and permissions
}

# The app needs a role too, so allow exactly these, and no others.
resource "aws_iam_role_policy" "manage_server_role" {
  name = "manage-server-role"
  role = aws_iam_role.github["apply"].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "TheAppRoles"
        Effect = "Allow"
        Action = [
          "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:UpdateRole", "iam:UpdateRoleDescription",
          "iam:UpdateAssumeRolePolicy", "iam:TagRole", "iam:UntagRole", "iam:ListRoleTags",
          "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:PutRolePolicy", "iam:DeleteRolePolicy",
          "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
        ]
        Resource = local.app_roles
      },
      {
        Sid      = "OnlyThesePolicies"
        Effect   = "Allow"
        Action   = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = local.app_roles
        Condition = {
          ArnEquals = {
            "iam:PolicyARN" = [
              "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
              "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy",
              "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly",
            ]
          }
        }
      },
      {
        Sid    = "TheServerProfile"
        Effect = "Allow"
        Action = [
          "iam:CreateInstanceProfile", "iam:DeleteInstanceProfile", "iam:GetInstanceProfile",
          "iam:AddRoleToInstanceProfile", "iam:RemoveRoleFromInstanceProfile",
          "iam:TagInstanceProfile", "iam:UntagInstanceProfile", "iam:ListInstanceProfileTags",
        ]
        Resource = local.server_profile
      },
      {
        Sid       = "GiveTheRolesToServersAndLambdaOnly"
        Effect    = "Allow"
        Action    = "iam:PassRole"
        Resource  = local.app_roles
        Condition = { StringEquals = { "iam:PassedToService" = ["ec2.amazonaws.com", "lambda.amazonaws.com"] } }
      },
    ]
  })
}

# ---- Image: may store new versions of the app, and nothing else ----

data "aws_ecr_repository" "app" {
  name = "url-shortener"
}

resource "aws_iam_role_policy" "push_image" {
  name = "push-image"
  role = aws_iam_role.github["image"].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "SignInToEcr"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*" # AWS does not allow a narrower choice for this one
      },
      {
        Sid    = "ThisRepositoryOnly"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer", "ecr:DescribeImages",
        ]
        Resource = data.aws_ecr_repository.app.arn
      },
    ]
  })
}

output "roles" {
  description = "The roles that GitHub can use"
  value       = { for name, role in aws_iam_role.github : name => role.arn }
}
