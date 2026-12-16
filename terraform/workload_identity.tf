resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = "ic-github-actions"
  display_name              = "Iron Counsel GitHub Actions Pool"

  depends_on = [google_project_service.apis]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-provider"
  display_name                       = "GitHub Actions OIDC Provider"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.repository" = "assertion.repository"
  }

  # Only the deploy workflow, running on master, may exchange its OIDC token.
  # A repository-only condition would let any workflow in the repo that has
  # `id-token: write` (e.g. one running dependency code on a PR) impersonate the
  # deploy service account.
  attribute_condition = join(" && ", [
    "assertion.repository == '${var.github_repo}'",
    "assertion.ref == 'refs/heads/master'",
    "assertion.workflow_ref.startsWith('${var.github_repo}/.github/workflows/deploy.yml@')",
  ])
}

# Allow the WIF provider to impersonate the deploy service account
resource "google_service_account_iam_member" "wif_impersonate_deploy_sa" {
  service_account_id = google_service_account.deploy_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}
