#!/usr/bin/env bash
# Creates an S3 bucket for build artifacts / static assets with
# versioning + default encryption turned on (not an afterthought).
# Usage: ./create-s3-bucket.sh <bucket-name> [aws-region]

set -euo pipefail

BUCKET="${1:?Usage: $0 <bucket-name> [aws-region]}"
REGION="${2:-ap-south-1}"

if [ "$REGION" == "us-east-1" ]; then
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
else
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
    --create-bucket-configuration LocationConstraint="$REGION"
fi

aws s3api put-bucket-versioning --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration '{
    "Rules": [{"ApplyServerSideEncryptionByDefault": {"SSEAlgorithm": "AES256"}}]
  }'

aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

echo "Bucket $BUCKET ready in $REGION (versioned, encrypted, private)."
