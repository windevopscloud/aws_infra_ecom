variable "environment" { type = string }
variable "aws_region" { type = string }
variable "tags" { type = map(string) }

variable "ssm_prefix" {
  type        = string
  description = "SSM Parameter Store prefix for the values the web apps read (client id, domain, issuer)"
}

variable "secret_prefix" {
  type        = string
  description = "Secrets Manager prefix for the generated test-user passwords"
}

variable "test_password_length" {
  type = number
}

variable "pools" {
  type = map(object({
    pool_name          = string
    resource_server_id = string
    scopes             = list(string)
    self_signup        = bool
    auth_domain        = string
    auth_cert_ssm      = string
    web_client = object({
      name          = string
      scopes        = list(string)
      callback_urls = list(string)
      logout_urls   = list(string)
      token_minutes = number
    })
    test_users = list(string)
    mfa        = optional(string, "OFF")
  }))
  description = "One user pool per key. self_signup = true lets people register themselves (customers); false means admin-created users only (staff)"
}
