# New in lab 4: the web page, kept in S3. The app servers no longer send it.

data "aws_caller_identity" "me" {}

# Bucket names must be different for everyone in the world, so this one ends with your account number.
resource "aws_s3_bucket" "page" {
  bucket        = "shortener-page-${data.aws_caller_identity.me.account_id}"
  force_destroy = true # delete it even if there are files in it. They are all in this repository
}

# Private. Nobody can open the files from S3, except CloudFront.
resource "aws_s3_bucket_public_access_block" "page" {
  bucket = aws_s3_bucket.page.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "page" {
  bucket = aws_s3_bucket.page.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OnlyOurCloudFront"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.page.arn}/*"

      # Not just any CloudFront. Only this one.
      Condition = { StringEquals = { "AWS:SourceArn" = aws_cloudfront_distribution.main.arn } }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.page]
}

# ---- The files. When one of them changes in the "static" folder, the next apply uploads it ----

locals {
  static = "${path.module}/../../static"

  page_files = {
    "index.html" = "text/html; charset=utf-8"
    "style.css"  = "text/css; charset=utf-8"
    "app.js"     = "text/javascript; charset=utf-8"
  }
}

resource "aws_s3_object" "page" {
  for_each = local.page_files

  bucket       = aws_s3_bucket.page.id
  key          = "app/${each.key}" # the same as the address: https://YOUR-ADDRESS/app/index.html
  source       = "${local.static}/${each.key}"
  source_hash  = filemd5("${local.static}/${each.key}")
  content_type = each.value
}

# The page's settings. "no-cache" tells CloudFront and browsers to ask again each time,
# so that a changed setting works at once.
resource "aws_s3_object" "config" {
  bucket        = aws_s3_bucket.page.id
  key           = "app/config.json"
  content_type  = "application/json"
  cache_control = "no-cache"

  # Terraform writes this file itself. It holds no secrets, because every visitor can read it.
  content = jsonencode({
    auth          = var.sign_in
    clientId      = local.client_id
    cognitoDomain = local.cognito ? "https://${aws_cognito_user_pool_domain.main[0].domain}.auth.${var.region}.amazoncognito.com" : ""
  })
}
