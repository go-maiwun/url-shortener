#!/bin/bash
# Before lab 4: checks whether your AWS account may use CloudFront. New accounts sometimes may not,
# and AWS Support can need several days to change that. So run this at least a week before class.
#
#   ./deploy/check-cloudfront.sh
#
# It makes one CloudFront distribution that is switched off, and deletes it again. It costs nothing.
set -euo pipefail
export AWS_PAGER=""
aws sts get-caller-identity >/dev/null || { echo "Can't reach AWS. Sign in first, with: aws login"; exit 1; }

# CloudFront's private connection does not work in one of the data centers of us-east-1.
ZONE=$(aws ec2 describe-availability-zones --region us-east-1 --zone-ids use1-az3 --query "AvailabilityZones[0].ZoneName" --output text)
case $ZONE in
  us-east-1a | us-east-1b | us-east-1c) echo "FAIL  Zones: CloudFront can't connect to $ZONE in your account. Tell your instructor." ;;
  *) echo "OK    Zones: CloudFront can connect to the three zones that we use" ;;
esac

SETTINGS=$(cat <<END
{"CallerReference": "check-$(date +%s)", "Comment": "shortener-check", "Enabled": false,
 "Origins": {"Quantity": 1, "Items": [{"Id": "example", "DomainName": "example.com",
   "CustomOriginConfig": {"HTTPPort": 80, "HTTPSPort": 443, "OriginProtocolPolicy": "https-only"}}]},
 "DefaultCacheBehavior": {"TargetOriginId": "example", "ViewerProtocolPolicy": "redirect-to-https",
   "CachePolicyId": "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"}}
END
)
if ! ANSWER=$(aws cloudfront create-distribution --distribution-config "$SETTINGS" --query "[Distribution.Id,ETag]" --output text 2>&1); then
  if [[ $ANSWER == *"must be verified"* ]]; then
    echo "FAIL  CloudFront: AWS must check your account first. Open a support case under"
    echo "      Account and billing, which is free, and copy this message into it:"
  else
    echo "FAIL  CloudFront: AWS refused, for this reason:"
  fi
  echo "      $ANSWER"
  exit 1
fi
read -r ID ETAG <<< "$ANSWER"
echo "OK    CloudFront: your account may use it"
echo "Deleting the test again. This takes a few minutes, so please wait..."
aws cloudfront wait distribution-deployed --id "$ID"
aws cloudfront delete-distribution --id "$ID" --if-match "$ETAG"
echo "Done. Nothing is left."
