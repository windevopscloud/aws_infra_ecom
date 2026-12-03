variable "environment" { type = string }
variable "aws_region" { type = string }
variable "cluster_name" { type = string }
variable "cluster_security_group_id" { type = string }
variable "s3_prefix_list_id" { type = string }
variable "private_subnets" { type = list(string) }
variable "private_subnet_cidrs" { type = list(string) }
variable "vpc_id" { type = string }
variable "runner_role_name" { type = string }

variable "instance_type" {
  type    = string
  default = "m5.large"
}

variable "tags" {
  type    = map(string)
  default = {}
}
