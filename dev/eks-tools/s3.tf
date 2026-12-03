# Drop box for deploy bundles from ecom_app (runner writes releases/<app>/..., tools EC2 reads)
resource "aws_s3_bucket" "bundles" {
  bucket        = "ecom-bundles-${data.aws_caller_identity.current.account_id}-${var.environment}"
  force_destroy = true
  tags          = var.tags
}

resource "aws_s3_bucket_public_access_block" "bundles" {
  bucket                  = aws_s3_bucket.bundles.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
