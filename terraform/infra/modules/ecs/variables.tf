
variable "private_subnet_id" {
  type = string
}

variable "public_subnet_id" {
  type = string
}


variable "alb_id" {
  type = string
}



variable "task-security_id" {
  type = string

}

variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "target_group_arn" {

}

variable "repository_url" {
  type = string
}


variable "image_tag" {
  type = string
}


variable "cpu" {
  default = "512"
}

variable "memory" {
  default = "1024"
}

variable "efs_security_id" {
  type = string
}
