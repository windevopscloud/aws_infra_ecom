variable "node_security_group_id" { type = string }

variable "rules" {
  type = map(object({
    protocol    = string
    port        = number
    cidrs       = list(string)
    description = string
  }))
  description = "Outbound rules added to the worker node security group"
}
