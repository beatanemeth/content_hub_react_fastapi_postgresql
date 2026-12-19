# Runbook: deployment from GitHub Actions, the app (Part B)

> One run on GitHub, in two workflows started by hand: the [Deploy workflow](../../../.github/workflows/deploy_gcp.yml) creates the app, loads the data and checks the result; the [Destroy workflow](../../../.github/workflows/destroy_gcp.yml) removes it again, after you have looked at the app. They change a real GCP project and cost money.
>
> **Runbooks, in order:** [platform set-up](runbook_part_a_platform_setup.md), then the deployment of the app (this runbook). The manual deployment has its own runbooks in [manual/](../manual/).

| Part                                                         | When                                        | Cost                                          |
| ------------------------------------------------------------ | ------------------------------------------- | --------------------------------------------- |
| [What the workflows do](#what-the-workflows-do)              | Read once                                   | None                                          |
| [Before you start](#before-you-start)                        | Every run                                   | None                                          |
| [1. Before the first run](#1-before-the-first-run)           | Once                                        | None                                          |
| [2. Run the Deploy workflow](#2-run-the-deploy-workflow)     | Every run                                   | Cloud SQL is charged from this part on        |
| [3. Check the app in the browser](#3-check-the-app-in-the-browser) | After a successful Deploy run         | Cloud Run stays in the free tier              |
| [4. Run the Destroy workflow](#4-run-the-destroy-workflow)   | After every Deploy run, also a failed one   | Stops the cost                                |
| [5. Keep the records](#5-keep-the-records)                   | After a successful run, optional            | None                                          |
| [6. When a run fails](#6-when-a-run-fails)                   | Only after a failed run                     | Cloud SQL is charged until it is destroyed    |

<br>

## What the workflows do

The workflows run the steps of the [manual runbook](../manual/runbook_part_b_deployment.md). The reasons behind those steps are in [info_runbook_part_b.md](../manual/info_runbook_part_b.md).

| Step of the Deploy workflow                  | What it does                                                                        | Manual runbook |
| -------------------------------------------- | ----------------------------------------------------------------------------------- | -------------- |
| **Sign in to GCP**                           | Exchanges the run's GitHub token for the deployer's GCP credentials                 | 1.1            |
| **Mask the project number**                  | Hides the project number in the public logs, as GitHub hides the secrets            | None           |
| **Connect Terraform to the state bucket**    | `terraform init`, with the bucket from a secret                                     | 1.3            |
| **Set the image tag**                        | The first 7 characters of the commit hash                                           | 2.2            |
| **Create the registry only**                 | The `-target` apply                                                                 | 2.4            |
| **Build and push the image**                 | Skips both if the registry already holds the tag                                    | 2.5            |
| **Plan the rest** and **Create the rest**    | Applies exactly the plan that the log shows                                         | 2.3 and 2.6    |
| **Check that the app is private**            | `/docs` answers `403` without a token and `200` with one                            | 2.8            |
| **Create the schema and seed the database**  | `psql` through the Auth Proxy, in one transaction; skipped if the tables exist       | 3.1 to 3.3     |
| **Check the API**                            | `/api/me`, `/api/unknown` and `/api/blog`                                           | 4.2            |
| **Write the summary**                        | The commit, the image tag and the results, on the page of the run                   | None           |
| **Print the app's logs after a failure**     | Only if a step from **Create the rest** on failed                                   | 2.9            |

**The Destroy workflow** signs in and connects to the state in the same way. It removes the resources of this app, then checks that the state is empty and that no Cloud SQL instance of this app is left (manual runbook 5.1 and 5.2).

- **Started only by hand:** a push, a pull request or a schedule never starts them. Only people with write access to the repository can.
- **One at a time:** a run of either workflow waits until a running one ends.
- **The same state as the manual deployment:** the Destroy workflow also removes a manual run, and `terraform destroy` on the laptop also removes a run from GitHub. Never use both ways at the same time.

<br>

## Before you start

- **Part A exists:** the platform, the access and the four secrets of the [platform set-up](runbook_part_a_platform_setup.md).
- **Two ways to start a run:** the browser needs no extra tool. The commands with `gh` need the [GitHub CLI](https://cli.github.com/), signed in with `gh auth login`.
- **Folder:** every command runs in the **repository root**.
- **Your values in capitals:** a word such as `YOUR_PROJECT_ID` stands for your own value. Replace the whole word.

**Check the billing:** in the Console, open **Billing → Overview**. Check that billing is active and, on a Free Trial, that the credit is still valid.

**Set the project ID once,** for parts 3 and 5:

```bash
GCP_PROJECT_ID=YOUR_PROJECT_ID
echo "$GCP_PROJECT_ID"
```

Expected: your project ID. In a new terminal, set it again.

<br>

## 1. Before the first run

### 1.1 The workflows on `main`

GitHub offers **Run workflow** only when the workflow file is on the default branch. Merge the branch that adds `deploy_gcp.yml` and `destroy_gcp.yml` into `main` and push it.

Expected: **Actions** lists **Deploy to GCP** and **Destroy on GCP**, and the page of each one shows **Run workflow**.

**After that, a run can start from any branch on GitHub.** It uses the workflow and the code of the branch you choose, not those of `main`.

### 1.2 The app proxy

The browser checks in part 3 need the component `cloud-run-proxy` on the laptop. Install it with [step 1.6 of the manual runbook](../manual/runbook_part_b_deployment.md#16-install-the-cloud-run-proxy-component).

<br>

## 2. Run the Deploy workflow

### 2.1 Start it

**The cost starts here.** In the browser: **Actions → Deploy to GCP → Run workflow**, choose the branch and click **Run workflow**.

Or with `gh`:

```bash
gh workflow run deploy_gcp.yml --ref main
```

### 2.2 Watch it

In the browser, open the new run, then the job `deploy`. Each step opens to its log. Or with `gh`, choose the run from the list:

```bash
gh run watch
```

Expected: every step succeeds. Cloud SQL alone takes about 10 minutes. The steps show:

| Step                                        | Expected in the log                                                                   |
| ------------------------------------------- | ------------------------------------------------------------------------------------- |
| **Create the registry only**                | `Apply complete! Resources: 1 added, 0 changed, 0 destroyed.`                         |
| **Plan the rest**                           | `Plan: 10 to add, 0 to change, 0 to destroy.`                                         |
| **Create the rest**                         | `Apply complete! Resources: 10 added, 0 changed, 0 destroyed.`                        |
| **Check that the app is private**           | `403` without a token, `200` with one                                                 |
| **Create the schema and seed the database** | 12 `CREATE TABLE` lines, 12 `COPY <n>` lines and 7 `setval` results                   |
| **Check the API**                           | `/api/me: 401`, `/api/unknown: 404`, `/api/blog: 200` and 13 posts                    |

The page of the run shows the same results in its summary.

### 2.3 Deploy again (optional)

A second Deploy run while the app is up is safe:

- **From the same commit:** no resource changes, the image is not built again and the seed is skipped.
- **From another commit:** a new image is pushed and Cloud Run starts it. The data stays; a changed schema or seed is not loaded, so run the Destroy workflow first for that.

<br>

## 3. Check the app in the browser

The app is private, so the laptop opens it through the app proxy. Leave this running in a terminal:

```bash
gcloud auth login
gcloud run services proxy content-hub-dev-app --region=europe-west1 --project="$GCP_PROJECT_ID" --port=8080
```

Expected: it prints the local address, `http://127.0.0.1:8080`. Use `http://localhost:8080` in the browser.

Then follow the table in [step 4.3 of the manual runbook](../manual/runbook_part_b_deployment.md#43-the-browser): log in, create, edit and delete a post, then log out. If a request answers `403`, see [its step 4.1](../manual/runbook_part_b_deployment.md#41-start-the-app-proxy).

When you are done, press Ctrl+C in the terminal.

<br>

## 4. Run the Destroy workflow

Run it after every Deploy run, also after a failed one: the resources cost money until it succeeds. It asks for no confirmation, and the posts you created in the browser are lost.

### 4.1 Start it

In the browser: **Actions → Destroy on GCP → Run workflow**, choose the branch of the Deploy run and click **Run workflow**.

Or with `gh`:

```bash
gh workflow run destroy_gcp.yml --ref main
```

### 4.2 Watch it

As in [step 2.2](#22-watch-it); the job is `destroy`. Expected: every step succeeds, and the steps show:

| Step                                         | Expected in the log                            |
| -------------------------------------------- | ---------------------------------------------- |
| **Destroy every resource of this app**       | `Destroy complete! Resources: 11 destroyed.`   |
| **Check that the state is empty**            | `Resources left in the state: none`            |
| **Check that no Cloud SQL instance is left** | `Cloud SQL instances left: none`               |

Part A stays. The next Deploy run creates a new instance and loads the seed again.

<br>

## 5. Keep the records

GitHub deletes the logs of a run after 90 days by default. To keep the proof of a run, save a screenshot and a log of each workflow in `docs/real_run_gcp/github_actions/`.

### 5.1 The screenshots

Save the page of each job, with every step in green: `run_deploy.png` for the job `deploy` and `run_destroy.png` for the job `destroy`.

### 5.2 The logs

In the browser, open the job, then the gear icon at the upper right of the log, then **Download log archive**. Or with `gh`, for the newest successful run of each workflow:

```bash
mkdir -p .build/real-run
for name in deploy destroy; do
  run_id="$(gh run list --workflow="${name}_gcp.yml" --status=success --limit=1 --json databaseId --jq '.[0].databaseId')"
  gh run view "$run_id" --log | sed -e 's/\xEF\xBB\xBF//g' -e 's/\x1b\[[0-9;]*m//g' > ".build/real-run/run_$name.txt"
done
wc -l .build/real-run/run_*.txt
```

Expected: two files with more than 0 lines. `sed` removes the colour codes and the byte order marks.

### 5.3 Check before you publish

GitHub hides the secrets and the project number as `***`, and the workflows replace the service URL and the `etag` values. Search for the private values anyway:

```bash
PROJECT_NUMBER="$(gcloud projects describe "$GCP_PROJECT_ID" --format='value(projectNumber)')"
grep -c -e "$GCP_PROJECT_ID" -e "$PROJECT_NUMBER" -e '\.run\.app' -e 'cHJvamVjdHMv' .build/real-run/run_*.txt
```

Expected: `0` for each file. The last pattern is `projects/` in base64, the form in which an `etag` holds the project ID. If both show `0`, copy the files:

```bash
mkdir -p docs/real_run_gcp/github_actions
cp .build/real-run/run_deploy.txt .build/real-run/run_destroy.txt docs/real_run_gcp/github_actions/
```

<br>

## 6. When a run fails

Read the log of the failed step first. A failed Deploy run leaves what it created, so the cost goes on until [part 4](#4-run-the-destroy-workflow) has succeeded.

| Symptom                                             | Cause                                                                                | Fix                                                                                                                                                             |
| --------------------------------------------------- | ------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Sign in to GCP** fails                            | The access is newer than 5 minutes, or a secret holds a wrong value                  | Wait, compare the secrets with [step 4.1 of the platform set-up](runbook_part_a_platform_setup.md#41-find-the-four-values), then start a new run                |
| A step fails with `403` and the name of a permission | The deployer lacks a role, or a new role has not taken effect yet                   | Wait 5 minutes and start a new run. If it fails again, add the role to `DEPLOYER_ROLES` in the access script, run the script again and wait                      |
| **Create the rest** fails                           | The error is in the log; for Cloud Run, also in the step with the app's logs         | Run the Destroy workflow before the next Deploy run (see below)                                                                                                  |
| `Error acquiring the state lock`                    | Another run still uses the state, or a cancelled run left its lock                   | Wait for the other run. If none is active, remove the lock (see below)                                                                                           |
| **Check that no Cloud SQL instance is left** fails  | An instance exists outside the Terraform state                                       | Delete the instance that the log names in the Console, under **SQL**                                                                                             |
| The Destroy workflow fails on a resource            | The error is in the log                                                              | Start it again. If it fails again, run [part 5 of the manual runbook](../manual/runbook_part_b_deployment.md#5-remove-everything) on the laptop, after its part 1 |

- **Why Destroy after a failed Create the rest:** each run generates a new database password. If a run stops between the database user and the secret, the next run could give them different passwords, and the app could not connect.
- **Remove a lock:** on the laptop, after steps [1.1 to 1.3 of the manual runbook](../manual/runbook_part_b_deployment.md#1-before-the-first-run). The error message shows the lock's ID.

  ```bash
  terraform -chdir=terraform/gcp/envs/dev force-unlock YOUR_LOCK_ID
  ```

- **Avoid the lock:** do not cancel a run while Terraform works; let it finish, then run the Destroy workflow.
