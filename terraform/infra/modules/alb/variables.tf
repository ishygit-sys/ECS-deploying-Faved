variable "vpc_id" {
  type = string
}


variable "private_subnet_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "alb-security_id" {
  type = string
}


variable "cert_arn" {
  type = string
}
