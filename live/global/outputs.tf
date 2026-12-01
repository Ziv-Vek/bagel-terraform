output "ecr_repository_urls" {
  description = "Image repository URLs, by component."
  value       = { for name, repo in aws_ecr_repository.app : name => repo.repository_url }
}

output "certificate_arn" {
  description = "The validated certificate for the domain and *.domain. The ALBs find it by hostname."
  value       = aws_acm_certificate_validation.site.certificate_arn
}

output "ci_role_arn" {
  description = "The role GitHub Actions assumes in the bagel repo (set as the AWS_ROLE_ARN repository variable)."
  value       = aws_iam_role.ci.arn
}

output "ecr_registry" {
  description = "The registry host, for docker login."
  value       = split("/", values(aws_ecr_repository.app)[0].repository_url)[0]
}

output "origin_web_acl_arn" {
  description = "The WAF that admits only requests through our Cloudflare zone. Proxied environments name it in their Ingresses (alb.ingress.kubernetes.io/wafv2-acl-arn)."
  value       = aws_wafv2_web_acl.origin.arn
}
