module "vpc" {
  source = "./modules/vpc"
}

module "security_groups" {
  source = "./modules/security_groups"
  vpc_id = module.vpc.vpc_id

}

module "alb" {
  source            = "./modules/alb"
  vpc_id            = module.vpc.vpc_id
  alb-security_id   = module.security_groups.alb-security_id
  cert_arn          = module.acm.cert_arn
  private_subnet_id = module.vpc.private_subnet_id
  public_subnet_ids = module.vpc.public_subnet_ids

}

module "acm" {
  source             = "./modules/acm"
  domain             = "${var.subdomain}.${var.domain_name}"
  cloudflare_zone_id = var.cloudflare_zone_id
}



data "aws_ecr_repository" "ecr_repo" {
  name = "ecs-project"
}


module "ecs" {
  source            = "./modules/ecs"
  target_group_arn  = module.alb.target_group_arn
  alb_id            = module.alb.alb_id
  task-security_id  = module.security_groups.task-security_id
  repository_url    = data.aws_ecr_repository.ecr_repo.repository_url
  depends_on        = [module.alb]
  image_tag         = var.image_tag
  private_subnet_id = module.vpc.private_subnet_id
  public_subnet_id  = module.vpc.public_subnet_id
  efs_security_id   = module.security_groups.efs_security_id

}

module "dns" {
  source             = "./modules/dns"
  aws_lb_dns_name    = module.alb.alb_dns_name
  cloudflare_zone_id = var.cloudflare_zone_id
  subdomain          = var.subdomain
}


