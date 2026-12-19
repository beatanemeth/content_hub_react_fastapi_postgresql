#!/usr/bin/env bash
# Part A, for the deployment from GitHub Actions: create the access that the
# Deploy and Destroy workflows sign in with. No service account key is created.
#
# When: once, by hand, after the project and the state bucket exist and before
# the first run of a workflow. It changes the cloud, so it never runs in CI.
#
# Usage, from any folder:
#   GCP_PROJECT_ID=<project-id> GITHUB_REPO_ID=<repository-id> bootstrap/gcp_github_actions_access.sh
#
# The repository ID is the first "id" in https://api.github.com/repos/<owner>/<repository>.
#
# Safe to run again: each step checks whether its result exists, or is a no-op
# when it does (enabling an API, granting a role).

set -euo pipefail # stop at the first error, an unset variable or a failed pipe

GCP_PROJECT_ID="${GCP_PROJECT_ID:?Set GCP_PROJECT_ID}"
# The number, not the name: after a repository is deleted, someone else can take its name.
GITHUB_REPO_ID="${GITHUB_REPO_ID:?Set GITHUB_REPO_ID}"

# A value copied from the runbook unchanged would reach gcloud as an invalid name.
if [[ "$GCP_PROJECT_ID" == *YOUR_* ]]; then
    echo "GCP_PROJECT_ID is still the runbook's placeholder: set it to your own value." >&2
    exit 1
fi
if [[ ! "$GITHUB_REPO_ID" =~ ^[0-9]+$ ]]; then
    echo "GITHUB_REPO_ID must be the repository's number, not its name." >&2
    exit 1
fi

# The same bucket as in backend.hcl.
STATE_BUCKET="${GCP_PROJECT_ID}-tfstate"

APIS=(
    iamcredentials.googleapis.com
    sts.googleapis.com
)
POOL_ID="github"
PROVIDER_ID="content-hub"
DEPLOYER_ID="content-hub-deployer"
DEPLOYER="${DEPLOYER_ID}@${GCP_PROJECT_ID}.iam.gserviceaccount.com"

# What Part B's Terraform creates and the workflows' checks read; not Owner.
DEPLOYER_ROLES=(
    roles/artifactregistry.admin
    roles/cloudsql.admin
    roles/iam.serviceAccountAdmin
    roles/iam.serviceAccountUser
    roles/logging.viewer
    roles/run.admin
    roles/secretmanager.admin
    roles/serviceusage.serviceUsageConsumer
)

# Terraform grants the app one role on the project, so the deployer may grant and
# revoke only that role. Without the condition, it could make itself Owner.
GRANT_CONDITION="api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly(['roles/cloudsql.client'])"

# The APIs alone would succeed without the bucket, and the script would stop halfway.
echo "1. Project and state bucket: $GCP_PROJECT_ID, gs://$STATE_BUCKET"
gcloud storage buckets describe "gs://$STATE_BUCKET" --format='value(name)' >/dev/null

echo "2. APIs"
gcloud services enable "${APIS[@]}" --project="$GCP_PROJECT_ID"

echo "3. Workload identity pool: $POOL_ID"
# One pool can serve several repositories, each with its own provider.
if ! gcloud iam workload-identity-pools describe "$POOL_ID" \
    --project="$GCP_PROJECT_ID" --location=global >/dev/null 2>&1; then
    gcloud iam workload-identity-pools create "$POOL_ID" \
        --project="$GCP_PROJECT_ID" \
        --location=global \
        --display-name="GitHub Actions"
fi

echo "4. GitHub provider: $PROVIDER_ID, repository $GITHUB_REPO_ID, any branch"
# The condition decides which GitHub tokens the provider accepts at all: this repository's.
# Any branch, so a changed workflow can be tried before its merge; only people with
# write access can start a run.
PROVIDER_MAPPING="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id"
PROVIDER_CONDITION="assertion.repository_id == '$GITHUB_REPO_ID'"
if ! gcloud iam workload-identity-pools providers describe "$PROVIDER_ID" \
    --project="$GCP_PROJECT_ID" --location=global --workload-identity-pool="$POOL_ID" >/dev/null 2>&1; then
    gcloud iam workload-identity-pools providers create-oidc "$PROVIDER_ID" \
        --project="$GCP_PROJECT_ID" \
        --location=global \
        --workload-identity-pool="$POOL_ID" \
        --issuer-uri="https://token.actions.githubusercontent.com" \
        --attribute-mapping="$PROVIDER_MAPPING" \
        --attribute-condition="$PROVIDER_CONDITION"
else
    # Set on every run, so an existing provider gets a changed mapping or condition.
    gcloud iam workload-identity-pools providers update-oidc "$PROVIDER_ID" \
        --project="$GCP_PROJECT_ID" \
        --location=global \
        --workload-identity-pool="$POOL_ID" \
        --attribute-mapping="$PROVIDER_MAPPING" \
        --attribute-condition="$PROVIDER_CONDITION" >/dev/null
fi

echo "5. Deployer service account: $DEPLOYER"
if ! gcloud iam service-accounts describe "$DEPLOYER" --project="$GCP_PROJECT_ID" >/dev/null 2>&1; then
    gcloud iam service-accounts create "$DEPLOYER_ID" \
        --project="$GCP_PROJECT_ID" \
        --display-name="Deploys Content Hub from GitHub Actions"
fi

echo "6. The deployer's roles"
for role in "${DEPLOYER_ROLES[@]}"; do
    gcloud projects add-iam-policy-binding "$GCP_PROJECT_ID" \
        --member="serviceAccount:$DEPLOYER" \
        --role="$role" \
        --condition=None >/dev/null
done
# ^:^ makes ":" the separator, because the expression contains a comma.
gcloud projects add-iam-policy-binding "$GCP_PROJECT_ID" \
    --member="serviceAccount:$DEPLOYER" \
    --role="roles/resourcemanager.projectIamAdmin" \
    --condition="^:^title=only_cloudsql_client:expression=$GRANT_CONDITION" >/dev/null
# The Terraform state: on this one bucket, not on every bucket of the project.
gcloud storage buckets add-iam-policy-binding "gs://$STATE_BUCKET" \
    --member="serviceAccount:$DEPLOYER" \
    --role="roles/storage.objectAdmin" >/dev/null

echo "7. Repository $GITHUB_REPO_ID may act as the deployer"
# The grant decides which accepted tokens may act as the deployer: only this repository's.
POOL_NAME="$(gcloud iam workload-identity-pools describe "$POOL_ID" \
    --project="$GCP_PROJECT_ID" --location=global --format='value(name)')"
gcloud iam service-accounts add-iam-policy-binding "$DEPLOYER" \
    --project="$GCP_PROJECT_ID" \
    --role="roles/iam.workloadIdentityUser" \
    --member="principalSet://iam.googleapis.com/$POOL_NAME/attribute.repository_id/$GITHUB_REPO_ID" \
    --condition=None >/dev/null

echo "Done. The secrets of the GitHub environment gcp-dev:"
echo "GCP_PROJECT_ID: $GCP_PROJECT_ID"
echo "GCP_TF_STATE_BUCKET: $STATE_BUCKET"
echo "GCP_WORKLOAD_IDENTITY_PROVIDER: $POOL_NAME/providers/$PROVIDER_ID"
echo "GCP_DEPLOYER: $DEPLOYER"
