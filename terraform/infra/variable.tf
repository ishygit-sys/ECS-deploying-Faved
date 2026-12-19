variable "image_tag" {
  type    = string
  default = "b69a6d309e4d0b5c85e597b6a46971932f893baa"

  validation {
    condition     = length(var.image_tag) > 0 # makes sure the image_variable is atleast 1 character
    error_message = "The image_tag variable must not be empty. Pass a valid commit SHA."
  }
}


variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}

variable "cloudflare_zone_id" {
  type        = string
  description = "Cloudflare Zone ID for the root domain"
}

variable "domain_name" {
  type        = string
  description = "Root domain name managed in Cloudflare"
  default     = "ishaaqia.co.uk"
}

variable "subdomain" {
  type        = string
  description = "Subdomain prefix for the application"
  default     = "tm"
}
