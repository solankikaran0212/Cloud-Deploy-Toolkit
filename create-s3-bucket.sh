#!/usr/bin/env bash
# Spins up a single t3.micro (free-tier friendly) EC2 instance with Docker
# pre-installed via user-data, ready to receive the app from deploy-app.sh.
# Usage: ./provision-ec2.sh <key-name> <sg-id> [instance-name] [aws-region]

set -euo pipefail

KEY_NAME="${1:?Usage: $0 <key-name> <sg-id> [instance-name] [aws-region]}"
SG_ID="${2:?Usage: $0 <key-name> <sg-id> [instance-name] [aws-region]}"
NAME="${3:-cloud-deploy-toolkit-demo}"
REGION="${4:-ap-south-1}"

AMI_ID=$(aws ec2 describe-images \
  --owners 099720109477 \
  --filters "Name=name,Values=ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*" \
            "Name=state,Values=available" \
  --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
  --region "$REGION" --output text)

USER_DATA=$(cat <<'CLOUDINIT'
#!/bin/bash
apt-get update -y
apt-get install -y docker.io
systemctl enable --now docker
usermod -aG docker ubuntu
CLOUDINIT
)

INSTANCE_ID=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --key-name "$KEY_NAME" \
  --security-group-ids "$SG_ID" \
  --user-data "$USER_DATA" \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME}]" \
  --region "$REGION" \
  --query 'Instances[0].InstanceId' --output text)

echo "Launched $INSTANCE_ID, waiting for it to reach 'running'..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID" --region "$REGION"

PUBLIC_IP=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --region "$REGION" --output text)

echo "Instance $INSTANCE_ID is up at $PUBLIC_IP"
echo "$INSTANCE_ID" > .last-instance-id
echo "$PUBLIC_IP" > .last-instance-ip
echo "Give the user-data script ~60s to finish installing Docker before deploying."
