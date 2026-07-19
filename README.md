# cloud-deploy-toolkit

Small set of Bash + AWS CLI scripts that take a Flask app from zero to
running on an EC2 instance, plus CI configs for both Jenkins and Bitbucket
Pipelines so I could compare the two.

I built this to actually understand what a CI/CD pipeline does under the
hood before trusting a managed one - no Terraform, no CDK, just the AWS CLI
and SSH, so every step is visible and debuggable.

## What it does

1. Generates an SSH keypair and registers it with EC2 (`generate-ssh-keypair.sh`)
2. Creates a locked-down security group - SSH only from your IP, 80/443 open (`setup-security-group.sh`)
3. Creates a versioned, encrypted S3 bucket for build artifacts (`create-s3-bucket.sh`)
4. Provisions a t3.micro Ubuntu box with Docker pre-installed via cloud-init (`provision-ec2.sh`)
5. Builds the app image locally, ships it over SSH (no registry needed at this scale), and runs it (`deploy-app.sh`)
6. Jenkinsfile and bitbucket-pipelines.yml do the same build → smoke-test → deploy flow on every push to `main`

## Stack

Bash, AWS CLI, Docker, Flask, gunicorn, Jenkins, Bitbucket Pipelines

## Repo layout

```
01-cloud-deploy-toolkit/
├── app/                  # the demo Flask app being deployed
├── docker/               # Dockerfile + docker-compose for local dev
├── scripts/              # provisioning + deploy scripts, run in order below
└── ci/                   # Jenkinsfile and bitbucket-pipelines.yml
```

## Running it end to end

```bash
# 1. one-time setup
./scripts/generate-ssh-keypair.sh my-demo-key
./scripts/setup-security-group.sh my-demo-sg vpc-xxxxxxx
./scripts/create-s3-bucket.sh my-artifact-bucket-<unique-suffix>

# 2. spin up the box
./scripts/provision-ec2.sh my-demo-key $(cat .last-sg-id)

# 3. ship the app
./scripts/deploy-app.sh $(cat .last-instance-ip) ~/.ssh/aws-keys/my-demo-key.pem
```

Local dev without touching AWS at all:

```bash
docker compose -f docker/docker-compose.yml up --build
curl http://localhost:5000/health
```

## Notes / things I'd change with more time

- Right now the S3 bucket is created but not actually wired into the deploy
  flow — next step is pushing the image tarball there and pulling from S3
  on the EC2 side instead of scp, so deploys don't depend on my laptop's
  upload speed.
- No ALB / auto-scaling group yet, this is intentionally a single-instance
  setup to keep the AWS bill at basically zero while learning.
- Security group script assumes a default VPC exists — pass your own VPC ID
  if not.

## Why these choices

Skipped Terraform on purpose for this one. Wanted to see exactly what each
`aws ec2` / `aws s3api` call does before hiding it behind a state file.
