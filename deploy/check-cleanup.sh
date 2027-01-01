#!/bin/bash
# Lists anything left from labs 2 to 5. Run it after "terraform destroy", or after deleting things by hand.
# It only looks and never changes anything. The hosted zone, the ECR repository and the state bucket
# are kept on purpose, so it does not mention them.
#
#   ./deploy/check-cleanup.sh
set -uo pipefail
export AWS_PAGER=""
aws sts get-caller-identity >/dev/null || { echo "Can't reach AWS. Sign in first, with: aws login"; exit 1; }

# shellcheck disable=SC2086  # no quotes around the last $out, so that a long answer stays on one line
look() {
  local name=$1 out; shift
  if ! out=$(aws "$@" --region us-east-1 --output text 2>&1); then echo "ERROR  $name: could not check. $out"
  elif [ -n "$out" ] && [ "$out" != None ]; then echo "LEFT   $name:" $out
  else echo "gone   $name"; fi
}

look "Servers" ec2 describe-instances --filters "Name=tag:Name,Values=shortener-*,test-*" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].[InstanceId,Tags[?Key=='Name']|[0].Value]"
look "Unused disks" ec2 describe-volumes --filters "Name=status,Values=available" --query "Volumes[].VolumeId"
look "Auto Scaling groups" autoscaling describe-auto-scaling-groups --query "AutoScalingGroups[?starts_with(AutoScalingGroupName,'shortener')].AutoScalingGroupName"
look "Launch templates" ec2 describe-launch-templates --query "LaunchTemplates[?starts_with(LaunchTemplateName,'shortener')].LaunchTemplateName"
look "Load balancers" elbv2 describe-load-balancers --query "LoadBalancers[?starts_with(LoadBalancerName,'shortener')].LoadBalancerName"
look "Target groups" elbv2 describe-target-groups --query "TargetGroups[?starts_with(TargetGroupName,'shortener')].TargetGroupName"
look "Certificates" acm list-certificates --query "CertificateSummaryList[].DomainName"
look "NAT gateways" ec2 describe-nat-gateways --filter "Name=state,Values=pending,available,deleting" --query "NatGateways[].NatGatewayId"
look "Elastic IPs" ec2 describe-addresses --query "Addresses[].PublicIp"
look "Databases" rds describe-db-instances --query "DBInstances[?starts_with(DBInstanceIdentifier,'shortener')].[DBInstanceIdentifier,DBInstanceStatus]"
look "Database snapshots" rds describe-db-snapshots --query "DBSnapshots[?starts_with(DBInstanceIdentifier,'shortener')].DBSnapshotIdentifier"
look "Aurora clusters" rds describe-db-clusters --query "DBClusters[?starts_with(DBClusterIdentifier,'shortener')].[DBClusterIdentifier,Status]"
look "Aurora snapshots" rds describe-db-cluster-snapshots --query "DBClusterSnapshots[?starts_with(DBClusterIdentifier,'shortener')].DBClusterSnapshotIdentifier"
look "Kept Aurora backups" rds describe-db-cluster-automated-backups --query "DBClusterAutomatedBackups[?starts_with(DBClusterIdentifier,'shortener')].DBClusterIdentifier"
look "Kept database backups" rds describe-db-instance-automated-backups --query "DBInstanceAutomatedBackups[?starts_with(DBInstanceIdentifier,'shortener')].DBInstanceIdentifier"
look "Database subnet groups" rds describe-db-subnet-groups --query "DBSubnetGroups[?starts_with(DBSubnetGroupName,'shortener')].DBSubnetGroupName"
look "Database secrets" secretsmanager list-secrets --query "SecretList[?starts_with(Name,'rds')].Name"
look "DynamoDB tables" dynamodb list-tables --query "TableNames[?starts_with(@,'links')]"
look "Private routes to AWS services" ec2 describe-vpc-endpoints --filters "Name=tag:Name,Values=shortener-*" --query "VpcEndpoints[].VpcEndpointId"
look "Caches" elasticache describe-replication-groups --query "ReplicationGroups[?starts_with(ReplicationGroupId,'shortener')].[ReplicationGroupId,Status]"
look "Cache subnet groups" elasticache describe-cache-subnet-groups --query "CacheSubnetGroups[?starts_with(CacheSubnetGroupName,'shortener')].CacheSubnetGroupName"
look "CloudFront" cloudfront list-distributions --query "DistributionList.Items[?starts_with(Comment,'shortener')].[Id,Status]"
look "CloudFront private connections" cloudfront list-vpc-origins --query "VpcOriginList.Items[?starts_with(Name,'shortener')].[Name,Status]"
look "CloudFront S3 permissions" cloudfront list-origin-access-controls --query "OriginAccessControlList.Items[?starts_with(Name,'shortener')].Name"
look "WAF" wafv2 list-web-acls --scope CLOUDFRONT --query "WebACLs[?starts_with(Name,'shortener')].Name"
look "Cognito" cognito-idp list-user-pools --max-results 60 --query "UserPools[?Name=='shortener'].Id"
look "Web page bucket" s3api list-buckets --query "Buckets[?starts_with(Name,'shortener-page')].Name"
look "Alarms" cloudwatch describe-alarms --alarm-name-prefix shortener --query "MetricAlarms[].AlarmName"
look "SNS topics" sns list-topics --query "Topics[?contains(TopicArn,':shortener')].TopicArn"
look "Log groups" logs describe-log-groups --log-group-name-prefix shortener --query "logGroups[].logGroupName"
look "IAM roles" iam list-roles --query "Roles[?starts_with(RoleName,'shortener')].RoleName"
look "VPC" ec2 describe-vpcs --filters "Name=tag:Name,Values=shortener-vpc" --query "Vpcs[].VpcId"
