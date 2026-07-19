#!/usr/bin/env bash
# Generates a local SSH keypair and registers it as an AWS EC2 key pair.
# Usage: ./generate-ssh-keypair.sh <key-name> [aws-region]

set -euo pipefail

KEY_NAME="${1:?Usage: $0 <key-name> [aws-region]}"
REGION="${2:-ap-south-1}"
KEY_DIR="$HOME/.ssh/aws-keys"

mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR"

if [ -f "$KEY_DIR/${KEY_NAME}.pem" ]; then
  echo "Key $KEY_NAME already exists locally at $KEY_DIR/${KEY_NAME}.pem, skipping generation."
else
  ssh-keygen -t ed25519 -f "$KEY_DIR/${KEY_NAME}" -N "" -C "${KEY_NAME}@cloud-deploy-toolkit"
  mv "$KEY_DIR/${KEY_NAME}" "$KEY_DIR/${KEY_NAME}.pem"
  chmod 400 "$KEY_DIR/${KEY_NAME}.pem"
fi

# Import the public half into AWS if it isn't already there
if aws ec2 describe-key-pairs --key-names "$KEY_NAME" --region "$REGION" >/dev/null 2>&1; then
  echo "Key pair $KEY_NAME already registered in AWS ($REGION)."
else
  aws ec2 import-key-pair \
    --key-name "$KEY_NAME" \
    --public-key-material "fileb://${KEY_DIR}/${KEY_NAME}.pub" \
    --region "$REGION"
  echo "Registered $KEY_NAME with AWS EC2 in $REGION."
fi

echo "Private key: $KEY_DIR/${KEY_NAME}.pem  (keep this out of git, it's already in .gitignore)"
