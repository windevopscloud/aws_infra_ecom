variable "config" {
  type = object({
    secret_name          = string
    secret_recovery_days = number
    placeholder          = string
  })
  description = "secret_name: where the payment service finds the Stripe keys; placeholder: first value, replace it with your Stripe test keys"
}

variable "tags" {
  type = map(string)
}
