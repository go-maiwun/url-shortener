#!/bin/bash
# Lab 2 onward: builds the app image and stores it in your Amazon ECR repository.
# Run it on the temporary build server, which needs Docker and permission to push to ECR.
# Create the repository in the ECR console first.
#
#   sudo ./deploy/push-image.sh [REPOSITORY-NAME] [TAG]
set -euo pipefail
REPOSITORY=${1:-url-shortener}; TAG=${2:-latest}
REGION=${AWS_REGION:-us-east-1}
cd "$(dirname "$0")/.."

ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REGISTRY=$ACCOUNT.dkr.ecr.$REGION.amazonaws.com
IMAGE=$REGISTRY/$REPOSITORY:$TAG

echo "==> Signing in to ECR"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"
echo "==> Building"
# Docker likes to add a note about how it made the image. Lambda (lab 6) refuses such images, so: no note.
export BUILDX_NO_DEFAULT_ATTESTATIONS=1
docker build -q -t "$IMAGE" .
echo "==> Pushing"
docker push -q "$IMAGE"
echo; echo "Done. Your image is: $IMAGE"
