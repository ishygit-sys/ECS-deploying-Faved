data "cloudflare_zone" "domain" {
  name = "ishaaqia.co.uk"
}

resource "cloudflare_record" "app_cname" {
  zone_id = var.cloudflare_zone_id
  name    = var.subdomain
  content = var.aws_lb_dns_name
  type    = "CNAME"
  ttl     = 60
  proxied = false # Keeps it DNS only
}


terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }
}
