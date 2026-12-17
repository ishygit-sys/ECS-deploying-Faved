resource "aws_security_group" "alb" {
  #checkov:skip=CKV2_AWS_5:Security group is attached to ALB in parent module via module output
  name        = "alb"
  description = "allow inbound traffic on port 80/443 and send traffic to service"
  vpc_id      = var.vpc_id

  tags = {
    Name = "alb"
  }
}

resource "aws_security_group" "ecs_task" {
  #checkov:skip=CKV2_AWS_5:Security group is attached to ECS service in parent module via module output
  name        = "ecs_task"
  description = "receive traffic from alb and outbound to internet"
  vpc_id      = var.vpc_id

  tags = {
    Name = "ecs_task"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ingress_alb" {
  description       = "Allow inbound HTTPS traffic from the internet to ALB"
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  ip_protocol       = "tcp"
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "allow_port_80" {
  #checkov:skip=CKV_AWS_260:Port 80 is strictly used for HTTP-to-HTTPS 301 redirect
  description       = "Allow inbound HTTP traffic on port 80 for redirect to HTTPS"
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  ip_protocol       = "tcp"
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "send_service" {
  description                  = "Allow outbound traffic from ALB to ECS tasks on port 8080"
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.ecs_task.id
  from_port                    = 8080
  ip_protocol                  = "tcp"
  to_port                      = 8080
}

resource "aws_vpc_security_group_ingress_rule" "ingress_task" {
  description                  = "Allow inbound traffic from ALB on port 8080"
  security_group_id            = aws_security_group.ecs_task.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  ip_protocol                  = "tcp"
  to_port                      = 8080
}

resource "aws_vpc_security_group_egress_rule" "to_internet" {
  description       = "Allow all outbound internet traffic from ECS tasks via NAT Gateway"
  security_group_id = aws_security_group.ecs_task.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "efs" {
  #checkov:skip=CKV2_AWS_5:Security group is attached to EFS mount target in parent module via module output
  name        = "efs-sg"
  description = "Allow NFS traffic from ECS tasks"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_ecs" {
  description                  = "Allow inbound NFS traffic on port 2049 from ECS tasks"
  security_group_id            = aws_security_group.efs.id
  referenced_security_group_id = aws_security_group.ecs_task.id
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
}














































