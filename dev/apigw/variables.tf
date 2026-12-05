variable "environment" { type = string }
variable "vpc_id" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "tags" { type = map(string) }

variable "pool_arns" {
  type        = map(string)
  description = "Cognito user pool ARN per pool key"
}

variable "resource_server_ids" {
  type        = map(string)
  description = "Cognito resource server identifier per pool key (scopes are written <id>/<scope>)"
}

variable "apis" {
  type = map(object({
    host           = string
    nlb_name       = string
    pool           = string
    cert_ssm       = string
    private        = bool
    routes         = map(string)
    open_routes    = list(string)
    waf_rate_limit = optional(number)
    cors_origin    = optional(string)
    rate           = number
    burst          = number
  }))
  description = "One REST API per key. routes: path name => Cognito scope required. open_routes: paths with no Cognito (webhooks). cors_origin: browser origin allowed to call the API (the OPTIONS preflight is answered without a token)"
}

variable "api_base_path" {
  type        = string
  description = "Path prefix of the Cognito protected routes: /<api_base_path>/<route>"
}

variable "open_base_path" {
  type        = string
  description = "Path prefix of the open routes: /<open_base_path>/<name>"
}

variable "stage_name" { type = string }

variable "security_policy" {
  type        = string
  description = "TLS policy of the REST APIs and custom domains"
}

variable "endpoint_access_mode" { type = string }

variable "private_api_ip_address_type" {
  type        = string
  description = "IP address type of the private REST APIs"
}

variable "insecure_skip_verification" {
  type        = bool
  description = "Skip certificate verification of the Istio ingress gateway (dev certificate is self-signed)"
}

variable "nlb_wait_attempts" {
  type        = number
  description = "How many times to check that the NLB exists before giving up"
}

variable "nlb_wait_interval_seconds" {
  type = number
}

variable "waf_managed_rule_group" {
  type        = string
  description = "AWS managed rule group attached to the WAF of the public API"
}

variable "istio_ingress_id" {
  description = "Ordering only: id of the resource that waits for the Istio ingress gateways"
  type        = string
}

variable "sites" {
  type = map(object({
    host            = string
    gateway         = string
    upstream_host   = string
    upstream_prefix = string
    cert_ssm        = string
    waf_rate_limit  = number
    allowed_cidrs   = optional(list(string), [])
    rate            = number
    burst           = number
  }))
  description = "Public sites without Cognito (for example Grafana). gateway is the key in apis whose NLB serves the site, upstream_host and upstream_prefix are where every path is sent on the Istio ingress gateway, allowed_cidrs (empty = open to the internet) limits who can reach it"
}
