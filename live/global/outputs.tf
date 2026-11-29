output "ecr_repository_urls" {
  description = "Image repository URLs, by component."
  value       = { for name, repo in aws_ecr_repository.app : name => repo.repository_url }
}

output "ecr_registry" {
  description = "The registry host, for docker login."
  value       = split("/", values(aws_ecr_repository.app)[0].repository_url)[0]
}
