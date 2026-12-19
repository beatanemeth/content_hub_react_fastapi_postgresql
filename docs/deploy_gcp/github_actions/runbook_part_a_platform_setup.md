# Runbook: deployment from GitHub Actions, platform set-up (Part A)

> The steps that prepare GCP and GitHub for the Deploy and Destroy workflows: the platform, the access that the workflows sign in with and the GitHub secrets. They change a real GCP project; the maintainer runs them by hand, once, never in CI.
>
> **Runbooks, in order:** platform set-up (this runbook), then [the deployment of the app](runbook_part_b_deployment.md) (Part B). The manual deployment has its own runbooks in [manual/](../manual/).

| Part                                                         | When                                 | Cost                               |
| ------------------------------------------------------------ | ------------------------------------ | ---------------------------------- |
| [Before you start](#before-you-start)                        | Once                                 | None                               |
| [1. Create the platform](#1-create-the-platform)             | Once, if it does not exist yet       | None; the budget only sends alerts |
| [2. Create the access](#2-create-the-access)                 | Once, after part 1                   | None                               |
| [3. Check the access](#3-check-the-access)                   | After part 2                         | None                               |
| [4. Create the GitHub secrets](#4-create-the-github-secrets) | After part 3                         | None                               |
| [5. Remove Part A](#5-remove-part-a)                         | Only when the deployment is finished | None                               |

<br>

## What Part A is

| # | Element                                                                  | Why the workflows need it                                        | Created in |
| - | ------------------------------------------------------------------------ | ---------------------------------------------------------------- | ---------- |
| 1 | **The platform:** the project, the APIs, the budget and the state bucket | The same as for the manual deployment                            | Part 1     |
| 2 | **A workload identity pool and its provider**                            | GCP accepts the sign-in of this repository's workflow runs       | Part 2     |
| 3 | **A deployer service account**                                           | The workflows act as this account, with only the roles they need | Part 2     |
| 4 | **The GitHub environment `gcp-dev`** with four secrets                   | The workflows read your values from it                           | Part 4     |

- **No key:** each run exchanges a short-lived GitHub token for GCP credentials. No service account key exists, so none can leak.
- **Any branch can deploy:** a changed workflow can be tried before its merge. Only people with write access to the repository can start a run.
- **A limit on the deployer:** on the project, it can grant and revoke only the role `roles/cloudsql.client`, which the app needs. Without this limit, it could make itself `Owner`.
- **A shared project:** most of the deployer's roles cover the whole project, so it can also reach the resources of other apps there. Use a separate project if that is a problem.

<br>

## Before you start

| Your situation                                               | What to do                                                   |
| ------------------------------------------------------------ | ------------------------------------------------------------ |
| **No GCP project yet**                                       | Run parts 1 to 4                                             |
| **A project exists,** for example from the manual deployment | Start with the checks named in part 1, then run parts 2 to 4 |
| **The script of part 2 was interrupted**                     | Run part 2 again                                             |

- **Folder:** the script runs in the **repository root**.
- **Tools:** the [Google Cloud CLI](https://docs.cloud.google.com/sdk/docs/install), which holds `gcloud`. Terraform and Docker run on GitHub, so your laptop needs neither.
- **Your role:** `Owner` on the project, and admin rights on the GitHub repository for its settings.
- **Your values in capitals:** a word such as `YOUR_PROJECT_ID` stands for your own value. Replace the whole word, and type no `<` or `>`: bash reads them as redirections.

<br>

## 1. Create the platform

The platform is the same for both deployments, so its commands are in one place, the [platform set-up of the manual deployment](../manual/runbook_part_a_platform_setup.md).

- **No GCP project yet:** run its [part 1](../manual/runbook_part_a_platform_setup.md#1-create-part-a), then the checks in its [part 2](../manual/runbook_part_a_platform_setup.md#2-check-the-result).
- **A project exists:** run only the checks in its part 2. If a result is missing, run the step of its part 1 that creates it.

Then come back here. Skip its part 3: the workflows read your values from GitHub secrets, not from local files.

<br>

## 2. Create the access

### 2.1 Log in and set the two values

Skip the login if you come from part 1 in the same terminal.

```bash
gcloud auth login
gcloud projects list
```

Expected: your account, then your projects. Copy the project ID from the `PROJECT_ID` column. The second value is the number of your GitHub repository, which a public repository shows without a login:

```bash
GCP_PROJECT_ID=YOUR_PROJECT_ID
GITHUB_REPO_ID=$(curl -fsS https://api.github.com/repos/YOUR_GITHUB_USER/content_hub_react_fastapi_postgresql | grep -oE '^  "id": [0-9]+' | grep -oE '[0-9]+')
echo "$GCP_PROJECT_ID $GITHUB_REPO_ID"
```

Expected: your project ID and one number. The variables live only in this terminal; in a new terminal, set them again.

**Why the number:** after a repository is deleted, someone else can take its name, but never its number.

### 2.2 Run the script

```bash
GCP_PROJECT_ID="$GCP_PROJECT_ID" GITHUB_REPO_ID="$GITHUB_REPO_ID" bootstrap/gcp_github_actions_access.sh
```

Expected: one line per step, then the four values for GitHub:

```text
1. Project and state bucket: YOUR_PROJECT_ID, gs://YOUR_PROJECT_ID-tfstate
2. APIs
3. Workload identity pool: github
4. GitHub provider: content-hub, repository YOUR_REPOSITORY_ID, any branch
5. Deployer service account: content-hub-deployer@YOUR_PROJECT_ID.iam.gserviceaccount.com
6. The deployer's roles
7. Repository YOUR_REPOSITORY_ID may act as the deployer
Done. The secrets of the GitHub environment gcp-dev:
GCP_PROJECT_ID: YOUR_PROJECT_ID
GCP_TF_STATE_BUCKET: YOUR_PROJECT_ID-tfstate
GCP_WORKLOAD_IDENTITY_PROVIDER: projects/YOUR_PROJECT_NUMBER/locations/global/workloadIdentityPools/github/providers/content-hub
GCP_DEPLOYER: content-hub-deployer@YOUR_PROJECT_ID.iam.gserviceaccount.com
```

`gcloud` can print its own messages between these lines. Part 4 uses the last four lines; step 4.1 prints them again.

- **It stops at step 1:** the state bucket does not exist, or your account cannot read it. Go back to part 1.
- **It stops later:** read the error, then run the same command again. The script is safe to repeat: it creates only what is missing, and prints the same four values.
- **An existing pool `github`** stays as it is. The script adds its own provider to it and changes no other provider.

<br>

## 3. Check the access

Each command only reads. In a new terminal, set `GCP_PROJECT_ID` first, as in [step 2.1](#21-log-in-and-set-the-two-values).

### 3.1 The provider

```bash
gcloud iam workload-identity-pools providers describe content-hub \
  --project="$GCP_PROJECT_ID" --location=global --workload-identity-pool=github \
  --format="value(state, attributeCondition)"
```

Expected: `ACTIVE` and `assertion.repository_id == 'YOUR_REPOSITORY_ID'`.

### 3.2 The deployer's roles on the project

```bash
gcloud projects get-iam-policy "$GCP_PROJECT_ID" --flatten="bindings[].members" \
  --filter="bindings.members=serviceAccount:content-hub-deployer@$GCP_PROJECT_ID.iam.gserviceaccount.com" \
  --format="value(bindings.role, bindings.condition.title)"
```

Expected: 9 roles, the eight in `DEPLOYER_ROLES` of the script and `roles/resourcemanager.projectIamAdmin`. Only the last one has a condition, `only_cloudsql_client`. `roles/owner` is not in the list.

### 3.3 Who may act as the deployer

```bash
gcloud iam service-accounts get-iam-policy "content-hub-deployer@$GCP_PROJECT_ID.iam.gserviceaccount.com" \
  --project="$GCP_PROJECT_ID" --format="yaml(bindings)"
```

Expected: one role, `roles/iam.workloadIdentityUser`, with one member, `principalSet://...` that ends in `attribute.repository_id/YOUR_REPOSITORY_ID`.

<br>

## 4. Create the GitHub secrets

The workflows read four values from the GitHub environment `gcp-dev`. Find the values first, then add them in the browser or with `gh`.

### 4.1 Find the four values

Step 2.2 printed them. These commands print them again at any time; they only read. In a new terminal, set `GCP_PROJECT_ID` first, as in [step 2.1](#21-log-in-and-set-the-two-values).

```bash
GCP_TF_STATE_BUCKET="$GCP_PROJECT_ID-tfstate"
GCP_WORKLOAD_IDENTITY_PROVIDER="$(gcloud iam workload-identity-pools providers describe content-hub \
  --project="$GCP_PROJECT_ID" --location=global --workload-identity-pool=github --format='value(name)')"
GCP_DEPLOYER="$(gcloud iam service-accounts describe "content-hub-deployer@$GCP_PROJECT_ID.iam.gserviceaccount.com" \
  --project="$GCP_PROJECT_ID" --format='value(email)')"
for name in GCP_PROJECT_ID GCP_TF_STATE_BUCKET GCP_WORKLOAD_IDENTITY_PROVIDER GCP_DEPLOYER; do echo "$name: ${!name}"; done
```

Expected: four lines. The name of the secret is before the colon, its value after it:

| Secret                           | Value                                                          | Example                                                                                     |
| -------------------------------- | -------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| `GCP_PROJECT_ID`                 | The project ID                                                 | `my-project-123`                                                                            |
| `GCP_TF_STATE_BUCKET`            | The state bucket: the project ID and `-tfstate`                | `my-project-123-tfstate`                                                                    |
| `GCP_WORKLOAD_IDENTITY_PROVIDER` | The full name of the provider; it starts with `projects/`      | `projects/123456789012/locations/global/workloadIdentityPools/github/providers/content-hub` |
| `GCP_DEPLOYER`                   | The email address of the deployer                              | `content-hub-deployer@my-project-123.iam.gserviceaccount.com`                               |

**`NOT_FOUND` or an empty value:** the access does not exist in this project. Check `GCP_PROJECT_ID`, then run [step 2.2](#22-run-the-script) again.

### 4.2 Add them in the browser

In your repository on GitHub:

1. Open **Settings → Environments → New environment**, type `gcp-dev` and click **Configure environment**.
2. Leave the protection rules empty: no required reviewer and no branch restriction.
3. Under **Environment secrets**, click **Add environment secret**.
4. In **Name**, type the name of the secret, such as `GCP_PROJECT_ID`.
5. In **Value**, paste only the text after the colon and the space, without quotes, then click **Add secret**.
6. Repeat steps 3 to 5 for the other three.

Expected: **Environment secrets** lists the four names.

### 4.3 Or add them with `gh`

This replaces step 4.2. It needs the [GitHub CLI](https://cli.github.com/), signed in with `gh auth login`, and the variables of step 4.1 in the same terminal. The first command creates the environment.

```bash
gh api --method PUT "repos/{owner}/{repo}/environments/gcp-dev" --silent
for name in GCP_PROJECT_ID GCP_TF_STATE_BUCKET GCP_WORKLOAD_IDENTITY_PROVIDER GCP_DEPLOYER; do
  gh secret set "$name" --env gcp-dev --body "${!name}"
done
gh secret list --env gcp-dev
```

Expected: the list shows the four names. Type `{owner}/{repo}` as it is: `gh` fills it in from the repository of the current folder.

### 4.4 Before the first run

- **Wait 5 minutes** after part 2: new grants need time to take effect.
- **A wrong value:** GitHub never shows a saved value again. Enter it anew under the same name.
- **Why secrets:** none of the four is a password, but GitHub hides secrets in the logs, and the logs of a public repository are public.
- **No database password:** Terraform generates it during the run.

Next: [the deployment of the app](runbook_part_b_deployment.md).

<br>

## 5. Remove Part A

Part A stays after every run of the Destroy workflow. Before you remove it, destroy Part B: its Terraform state lives in Part A's bucket. Then choose one of the two cases, and delete the environment `gcp-dev` on GitHub in **Settings → Environments**.

### 5.1 The whole project is finished

Follow [part 4 of the manual platform set-up](../manual/runbook_part_a_platform_setup.md#4-remove-part-a), from step 4.2 on. Deleting the project also removes the pool, the provider and the deployer.

### 5.2 Remove only the access

Use this when the project stays, for example for the manual deployment or another app.

```bash
gcloud iam workload-identity-pools providers delete content-hub \
  --project="$GCP_PROJECT_ID" --location=global --workload-identity-pool=github
gcloud iam service-accounts delete "content-hub-deployer@$GCP_PROJECT_ID.iam.gserviceaccount.com" --project="$GCP_PROJECT_ID"
```

Expected: both ask for confirmation; answer `Y`. No workflow run can sign in after that. The pool `github` stays, because another repository may use it.

**To create the access again within 30 days:** GCP keeps a deleted provider for 30 days, and its name stays taken. Restore it, then run the script again:

```bash
gcloud iam workload-identity-pools providers undelete content-hub \
  --project="$GCP_PROJECT_ID" --location=global --workload-identity-pool=github
```
