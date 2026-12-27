#!/bin/bash
# Lab 2a: checks the network you built by hand and names anything that is wrong.
# Run it in AWS CloudShell. It only reads your settings and never changes them.
#
#   ./deploy/check-network.sh
set -uo pipefail
export AWS_DEFAULT_REGION=${AWS_REGION_TO_CHECK:-us-east-1} AWS_PAGER=""
FAILED=0
ok()   { echo "  OK    $*"; }
bad()  { echo "  FAIL  $1"; echo "        $2"; FAILED=$((FAILED + 1)); }
# Ask AWS a question. An empty answer comes back as nothing, not as "None".
ask()  { aws ec2 "$@" --output text | sed 's/^None$//'; }

finish() {
  echo
  if [[ $FAILED -eq 0 ]]; then echo "Your network is correct."; exit 0; fi
  echo "$FAILED thing(s) to fix. Correct the lines marked FAIL, then run this again."; exit 1
}

aws sts get-caller-identity >/dev/null || { echo "Can't reach AWS. Run this in CloudShell, signed in to your account."; exit 1; }

echo "VPC"
VPC=$(ask describe-vpcs --filters Name=tag:Name,Values=shortener-vpc --query 'Vpcs[].VpcId')
case $(wc -w <<< "$VPC") in
  0) bad "No VPC is named shortener-vpc in $AWS_DEFAULT_REGION" "Check the region and the VPC's Name tag."; finish ;;
  1) ok "shortener-vpc is $VPC" ;;
  *) bad "More than one VPC is named shortener-vpc" "Delete or rename the ones you don't need: $VPC"; finish ;;
esac
IN_VPC="Name=vpc-id,Values=$VPC"
RANGE=$(ask describe-vpcs --vpc-ids "$VPC" --query 'Vpcs[0].CidrBlock')
if [[ $RANGE == 10.0.0.0/16 ]]; then ok "Address range is 10.0.0.0/16"
else bad "Address range is $RANGE, not 10.0.0.0/16" "This can't be changed. Delete the VPC and create it again."; finish; fi
HOSTNAMES=$(ask describe-vpc-attribute --vpc-id "$VPC" --attribute enableDnsHostnames --query EnableDnsHostnames.Value)
if [[ $HOSTNAMES == True ]]; then ok "DNS hostnames are on"
else bad "DNS hostnames are off" "Select the VPC, then Actions, Edit VPC settings, Enable DNS hostnames."; fi
IGW=$(ask describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC" --query 'InternetGateways[0].InternetGatewayId')
if [[ -n $IGW ]]; then ok "Internet gateway $IGW is attached"
else bad "No internet gateway is attached" "Create one, then Actions, Attach to VPC."; fi

echo "Subnets and routes"
MAIN=$(ask describe-route-tables --filters "$IN_VPC" Name=association.main,Values=true --query 'RouteTables[0].RouteTableId')
check_subnet() {  # layer, zone letter, address range
  local name="shortener-$1-$2" id zone table route
  id=$(ask describe-subnets --filters "$IN_VPC" "Name=cidr-block,Values=$3" --query 'Subnets[0].SubnetId')
  if [[ -z $id ]]; then bad "$name: no subnet has the range $3" "Create it in zone ${AWS_DEFAULT_REGION}$2."; return; fi
  zone=$(ask describe-subnets --subnet-ids "$id" --query 'Subnets[0].AvailabilityZone')
  if [[ $zone != "${AWS_DEFAULT_REGION}$2" ]]; then
    bad "$name ($3) is in zone $zone, not ${AWS_DEFAULT_REGION}$2" "A subnet can't be moved. Delete it and create it again."; return; fi
  table=$(ask describe-route-tables --filters "Name=association.subnet-id,Values=$id" --query 'RouteTables[0].RouteTableId')
  if [[ -z $table ]]; then
    bad "$name has no route table of its own" "Open the $1 route table, then Subnet associations, and add it."; table=$MAIN; [[ $1 == public ]] && return; fi
  # Where does internet traffic go? igw-... , nat-... , or nothing.
  route=$(ask describe-route-tables --route-table-ids "$table" \
    --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].[GatewayId, NatGatewayId]" | tr '\t' '\n' | grep -vx None | head -1)
  case $1 in
    public) if [[ $route == igw-* ]]; then ok "$name goes to the internet gateway"
            else bad "$name has no route to the internet gateway" "In the public route table, add 0.0.0.0/0 to the internet gateway."; fi ;;
    app)    if [[ $route == igw-* ]]; then bad "$name is public" "It must not use a route table with an internet gateway."
            elif [[ $route == nat-* ]]; then ok "$name is private, with a way out through NAT"
            else ok "$name is private, with no way out yet"; fi ;;
    data)   if [[ -n $route ]]; then bad "$name has a route to the internet ($route)" "The data route table must have only the local route."
            else ok "$name is private, with no way out"; fi ;;
  esac
}
i=0; for zone in a b c; do check_subnet public $zone "10.0.$i.0/24"; i=$((i + 1)); done
i=10; for zone in a b c; do check_subnet app $zone "10.0.$i.0/24"; i=$((i + 1)); done
i=20; for zone in a b c; do check_subnet data $zone "10.0.$i.0/24"; i=$((i + 1)); done

echo "Security groups"
group_id() { ask describe-security-groups --filters "$IN_VPC" "Name=group-name,Values=$1" --query 'SecurityGroups[0].GroupId'; }
# Lists the inbound rules as "protocol-from-to-source", one per line.
rules() {
  # shellcheck disable=SC2016  # the backquotes belong to the AWS query language
  ask describe-security-groups --group-ids "$1" --query \
    'SecurityGroups[0].IpPermissions[].[IpProtocol, to_string(FromPort), to_string(ToPort), join(`,`, [IpRanges[].CidrIp, Ipv6Ranges[].CidrIpv6, UserIdGroupPairs[].GroupId, PrefixListIds[].PrefixListId][])]' |
    awk '{n = split($4, s, ","); for (i = 1; i <= n; i++) print $1 "-" $2 "-" $3 "-" s[i]}' | sort
}
check_group() {  # name, what it should say, expected rules...
  local name=$1 says=$2 id found wanted; shift 2
  id=$(group_id "$name")
  if [[ -z $id ]]; then bad "$name does not exist in this VPC" "Create it, and make sure you choose shortener-vpc."; return; fi
  found=$(rules "$id"); wanted=$(printf '%s\n' "$@" | sort)
  if [[ $found == "$wanted" ]]; then ok "$name accepts $says"
  else bad "$name should accept only $says" "It accepts: $(tr '\n' ' ' <<< "${found:-nothing}")"; fi
}
ALB=$(group_id shortener-alb); APP=$(group_id shortener-app)
check_group shortener-alb "ports 80 and 443 from anywhere" tcp-80-80-0.0.0.0/0 tcp-443-443-0.0.0.0/0
check_group shortener-app "port 8000 from shortener-alb" "tcp-8000-8000-${ALB:-missing}"
check_group shortener-db "port 5432 from shortener-app" "tcp-5432-5432-${APP:-missing}"
finish
