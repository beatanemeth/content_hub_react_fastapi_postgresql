# Runbook: manual deployment, platform set-up (Part A)

> The commands that create the platform the app (Part B) is deployed into: the GCP project and the resources around it. They change a real GCP project; the maintainer runs them by hand, once.
>
> **Runbooks, in order:** platform set-up (this runbook), then [the deployment of the app](runbook_part_b_deployment.md).

| Part                                             | When                                    | Cost                               |
| ------------------------------------------------ | --------------------------------------- | ---------------------------------- |
| [Before you start](#before-you-start)            | Once                                    | None                               |
| [1. Create Part A](#1-create-part-a)             | Once, before Part B's first deployment  | None; the budget only sends alerts |
| [2. Check the result](#2-check-the-result)       | After part 1                            | None                               |
| [3. Hand over to Part B](#3-hand-over-to-part-b) | After part 2                            | None                               |
| [4. Remove Part A](#4-remove-part-a)             | Only when the whole project is finished | Stops every cost of the project    |

<br>

## What Part A is

| # | Element                                                | Why Part B needs it                                               |
| - | ------------------------------------------------------ | ----------------------------------------------------------------- |
| 1 | **Project** with billing linked                        | Every resource, permission and cost belongs to a project          |
| 2 | **Your `Owner` role** on the project                   | It allows you to create Part B's resources                        |
| 3 | **APIs:** the 7 that Part B uses and the budget's own  | GCP allows a service only after its API is enabled in the project |
| 4 | **Budget:** 10 a month, alerts at 50 %, 90 % and 100 % | It warns by email when spending grows                             |
| 5 | **Terraform state bucket:** `YOUR_PROJECT_ID-tfstate`  | Part B's Terraform records what it built in this bucket           |

Part A stays when Part B is destroyed, so it is created with `gcloud` and not with this repository's Terraform: `terraform destroy` would remove it after every run.

<br>

## Before you start

| Your situation               | What to do                                                                                                                         |
| ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| **No GCP project yet**       | Run parts 1 to 3                                                                                                                   |
| **A project already exists** | Run step 1.1 with its IDs, then the checks in [part 2](#2-check-the-result), then only the steps of part 1 whose result is missing |
| **Part 1 was interrupted**   | The same as for an existing project                                                                                                |

**With an existing project:**

- **Your role:** you need the `Owner` role on it.
- **The APIs:** step 1.3 is safe to run in full; an API that is already enabled stays as it is.
- **The budget:** a budget with another name is fine, as long as it covers the project.
- **Never delete a shared project:** if another app uses it, run only step 4.1 of part 4; keep the budget and the project.

**In both cases:**

- **Folder:** the commands work in any folder.
- **Tools:** the [Google Cloud CLI](https://docs.cloud.google.com/sdk/docs/install), which holds `gcloud`. Check it with `gcloud --version`.
- **Billing account:** you need one that you can link projects to (Billing Account Administrator or User). If you have none, create it in the [Google Cloud console](https://console.cloud.google.com/billing): it needs a payment method, so it cannot be created in the terminal.
- **Project ID:** for a new project, choose an ID of 6 to 30 characters: lowercase letters, digits and hyphens, starting with a letter. It is global and permanent: no other project can use it, even after this one is deleted.
- **Your values in capitals:** a word such as `YOUR_PROJECT_ID` stands for your own value. Replace the whole word, and type no `<` or `>`: bash reads them as redirections.

<br>

## 1. Create Part A

### 1.1 Log in and set the two IDs

```bash
gcloud auth login
gcloud billing accounts list
```

Expected: `You are now logged in as` and your account, then your billing accounts. Copy the ID from the `ACCOUNT_ID` column, such as `012345-6789AB-CDEF01`, and store both IDs in shell variables:

```bash
GCP_PROJECT_ID=YOUR_PROJECT_ID
BILLING_ACCOUNT=YOUR_BILLING_ACCOUNT_ID
echo "$GCP_PROJECT_ID $BILLING_ACCOUNT"
```

Expected: your project ID and your billing account's ID. The variables live only in this terminal; in a new terminal, set them again.

### 1.2 Create the project and link billing

```bash
gcloud projects create "$GCP_PROJECT_ID"
gcloud billing projects link "$GCP_PROJECT_ID" --billing-account="$BILLING_ACCOUNT"
```

Expected: the project is created, then `billingEnabled: true`. Creating the project makes you its `Owner`.

### 1.3 Enable the APIs

```bash
gcloud services enable \
  artifactregistry.googleapis.com \
  billingbudgets.googleapis.com \
  cloudresourcemanager.googleapis.com \
  iam.googleapis.com \
  run.googleapis.com \
  secretmanager.googleapis.com \
  sqladmin.googleapis.com \
  storage.googleapis.com \
  --project="$GCP_PROJECT_ID"
```

Expected: `finished successfully`. It can take a few minutes.

| API                    | Used for                                                                              |
| ---------------------- | ------------------------------------------------------------------------------------- |
| `artifactregistry`     | The image registry                                                                    |
| `billingbudgets`       | The budget of step 1.4                                                                |
| `cloudresourcemanager` | The role that Terraform grants to the app on the project                              |
| `iam`                  | The app's service account                                                             |
| `run`                  | The Cloud Run service                                                                 |
| `secretmanager`        | The secret that holds `DATABASE_URL`                                                  |
| `sqladmin`             | Terraform creates and deletes the instance with it; the Auth Proxy finds the instance |
| `storage`              | The state bucket                                                                      |

### 1.4 Create the budget

```bash
gcloud billing budgets create \
  --billing-account="$BILLING_ACCOUNT" \
  --billing-project="$GCP_PROJECT_ID" \
  --display-name="$GCP_PROJECT_ID-budget" \
  --budget-amount=10 \
  --calendar-period=month \
  --filter-projects="projects/$GCP_PROJECT_ID" \
  --threshold-rule=percent=0.5 \
  --threshold-rule=percent=0.9 \
  --threshold-rule=percent=1.0
```

Expected: the command ends without an error; step 2.3 shows the budget.

- **The amount** is in the billing account's currency.
- **A budget only sends alerts;** it never stops spending.

### 1.5 Create the state bucket

```bash
gcloud storage buckets create "gs://$GCP_PROJECT_ID-tfstate" \
  --project="$GCP_PROJECT_ID" \
  --location=europe-west1 \
  --uniform-bucket-level-access \
  --public-access-prevention
gcloud storage buckets update "gs://$GCP_PROJECT_ID-tfstate" --versioning
```

Expected: both commands end without an error; step 2.4 shows the bucket.

- **Versioning:** an older state can be restored if a run damages it. `buckets create` has no flag for it, so a second command turns it on.
- **The region** is `europe-west1`, the same as Part B's.

<br>

## 2. Check the result

Each command only reads. In a new terminal, set the two IDs first, as in [step 1.1](#11-log-in-and-set-the-two-ids).

### 2.1 Billing

```bash
gcloud billing projects describe "$GCP_PROJECT_ID" --format="value(billingEnabled)"
```

Expected: `True`.

### 2.2 APIs

```bash
gcloud services list --enabled --project="$GCP_PROJECT_ID" --format="value(config.name)" \
  | grep -E '^(artifactregistry|billingbudgets|cloudresourcemanager|iam|run|secretmanager|sqladmin|storage)\.'
```

Expected: 8 lines, one per API of step 1.3.

### 2.3 Budget

```bash
gcloud billing budgets list --billing-account="$BILLING_ACCOUNT" --billing-project="$GCP_PROJECT_ID" --format="value(displayName)"
```

Expected: `YOUR_PROJECT_ID-budget`, among any other budgets of the billing account.

### 2.4 State bucket

```bash
gcloud storage buckets describe "gs://$GCP_PROJECT_ID-tfstate"
```

Expected: `location: EUROPE-WEST1`, versioning on and public access prevention `enforced`.

<br>

## 3. Hand over to Part B

Part B reads Part A's values from two git-ignored files in `terraform/gcp/envs/dev/`. [Step 1.2 of the deployment runbook](runbook_part_b_deployment.md#12-local-values) creates them; fill in these keys:

| File               | Key          | Value                     |
| ------------------ | ------------ | ------------------------- |
| `backend.hcl`      | `bucket`     | `YOUR_PROJECT_ID-tfstate` |
| `terraform.tfvars` | `project_id` | `YOUR_PROJECT_ID`         |

Next: [the deployment of the app](runbook_part_b_deployment.md).

The deployment from GitHub Actions does not use these two files. It continues with [its own platform set-up](../github_actions/runbook_part_a_platform_setup.md#2-create-the-access).

<br>

## 4. Remove Part A

Remove Part A only when the whole project is finished. Deleting the project removes everything in it, including the resources and the Terraform state of any other app that uses it. Set the two IDs first, as in [step 1.1](#11-log-in-and-set-the-two-ids).

### 4.1 Destroy Part B

Follow [part 5 of the deployment runbook](runbook_part_b_deployment.md#5-remove-everything). Part B's state lives in Part A's bucket, so do this first, while the state still exists.

### 4.2 Delete the budget

The budget belongs to the billing account, so deleting the project leaves it in place. Delete it before the project, because the budget commands use the project as their billing project.

```bash
BUDGET="$(gcloud billing budgets list --billing-account="$BILLING_ACCOUNT" --billing-project="$GCP_PROJECT_ID" \
  --filter="displayName=$GCP_PROJECT_ID-budget" --format="value(name)")"
echo "$BUDGET"
```

Expected: one line, `billingAccounts/YOUR_BILLING_ACCOUNT_ID/budgets/...`. If nothing prints, the budget is already gone; skip the delete.

```bash
gcloud billing budgets delete "$BUDGET" --billing-project="$GCP_PROJECT_ID"
```

Expected: the check of step 2.3 no longer prints `YOUR_PROJECT_ID-budget`.

### 4.3 Delete the project

```bash
gcloud projects delete "$GCP_PROJECT_ID"
gcloud projects describe "$GCP_PROJECT_ID" --format="value(lifecycleState)"
```

Expected: it asks for confirmation; answer `Y`. Then `DELETE_REQUESTED`.

- **30 days to change your mind:** until then, `gcloud projects undelete "$GCP_PROJECT_ID"` restores the project; after that, Google removes it for good.
- **The project ID** can never be used again.
