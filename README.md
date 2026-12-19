# Faved | Amazon ECS Fargate, CI/CD & DevSecOps

[![AWS](https://img.shields.io/badge/AWS-232F3E?style=for-the-badge)](#architecture)
[![Terraform](https://img.shields.io/badge/Terraform-232F3E?style=for-the-badge&logo=terraform&logoColor=white)](#infrastructure-as-code)
[![Docker](https://img.shields.io/badge/Docker-232F3E?style=for-the-badge&logo=docker&logoColor=white)](#cicd-and-gitops)
[![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-232F3E?style=for-the-badge&logo=githubactions&logoColor=white)](#cicd-and-gitops)
[![AWS ECS](https://img.shields.io/badge/AWS_ECS-232F3E?style=for-the-badge&logo=amazonecs&logoColor=white)](#architecture)
[![Trivy](https://img.shields.io/badge/Trivy-232F3E?style=for-the-badge&logo=aquasec&logoColor=white)](#security)
[![Cosign](https://img.shields.io/badge/Cosign-232F3E?style=for-the-badge&logo=sigstore&logoColor=white)](#security)

Faved is an open-source bookmark manager deployed to AWS using a fully automated, containerised, and Infrastructure-as-Code (IaC) approach. This project demonstrates a complete DevOps lifecycle on AWS: serverless container orchestration with ECS Fargate, automated DNS/TLS management, strict DevSecOps gates, and immutable image promotion.

**Live Demo:** [https://tm.ishaaqia.co.uk](https://tm.ishaaqia.co.uk)

## Engineering highlights

- Provisioned AWS infrastructure in two Terraform stages (bootstrap and application) with versioned S3 state and native S3 lock files.
- Deployed the Faved container to **Amazon ECS Fargate** inside private subnets, fronted by an internet-facing Application Load Balancer (ALB).
- Automatically handled TLS certificate issuance (ACM + Cloudflare DNS validation) and DNS CNAME updates via the Cloudflare Terraform provider.
- Implemented a strict CI/CD pipeline with Trivy filesystem/image scanning and keyless Cosign image signing using GitHub OIDC.
- Persisted the application's SQLite database and storage using an encrypted Amazon EFS volume mounted into the Fargate task.
- Shipped application logs to CloudWatch and enforced least-privilege IAM roles for both the ECS tasks and the GitHub Actions pipeline.

## Architecture

![Faved ECS Architecture](./images/ecs-architecture.png)

The VPC spans two Availability Zones in London (`eu-west-2`). The Application Load Balancer sits in the public subnets, while the Fargate task runs securely inside a private subnet. Traffic flows from Cloudflare DNS → ALB (HTTPS termination via ACM) → Fargate task (HTTP 8080). Outbound traffic from the Fargate task (to pull images from ECR, send logs to CloudWatch) routes through a NAT Gateway.

The Fargate task pulls its Docker image from Amazon ECR and mounts an encrypted EFS volume at `/var/www/html/storage` so the SQLite database survives container restarts.

## Contents

[Engineering highlights](#engineering-highlights) · [Architecture](#architecture) · [Application overview](#application-overview) · [Technology stack](#technology-stack)

[Infrastructure as Code](#infrastructure-as-code) · [CI/CD and GitOps](#cicd-and-gitops) · [Security](#security) · [Observability](#observability) · [Engineering challenges](#engineering-challenges-and-solutions)

[Running locally](#running-locally) · [Deployment guide](#deployment-guide) · [Repository structure](#repository-structure) · [Design decisions and limitations](#design-decisions-and-limitations) · [Author](#author)

## Application overview

Faved is a self-hosted bookmark manager. You create an account, add bookmarks, organise them with tags, and search your library. The application state (users, bookmarks, tags) is stored in a SQLite database inside `/var/www/html/storage`.

## Application showcase

![Faved application running live over HTTPS](./images/faved.png)

<details>
<summary>Additional application views</summary>

![Faved dashboard](./images/faved-dashboard.png)

</details>

## Technology stack

| Technology | Role |
| --- | --- |
| Terraform, S3 | Modular AWS provisioning, versioned remote state and native S3 lock files |
| VPC, Subnets, IGW, NAT Gateway | Networking, public/private separation and outbound internet access |
| ECS Fargate, ALB, EFS | Serverless container compute, HTTPS load balancing and persistent storage |
| ACM, Cloudflare DNS | Automated TLS certificate issuance and DNS CNAME management |
| GitHub Actions, Docker, ECR | CI, image builds, vulnerability scanning and registry |
| Trivy, Checkov, Cosign | Filesystem/image scans, IaC scanning and keyless image signing |
| CloudWatch Logs | Centralised container log collection |

## Infrastructure as Code

I split the Terraform into two deployment roots with separate S3 state keys and native S3 lock files. This separation means the CI/CD pipeline cannot destroy its own permissions or the ECR registry.

- **Bootstrap scope (`terraform/bootstrap`)**: Creates the ECR repository, the GitHub Actions OIDC provider, the `github-actions-deploy` IAM role, and the least-privilege IAM policy that allows the pipeline to create/destroy VPC, ALB, ECS, ACM, EFS and CloudWatch resources.
- **Application scope (`terraform/infra`)**: Creates the VPC (public and private subnets across two AZs, Internet Gateway, NAT Gateway), security groups, ACM certificate (with Cloudflare DNS validation), ALB (HTTP→HTTPS redirect), EFS file system and access point, ECS cluster/task definition/service, and the Cloudflare DNS CNAME record pointing `tm.ishaaqia.co.uk` to the ALB.

## CI/CD and GitOps

- **Pipeline 1 (Terraform Deploy)** is triggered by a successful `build and push image` workflow. It runs `terraform init`, `terraform plan` (passing the image tag as `TF_VAR_image_tag`), and `terraform apply`. After apply it runs a `curl` health check against `https://tm.ishaaqia.co.uk/health`. It also uses the Cloudflare provider to automatically update the DNS CNAME record.
- **Pipeline 2 (Build & Push)** is triggered on pushes to `main` affecting `app/**` or the Dockerfile. It runs a Trivy filesystem scan, builds the Docker image, runs a Trivy image scan (CRITICAL/HIGH fail), pushes to ECR, captures the image digest, and signs the digest using keyless Cosign (GitHub OIDC).
- **Pipeline 3 (Security Scan)** runs Checkov against `terraform/` on pushes to `main` or pull requests.
- **Pipeline 4 (Destroy)** is a manual `workflow_dispatch` requiring typed confirmation. It destroys the application infrastructure but not the bootstrap resources (ECR, IAM roles).

### Pipeline Screenshots

![All pipelines working](./images/pipelines.png)

## Security

- **OIDC federation**: GitHub Actions assumes the `github-actions-deploy` IAM role via OIDC; no static AWS access keys exist in the repository or GitHub secrets.
- **Least privilege**: The deploy role's IAM policy is scoped to only the actions required for the pipeline (VPC/ALB/ECS/ACM/EFS/CloudWatch/S3 state). Checkov suppressions are inline with stated reasons.
- **Image scanning**: Trivy scans both the filesystem (before build) and the built image (before push). The pipeline fails on CRITICAL or HIGH findings.
- **Supply chain**: Images are signed by digest with Cosign using keyless OIDC signing. The digest is pinned for deployment rather than a mutable tag.
- **Persistent storage**: The EFS file system is encrypted at rest, and the mount target only allows NFS traffic from the ECS task security group.
- **Network isolation**: The Fargate task runs in private subnets with `assign_public_ip = false`. It reaches the internet only via the NAT Gateway.

## Observability

ECS container logs are shipped to CloudWatch Logs under `/ecs/faved-task` with a 7-day retention policy. Container Insights is enabled on the ECS cluster.

![CloudWatch logs](./images/cloudwatch.png)

## Engineering challenges and solutions

| Problem | Diagnosis and resolution |
| --- | --- |
| ECS task could not persist SQLite data between restarts | Added an Amazon EFS file system, access point, and mount target in the private subnet, then mounted it at `/var/www/html/storage` in the task definition. EFS security group allows NFS from the ECS task SG only. |
| ACM certificate stayed in `PENDING_VALIDATION` | Added Cloudflare DNS validation records via Terraform (`cloudflare_record.acm_validation`) and used `aws_acm_certificate_validation` to block until issued. |
| Cloudflare proxy broke HTTPS to the ALB | Set `proxied = false` on the CNAME record so Cloudflare returns the ALB DNS name directly (DNS-only / grey cloud), allowing ACM termination to work. |
| Terraform destroy tried to delete bootstrap resources | Split Terraform into `bootstrap` and `infra` roots with separate state keys; the destroy workflow targets `terraform/infra` only. |
| Docker build failed on CI due to missing dev dependencies | Added `npm ci --include=dev` in the frontend stage and ensured `NODE_ENV` did not strip TypeScript/Vite. |

## Running locally

To run the application locally, you need Docker installed on your machine.

1. Clone the repository:

    git clone https://github.com/ishygit-sys/ecs-deploying-faved.git
    cd ecs-deploying-faved

2. Build the multi-stage Docker image:

    docker build -t faved-local .

3. Run the container:

    docker run -d -p 8080:8080 --name faved faved-local

4. Access the app at `http://localhost:8080`. You can also verify the health endpoint at `http://localhost:8080/health`, which should return `{"status":"ok"}`.

## Deployment guide

The deployment guide covers AWS and GitHub bootstrap, the staged Terraform workflows, ECR authentication, verification and teardown.

1. **Bootstrap** (run once): `cd terraform/bootstrap && terraform init && terraform apply`
2. **Configure GitHub secrets**: `AWS_ROLE_ARN`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ZONE_ID`
3. **Deploy**: push to `main` or run `build and push image`, which triggers `Deploy with ECS`.
4. **Verify**: `curl https://tm.ishaaqia.co.uk/health`
5. **Teardown**: run the `Terraform Destroy` workflow with `DESTROY` confirmation.

## Repository structure

    .github/
      workflows/
        build-and-push.yaml        # Build, scan, sign, push to ECR
        security-scan.yaml         # Checkov IaC scan
        terraform-deploy.yaml      # Terraform apply + healthcheck
        terraform-destroy.yaml     # Manual destroy workflow
    app/                           # Faved application source code (PHP + React)
    terraform/
      bootstrap/                   # ECR, OIDC provider, IAM roles (run once)
        modules/ecr/
      infra/                       # VPC, ALB, ECS, ACM, EFS, Cloudflare DNS
        modules/
          acm/
          alb/
          dns/
          ecs/
          security_groups/
          vpc/
    Dockerfile                     # Multi-stage production build
    health.php                     # Custom health check endpoint
    .checkov.yaml                  # Checkov configuration

## Design decisions and limitations

- **Fargate over EC2**: Serverless container compute removes the need to manage worker nodes, at the cost of slightly higher per-task cost and less control over the host.
- **EFS for persistence**: SQLite requires a shared file system. EFS is the simplest durable option for Fargate; `ReadWriteMany` access allows future scaling beyond a single task.
- **Single AZ private subnet**: The private subnet only exists in one AZ for cost control in this dev/demo setup. Production would use one private subnet per AZ and place the ALB across all public subnets.
- **Cloudflare DNS-only**: The Cloudflare proxy is disabled because ACM terminates TLS at the ALB; enabling the proxy would break certificate validation and add a second TLS layer.
- **Ephemeral logging**: CloudWatch logs have a 7-day retention policy to keep costs low; production would retain longer or ship to S3.

## Author

Ishaaq Ahmed