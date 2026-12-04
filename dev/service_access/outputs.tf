output "role_arns" {
  description = "Role ARN per service"
  value       = { for k, r in aws_iam_role.service : k => r.arn }
}
