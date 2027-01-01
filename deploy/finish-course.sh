#!/bin/bash
# The very last step of the course: deletes what you kept in AWS during the whole course.
#
#   ./deploy/finish-course.sh
#
# It deletes the app images in ECR, the bucket with Terraform's notes, and the server images from
# lab 1 with their snapshots. THERE IS NO WAY BACK. It shows you the list first, and asks.
# Never run it between two labs, because every lab needs these things.
#
# Do these two things before it, in this order:
#   1. Destroy the lab, with "Terraform run" on GitHub.
#   2. Destroy the three GitHub roles, in the folder terraform/pipeline on your computer.
# Both need the notes in the bucket. So the bucket goes last, and this script checks that first.
#
# It does not touch your hosted zone, because your domain may be in use for other things.
# Run it in CloudShell.
set -euo pipefail
export AWS_PAGER="" AWS_DEFAULT_REGION=us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text) ||
  { echo "Can't reach AWS. Sign in first, with: aws login"; exit 1; }
BUCKET=shortener-tfstate-$ACCOUNT

# 1. Is anything still there that Terraform must delete first?
VPC=$(aws ec2 describe-vpcs --filters Name=tag:Name,Values=shortener-vpc --query "Vpcs[].VpcId" --output text)
ROLES=$(aws iam list-roles --query "Roles[?starts_with(RoleName,'shortener-github')].RoleName" --output text)
TABLES=$(aws dynamodb list-tables --query "TableNames[?starts_with(@,'links')]" --output text)
if [ -n "$VPC$TABLES" ]; then
  echo "STOP. Your lab is still in AWS: $VPC $TABLES"
  echo "Destroy it first, with Terraform run on GitHub. If it says links-restored, delete that table"
  echo "in the DynamoDB console. Nothing was deleted."; exit 1
fi
if [ -n "$ROLES" ]; then
  echo "STOP. The GitHub roles are still there: $ROLES"
  echo "Destroy them first, in terraform/pipeline on your computer. Nothing was deleted."; exit 1
fi

# 2. Show what will be deleted, and ask.
IMAGES=$(aws ec2 describe-images --owners self --query "Images[?starts_with(Name,'shortener')].[ImageId,Name]" --output text)
REPO=$(aws ecr describe-repositories --query "repositories[?repositoryName=='url-shortener'].repositoryName" --output text)
HAS_BUCKET=$(aws s3api list-buckets --query "Buckets[?Name=='$BUCKET'].Name" --output text)
if [ -z "$IMAGES$REPO$HAS_BUCKET" ]; then echo "Nothing left to delete. You are finished."; exit 0; fi

echo "This will be deleted for good:"
if [ -n "$REPO" ]; then echo "  ECR repository     $REPO, with every version of the app"; fi
if [ -n "$HAS_BUCKET" ]; then echo "  State bucket       $BUCKET, with every old version"; fi
if [ -n "$IMAGES" ]; then echo "$IMAGES" | sed 's/^/  Server image       /; s/$/, with its snapshot/'; fi
read -rp "Type delete to go on: " ANSWER
if [ "$ANSWER" != delete ]; then echo "Nothing was deleted."; exit 1; fi

# 3. Delete.
if [ -n "$REPO" ]; then
  echo "==> App images"
  aws ecr delete-repository --repository-name "$REPO" --force >/dev/null
fi
if [ -n "$IMAGES" ]; then
  echo "==> Server images"
  while read -r ID _; do
    aws ec2 deregister-image --image-id "$ID" --delete-associated-snapshots >/dev/null
  done <<<"$IMAGES"
fi
if [ -n "$HAS_BUCKET" ]; then
  echo "==> State bucket. This takes a few minutes, because it holds many old versions"
  # The bucket keeps old versions, so "empty" means: delete every version of every file.
  for KIND in Versions DeleteMarkers; do
    aws s3api list-object-versions --bucket "$BUCKET" --query "${KIND}[].[Key,VersionId]" --output text |
      while read -r KEY VERSION; do
        if [ "$KEY" != None ]; then
          aws s3api delete-object --bucket "$BUCKET" --key "$KEY" --version-id "$VERSION" >/dev/null
        fi
      done
  done
  aws s3api delete-bucket --bucket "$BUCKET"
fi
echo; echo "Done. Now look one last time, with: ./deploy/check-cleanup.sh --all"
