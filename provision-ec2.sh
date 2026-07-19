#!/usr/bin/env bash
# Builds the Docker image locally, ships it to the EC2 box over SSH, and
# runs it. No registry needed for a demo-sized app - saves an ECR hop.
# Usage: ./deploy-app.sh <ec2-public-ip> <key-path>

set -euo pipefail

HOST="${1:?Usage: $0 <ec2-public-ip> <key-path>}"
KEY="${2:?Usage: $0 <ec2-public-ip> <key-path>}"
IMAGE_NAME="cloud-deploy-toolkit-app"
REMOTE_USER="ubuntu"

cd "$(dirname "$0")/.."

echo "==> Building image locally"
docker build -t "$IMAGE_NAME:latest" -f docker/Dockerfile .

echo "==> Saving image to tarball"
docker save "$IMAGE_NAME:latest" | gzip > /tmp/${IMAGE_NAME}.tar.gz

echo "==> Copying image to $HOST"
scp -i "$KEY" -o StrictHostKeyChecking=accept-new /tmp/${IMAGE_NAME}.tar.gz "${REMOTE_USER}@${HOST}:/tmp/"

echo "==> Loading + running on remote host"
ssh -i "$KEY" -o StrictHostKeyChecking=accept-new "${REMOTE_USER}@${HOST}" bash -s <<REMOTE
  set -e
  gunzip -c /tmp/${IMAGE_NAME}.tar.gz | sudo docker load
  sudo docker rm -f ${IMAGE_NAME} 2>/dev/null || true
  sudo docker run -d --name ${IMAGE_NAME} --restart unless-stopped -p 80:5000 ${IMAGE_NAME}:latest
  rm -f /tmp/${IMAGE_NAME}.tar.gz
REMOTE

rm -f /tmp/${IMAGE_NAME}.tar.gz

echo "==> Verifying"
sleep 3
curl -fsS "http://${HOST}/health" && echo "Deployed OK - http://${HOST}"
