variable "image_tag" {
  type    = string
  default = "d7d5dfdb8cf46b41fb7cbbb3570ffa2dbd3546d2"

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
  default     = "your-zone-id-here"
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
