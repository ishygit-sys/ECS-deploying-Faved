data "cloudflare_zone" "domain" {
  name = "ishaaqia.co.uk"
}

resource "cloudflare_record" "app_cname" {
  zone_id = data.cloudflare_zone.domain.id
  name    = "tm"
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
