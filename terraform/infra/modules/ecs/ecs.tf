resource "aws_efs_file_system" "faved_storage" {
  #checkov:skip=CKV_AWS_184:Using AWS-managed EFS encryption key instead of customer-managed KMS key
  creation_token = "faved-sqlite-storage"
  encrypted      = true

  tags = {
    Name = "faved-storage"
  }
}

resource "aws_efs_mount_target" "faved_mount" {
  file_system_id  = aws_efs_file_system.faved_storage.id
  subnet_id       = var.private_subnet_id
  security_groups = [var.efs_security_id]
}


resource "aws_efs_access_point" "faved_ap" {
  file_system_id = aws_efs_file_system.faved_storage.id

  posix_user {
    gid = 33
    uid = 33
  }

  root_directory {
    path = "/storage"
    creation_info {
      owner_gid   = 33
      owner_uid   = 33
      permissions = "755"
    }
  }
}
# Creatimg Ecs cluster 
resource "aws_ecs_cluster" "cluster" {
  name = "ecs-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

}

# creating IAM role
resource "aws_iam_role" "role" {
  name = "ecs_role"


  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      },
    ]
  })
}

# Attatching policies to the role
resource "aws_iam_role_policy_attachment" "role_attatchment" {
  role       = aws_iam_role.role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}


# Captures and stores container application logs for 7 days for monitoring and debugging
resource "aws_cloudwatch_log_group" "faved" {
  #checkov:skip=CKV_AWS_158:Using default CloudWatch encryption instead of customer-managed KMS key
  #checkov:skip=CKV_AWS_338:7-day log retention is intentional for portfolio cost control
  name              = "/ecs/faved-task"
  retention_in_days = 7
}

# Defines the Fargate container blueprint (0.5 vCPU, 1 GB RAM), ECR image tag, port 8080 mapping, and CloudWatch logging
resource "aws_ecs_task_definition" "service" {
  #checkov:skip=CKV_AWS_336:Apache/PHP writes runtime PID and session files to root filesystem
  family                   = "ecs-service"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.role.arn


  # Attach the EFS file system as a Docker volume
  volume {
    name = "faved-efs-volume"

    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.faved_storage.id
      transit_encryption = "ENABLED"
      authorization_config {
        access_point_id = aws_efs_access_point.faved_ap.id
      }
    }
  }

  container_definitions = jsonencode([
    {
      name      = "my-app-container"
      image     = "${var.repository_url}:${var.image_tag}"
      essential = true

      portMappings = [
        {
          containerPort = 8080
          protocol      = "tcp"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.faved.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "ecs"
        }
      }

      mountPoints = [
        {
          sourceVolume  = "faved-efs-volume"
          containerPath = "/var/www/html/storage"
          readOnly      = false
        }
      ]
    }
  ])
}





# Runs and maintains 1 Fargate container task in the public subnets, registering it with the ALB target group
resource "aws_ecs_service" "service" {
  name                  = "ecs-service"
  cluster               = aws_ecs_cluster.cluster.id
  task_definition       = aws_ecs_task_definition.service.arn
  launch_type           = "FARGATE"
  desired_count         = 1
  wait_for_steady_state = true

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  load_balancer {

    container_name   = "my-app-container"
    container_port   = 8080
    target_group_arn = var.target_group_arn
  }
  network_configuration {
    security_groups  = [var.task-security_id]
    subnets          = [var.private_subnet_id]
    assign_public_ip = false
  }
}

