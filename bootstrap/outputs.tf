output "state_bucket_name" {
  value = aws_s3_bucket.tfstate.bucket
}

output "ci_plan_role_arn" {
  value = aws_iam_role.ci_plan.arn
}