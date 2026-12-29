#!/bin/bash
# Lab 2d: makes the private S3 bucket that holds Terraform's state. Run it once, on your own computer.
# You need the AWS CLI, signed in. On Windows, use Git Bash. Running it again is safe.
#
#   ./deploy/create-state-bucket.sh
set -euo pipefail
export AWS_PAGER=""
REGION=us-east-1
TERRAFORM=$(cd "$(dirname "$0")/../terraform" && pwd)

# "tr" removes an invisible character that the AWS CLI adds on Windows.
ACCOUNT=$(aws sts get-caller-identity --query Account --output text | tr -d '\r') ||
  { echo "Can't reach AWS. Sign in first, with: aws login"; exit 1; }
BUCKET=shortener-tfstate-$ACCOUNT   # bucket names must be unique in the whole world

if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then echo "==> The bucket already exists"
else
  echo "==> Creating the bucket"
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
fi

echo "==> Keeping old versions, so that you can go back after a mistake"
aws s3api put-bucket-versioning --bucket "$BUCKET" --region "$REGION" \
  --versioning-configuration Status=Enabled
echo "==> Blocking all public access"
aws s3api put-public-access-block --bucket "$BUCKET" --region "$REGION" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
echo "==> Accepting encrypted connections only"
aws s3api put-bucket-policy --bucket "$BUCKET" --region "$REGION" --policy "{
  \"Version\": \"2012-10-17\",
  \"Statement\": [{
    \"Sid\": \"OnlyHttps\", \"Effect\": \"Deny\", \"Principal\": \"*\", \"Action\": \"s3:*\",
    \"Resource\": [\"arn:aws:s3:::$BUCKET\", \"arn:aws:s3:::$BUCKET/*\"],
    \"Condition\": {\"Bool\": {\"aws:SecureTransport\": \"false\"}}
  }]
}"

echo "bucket = \"$BUCKET\"" > "$TERRAFORM/backend.hcl"
echo; echo "Done. S3 encrypts everything in the bucket by itself."
echo "The bucket name is saved in terraform/backend.hcl. Every lab uses it."
