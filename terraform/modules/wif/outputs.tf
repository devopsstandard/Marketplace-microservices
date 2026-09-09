output "pool_id" {
  value       = google_iam_workload_identity_pool.github_pool.workload_identity_pool_id
  description = "Workload Identity Pool ID"
}

output "provider_id" {
  value       = google_iam_workload_identity_pool_provider.github_provider.workload_identity_pool_provider_id
  description = "Workload Identity Provider ID"
}

output "provider_name" {
  value       = google_iam_workload_identity_pool_provider.github_provider.name
  description = "Full resource name of the Workload Identity Provider"
}

output "service_account_email" {
  value       = google_service_account.cicd_sa.email
  description = "Service Account email for GitHub Actions CI/CD"
}
