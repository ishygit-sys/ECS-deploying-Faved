# Faved on AWS: End-to-End CI/CD Deployment

## Architecture Overview

![Architecture Diagram](./images/ecs-architecture.png)

This project deploys the open-source bookmark manager **Faved** to AWS using a fully automated, containerised, and Infrastructure-as-Code (IaC) approach.

The infrastructure is managed by Terraform and consists of two distinct scopes:

1. **The Bootstrap Scope (`/terraform/bootstrap`)**: Manages the Amazon ECR repository, the GitHub Actions OIDC provider, and the IAM roles. This is kept separate so the CI/CD pipeline never destroys its own permissions or the container registry.
2. **The Application Scope (`/terraform/infra`)**: Manages the networking (VPC, subnets, NAT Gateway, ALB) and compute resources (ECS Fargate, CloudWatch).

**Traffic Flow:**

Users resolve the custom domain via Cloudflare DNS, which points to an internet-facing **Application Load Balancer (ALB)** in the public subnets. The ALB terminates HTTPS using an **ACM Certificate** and forwards HTTP traffic to a **Fargate Task** running securely inside a **private subnet**. The Fargate task pulls its Docker image from **Amazon ECR** via a **NAT Gateway** and ships container logs to **CloudWatch**. 

## App Demo

Here is the application running live over HTTPS on the custom domain.

![Application Demo](./images/faved.png)

## Local Setup

To run the application locally, you need Docker installed on your machine.

1. Clone the repository:
git clone https://github.com/ishygit-sys/ECS-deploying-Faved.git
cd ECS-deploying-Faved

2. Build the multi-stage Docker image:
docker build -t faved-local .

3. Run the container:
docker run -d -p 8080:8080 --name faved faved-local

4. Access the app at `http://localhost:8080`. You can also verify the health endpoint at `http://localhost:8080/health`, which should return `{"status":"ok"}`.

## Project Structure
```text
.
├── app/                  # Faved application source code (PHP + React)
├── Dockerfile            # Multi-stage production build
├── health.php            # Custom health check endpoint
├── terraform/
│   ├── bootstrap/        # ECR, OIDC & IAM roles (Run once)
│   │   ├── main.tf
│   │   └── modules/
│   │       └── ecr/      # ECR repository module
│   └── infra/            # VPC, ALB, ECS, ACM, Cloudflare API
│       ├── main.tf
│       ├── variables.tf
│       └── modules/
│           ├── vpc/
│           ├── alb/
│           ├── ecs/
│           └── acm/
├── .github/workflows/
│   ├── build-and-push.yml
│   ├── terraform-deploy.yml
│   └── terraform-destroy.yml
└── README.md


```

## CI/CD Pipelines

The CI/CD is handled via three GitHub Actions workflows using OIDC for short-lived AWS credentials (no static access keys are stored in GitHub).

**1. Build & Push Pipeline**

Triggered on a push to `main`. It builds the Docker image, tags it with the commit SHA, and runs a **Trivy security scan**. If the scan finds CRITICAL or HIGH vulnerabilities, the pipeline fails and the image is not pushed. If it passes, the image is pushed to Amazon ECR.

![Build Pipeline](./images/build-and-deploy.png)

**2. Terraform Deploy Pipeline**

Triggered after a successful build. It runs `terraform apply` in the `infra` directory, passing the commit SHA as the `image_tag` variable. It deploys the VPC, ALB, and ECS tasks. **It also uses the Cloudflare Provider to automatically update the DNS CNAME record to point to the new ALB's DNS name**, eliminating manual DNS updates. Finally, it runs a `curl` health check to verify the deployment.

![Deploy Pipeline](./images/terraform-apply.png)

**3. Terraform Destroy Pipeline**

A manual workflow (`workflow_dispatch`) that requires typing "DESTROY" to confirm. It safely tears down the application infrastructure without deleting the CI/CD IAM roles or the ECR repository.

![Destroy Pipeline](./images/terraform-destroy.png)

## DNS Configuration (Cloudflare Automation)

This project fully automates DNS management. You do not need to manually create CNAME records in Cloudflare. 

**How it works:**


1. You must have a Cloudflare API Token with `Zone.DNS:Edit` permissions for your domain.
2. In `terraform/infra/variables.tf`, you define your `cloudflare_api_token`, `cloudflare_zone_id`, and `domain_name`.
3. When the Deploy pipeline runs, Terraform provisions the ALB and then uses the Cloudflare API to automatically create/update the CNAME record (`tm.yourdomain.co.uk`) to point to the newly created ALB's DNS name.

*Note: The ALB still handles its own TLS termination using the ACM certificate. Ensure your Cloudflare proxy status for this record is set to "DNS Only" (Grey Cloud) to avoid connection loops.*