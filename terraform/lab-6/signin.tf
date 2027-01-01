# New in lab 4b: a personal sign-in with Cognito, in place of the shared class key.
#
# Nothing in this file is built while the setting "sign_in" says "key". See variables.tf.
# "count" is how Terraform says "zero or one of these".

locals {
  cognito = var.sign_in == "cognito"
  page    = "https://${var.domain}/app/index.html"

  # Where Cognito's tokens come from. The issuer is written inside every token.
  issuer    = local.cognito ? "https://${aws_cognito_user_pool.main[0].endpoint}" : ""
  client_id = local.cognito ? aws_cognito_user_pool_client.page[0].id : ""

  # Who checks the tokens: the load balancer, or the app itself.
  balancer_checks = local.has_servers && local.cognito && var.token_check == "load-balancer"

  # The lines about sign-in that each server gets. See user-data.sh.tftpl. Lambda gets its own, in lambda.tf.
  auth_settings = join("\n", (
    !local.cognito ? ["AUTH_MODE=key", "CLASS_KEY=${var.class_key}"] :
    local.balancer_checks ? ["AUTH_MODE=alb"] :
    ["AUTH_MODE=cognito", "COGNITO_ISSUER=${local.issuer}", "COGNITO_CLIENT_ID=${local.client_id}"]
  ))
}

# ---- The list of people who may create links ----

resource "aws_cognito_user_pool" "main" {
  count = local.cognito ? 1 : 0

  name                     = "shortener"
  username_attributes      = ["email"] # people sign in with their email address
  auto_verified_attributes = ["email"]

  # Nobody can add themselves. You invite each person.
  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  password_policy {
    minimum_length                   = 12
    require_lowercase                = true
    require_uppercase                = true
    require_numbers                  = true
    require_symbols                  = false
    temporary_password_validity_days = 7
  }

  # Somebody who forgets the password gets a code by email.
  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }
}

# ---- Cognito's own sign-in page. Your site never sees a password ----

resource "aws_cognito_user_pool_domain" "main" {
  count = local.cognito ? 1 : 0

  user_pool_id = aws_cognito_user_pool.main[0].id

  # This name must be different for everyone in the Region, so part of it is made from your account number.
  domain = "shortener-${substr(sha256(data.aws_caller_identity.me.account_id), 0, 10)}"
}

# ---- Your web page, as a client of Cognito ----

resource "aws_cognito_user_pool_client" "page" {
  count = local.cognito ? 1 : 0

  name         = "shortener-page"
  user_pool_id = aws_cognito_user_pool.main[0].id

  # Everyone can read the code of a web page, so it can't keep a secret. It uses PKCE. See static/app.js.
  generate_secret                      = false
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid"]
  supported_identity_providers         = ["COGNITO"]

  # Cognito sends people back to these addresses only, so nobody can catch a sign-in for another site.
  callback_urls = [local.page]
  logout_urls   = [local.page]

  # How long one sign-in works. Until then, nothing can stop it, not even deleting the person.
  access_token_validity = var.token_minutes
  id_token_validity     = var.token_minutes

  token_validity_units {
    access_token = "minutes"
    id_token     = "minutes"
  }

  # A wrong password and an unknown address give the same answer, so nobody can find out who is on the list.
  prevent_user_existence_errors = "ENABLED"
}

# ---- The check, while the servers are there. API Gateway does the same for Lambda, in lambda.tf.
# It comes before the app, and only on /api/*. Opening a short link needs no sign-in ----

resource "aws_lb_listener_rule" "api" {
  count = local.balancer_checks ? 1 : 0

  listener_arn = aws_lb_listener.https[0].arn
  priority     = 10

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  # 1. Is the token real? The load balancer checks the signature, the issuer and the time by itself.
  action {
    type  = "jwt-validation"
    order = 1

    jwt_validation {
      issuer        = local.issuer
      jwks_endpoint = "${local.issuer}/.well-known/jwks.json" # Cognito's public keys

      # Is it for this site? Without this, a token for another client of the same user pool would work too.
      additional_claim {
        name   = "client_id"
        format = "single-string"
        values = [local.client_id]
      }

      # Is it the right kind? Cognito also gives an "id" token, which says who you are, not what you may do.
      additional_claim {
        name   = "token_use"
        format = "single-string"
        values = ["access"]
      }
    }
  }

  # 2. Only then does the request go to the app.
  action {
    type             = "forward"
    order            = 2
    target_group_arn = aws_lb_target_group.app[0].arn
  }
}

# The load balancer must fetch Cognito's public keys, so it needs a way out to the internet.
# In the network, that is the NAT Gateway. See network.tf.
resource "aws_vpc_security_group_egress_rule" "alb_to_cognito" {
  count = local.balancer_checks ? 1 : 0

  security_group_id = aws_security_group.alb[0].id
  description       = "To fetch the public keys of Cognito"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}
