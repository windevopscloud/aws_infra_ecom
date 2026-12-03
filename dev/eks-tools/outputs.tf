output "bundles_bucket" {
  value = aws_s3_bucket.bundles.bucket
}

output "tools_instance_id" {
  value = aws_instance.tools.id
}

output "tools_role_arn" {
  value = aws_iam_role.tools.arn
}
