# Creating VPC 
resource "aws_vpc" "main" {
  #checkov:skip=CKV2_AWS_11:VPC Flow Logs skipped to avoid CloudWatch ingestion charges
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
}

# Private subnet (for ECS tasks)
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = var.az_a
  map_public_ip_on_launch = false

  tags = {
    Name = var.az_a
  }
}

# Public subnet 1 (for ALB and NAT Gateway)
resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = var.az_a

  tags = {
    Name = var.az_b
  }
}

# Public subnet 2 (for ALB, in a different AZ)
resource "aws_subnet" "public-2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = var.az_b

  tags = {
    Name = var.az_b
  }
}



resource "aws_eip" "nat_ip" {
  domain = "vpc"
}


resource "aws_nat_gateway" "nat_gateway" {
  subnet_id     = aws_subnet.public.id
  allocation_id = aws_eip.nat_ip.id

  tags = {
    Name = "gw NAT"
  }
}

# Creating internet gateway and attaching to VPC
resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-IGW"
  }
}

# Creating route table and directing subnet traffic to IGW
resource "aws_route_table" "route_table" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
}


resource "aws_route_table" "private_nat" {
  vpc_id = aws_vpc.main.id


  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_gateway.id
  }
  tags = {
    Name = "NAT-gateway"
  }

}
# linking both subnets to the route table
resource "aws_route_table_association" "eu-west-2a" {
  route_table_id = aws_route_table.route_table.id
  subnet_id      = aws_subnet.public.id
}

resource "aws_route_table_association" "eu-west-2b" {
  route_table_id = aws_route_table.private_nat.id
  subnet_id      = aws_subnet.private.id

}


resource "aws_route_table_association" "subnet_public_2" {
  route_table_id = aws_route_table.route_table.id
  subnet_id      = aws_subnet.public-2.id
}


resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id
}
