# Runbook: deploy to GCP and remove it again

> The commands of one run, in order. The reasons behind each step are in [info_runbook_gcp.md](notes/info_runbook_gcp.md), under the same step numbers. The design is in [cloud_architecture_gcp.md](cloud_architecture_gcp.md), the phases in [evolution_roadmap_deployment_gcp.md](claude/evolution_roadmap_deployment_gcp.md). The commands change a real GCP project and cost money; the maintainer runs them by hand.

| Part                                               | When                            | Cost                                  |
| -------------------------------------------------- | ------------------------------- | ------------------------------------- |
| [Before you start](#before-you-start)              | Every run                       | None                                  |
| [1. Before the first run](#1-before-the-first-run) | Once per laptop and project     | None                                  |
| [2. Deploy](#2-deploy)                             | Every run                       | Cloud SQL is charged from step 2.6 on |
| [3. Schema and seed](#3-schema-and-seed)           | Every run, after a new instance | Included in the Cloud SQL cost        |
| [4. Check the app](#4-check-the-app)               | Every run                       | Cloud Run stays in the free tier      |
| [5. Remove everything](#5-remove-everything)       | At the end of every run         | Stops the cost                        |

<br>

## Before you start

- **Folder:** every command runs in the **repository root**; `terraform -chdir=terraform/gcp/envs/dev` runs Terraform in the environment folder.
- **Docker Desktop running:** start it before step 1.5, and keep it running for steps 2.5 and 3.3.
- **Two terminals:** the first one runs every step. The second one runs only the proxies: the Auth Proxy in part 3, the app proxy in part 4.
- **Records:** terminal output goes to the git-ignored `.build/real-run/`, screenshots to `.build/real-run/screenshots/`. After each recorded command, `echo "${PIPESTATUS[0]}"` prints `0` on success.
- **Never record a secret:** the database password (step 3.2) and the identity token (step 2.8) are never traced or captured.
- **Before publishing:** hide the project ID, the project number, your email, the billing account ID and the service URL.
- **Your values in capitals:** a word such as `YOUR_PROJECT_ID` stands for your own value. Replace the whole word, and type no `<` or `>`: bash reads them as redirections.

**Set the project ID once:** in the first terminal, at the start of every run. Find the ID in the `PROJECT_ID` column of the list, then store it in a shell variable:

```bash
gcloud projects list
PROJECT_ID=YOUR_PROJECT_ID
echo "$PROJECT_ID"
```

Expected: your project ID. Every command with `--project="$PROJECT_ID"` reads it from there, so you type the ID only once.

**Shell variables:** they live only in the terminal that sets them. In a new terminal, set them again.

| Variable      | Set in           | Holds                                                               |
| ------------- | ---------------- | ------------------------------------------------------------------- |
| `IMAGE`       | Step 2.5         | The full image name, read from the output `registry_uri`            |
| `SERVICE_URL` | Step 2.8         | The Cloud Run URL, read from the output `service_url`               |
| `PROJECT_ID`  | Before you start | The project ID, typed once; step 4.1 sets it in the second terminal |
| `DB_PASSWORD` | Step 3.2         | The database password; removed again in step 3.5                    |

**Screenshots:** three of the app in the browser, and one optional of the Console; the terminal records cover the rest.

| File                 | Step           | Shows                                                       |
| -------------------- | -------------- | ----------------------------------------------------------- |
| `s4_blog.png`        | 4.3            | The React app on Cloud Run, with the seed posts             |
| `s4_mock_login.png`  | 4.3            | The mock login in the Swagger UI: `200` with Martha Lindley |
| `s4_post_new.png`    | 4.3            | A post created in the browser: login and writing work       |
| `s4_run_metrics.png` | 4.4 (optional) | The Cloud Run metrics, with the requests of the checks      |

<br>

## 1. Before the first run

Skip a step that is already done; each one is safe to run again.

### 1.1 Log in twice

```bash
gcloud auth login
gcloud auth application-default login
```

If both logins ran for an earlier project, check them instead:

```bash
gcloud auth list
gcloud auth application-default print-access-token > /dev/null && echo "ADC ok"
```

Expected: your account with a `*` (active), then `ADC ok`. If either one fails, run that login again.

**Why:** [1.1](notes/info_runbook_gcp.md#11-log-in-twice)

### 1.2 Part A request: two more APIs

Check first; they may be enabled already:

```bash
gcloud services list --enabled --project="$PROJECT_ID" | grep -E 'sqladmin|secretmanager'
```

Expected: two lines, each with the API name and its title:

```text
secretmanager.googleapis.com         Secret Manager API
sqladmin.googleapis.com              Cloud SQL Admin API
```

If a line is missing, enable both, then check again:

```bash
gcloud services enable sqladmin.googleapis.com secretmanager.googleapis.com --project="$PROJECT_ID"
```

**Why:** [1.2](notes/info_runbook_gcp.md#12-part-a-request-two-more-apis)

### 1.3 Local values

Copy the two `.example` files and replace the placeholders. Both copies are git-ignored. `-n` never overwrites a copy that already exists.

```bash
cp -n terraform/gcp/envs/dev/terraform.tfvars.example terraform/gcp/envs/dev/terraform.tfvars
cp -n terraform/gcp/envs/dev/backend.hcl.example terraform/gcp/envs/dev/backend.hcl
```

| File               | Holds                                                       | Read by                      |
| ------------------ | ----------------------------------------------------------- | ---------------------------- |
| `terraform.tfvars` | `image_tag` (set in step 2.2) and `project_id`              | `terraform plan` and `apply` |
| `backend.hcl`      | `bucket = "YOUR_PROJECT_ID-tfstate"`, Part A's state bucket | `terraform init`             |

### 1.4 Connect Terraform to the state bucket

```bash
terraform -chdir=terraform/gcp/envs/dev init -backend-config=backend.hcl
```

Expected: `Terraform has been successfully initialized!` A first run also prints `Successfully configured the backend "gcs"!`.

If it fails with `Backend configuration changed`, `backend.hcl` differs from the last `init`; usually it still holds the placeholder. Put the real bucket back and run `init` again.

**Why:** [1.4](notes/info_runbook_gcp.md#14-connect-terraform-to-the-state-bucket)

### 1.5 Let Docker push to Artifact Registry

Start Docker Desktop first, then wait about 30 seconds for its engine. `configure-docker` asks for confirmation; answer `Y`. Then check that the Docker engine answers.

```bash
systemctl --user start docker-desktop
gcloud auth configure-docker europe-west1-docker.pkg.dev
docker info --format '{{.ServerVersion}}'
```

Expected: `Docker configuration file updated.` (or `gcloud credential helpers already registered correctly.`), then a version number. A `500 Internal Server Error` means that Docker Desktop's engine is not running; restart it with `systemctl --user restart docker-desktop`. A `failed to connect to the docker API ... no such file or directory` means that Docker Desktop is not started yet, or its engine is still starting; wait, then run `docker info` again.

**Why:** [1.5](notes/info_runbook_gcp.md#15-let-docker-push-to-artifact-registry)

### 1.6 Install the Cloud SQL Auth Proxy

The proxy is one file in `~/.local/bin/`. It stays installed after the run; `destroy` removes only the cloud resources. Check first; it may be installed already:

```bash
cloud-sql-proxy --version
```

If it prints `cloud-sql-proxy version 2.28.0+linux.amd64`, skip the rest of this step. If it says `command not found`, install it. The install does not detect an existing copy: `curl` downloads the file again and overwrites it.

```bash
mkdir -p ~/.local/bin
curl -o ~/.local/bin/cloud-sql-proxy https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.28.0/cloud-sql-proxy.linux.amd64
chmod +x ~/.local/bin/cloud-sql-proxy
cloud-sql-proxy --version
```

Expected: `cloud-sql-proxy version 2.28.0+linux.amd64`. If it says `command not found`, log out and in again.

To remove the proxy from the laptop later, run `rm ~/.local/bin/cloud-sql-proxy`.

**Why:** [1.6](notes/info_runbook_gcp.md#16-install-the-cloud-sql-auth-proxy)

### 1.7 Install the Cloud Run proxy component

`gcloud run services proxy` (step 4.1) needs the component `cloud-run-proxy`. Check first; it may be installed already:

```bash
gcloud components list --only-local-state 2>/dev/null | grep cloud-run-proxy || dpkg -l google-cloud-cli-cloud-run-proxy 2>/dev/null | grep '^ii'
```

Expected: one line that names `cloud-run-proxy`. If nothing prints, install it the way `gcloud` was installed:

- **With apt** (`gcloud` from `/usr/bin/gcloud`): the component manager is turned off, so apt installs the component. It asks for your sudo password.

  ```bash
  sudo apt-get install google-cloud-cli-cloud-run-proxy
  ```

- **With the archive from Google:** `gcloud components install cloud-run-proxy`.

Like the Auth Proxy, it stays on the laptop for later runs.

### 1.8 Create the records folder

```bash
mkdir -p .build/real-run/screenshots
git check-ignore .build/real-run
```

Expected: `.build/real-run`, so git will not track it.

<br>

## 2. Deploy

### 2.1 Billing

In the Console, open **Billing → Overview** and check that billing is active and, on a Free Trial, that the credit is still valid. Part A's budget alerts at 50 % and 90 % are expected while Cloud SQL runs.

**Console:** Ctrl+click a printed link to open it.

```bash
echo "https://console.cloud.google.com/billing?project=$PROJECT_ID"
```

Expected: the billing account linked to the project.

### 2.2 Image tag

Deploy from `feature/gcp-deployment`, up to date and with a clean working tree. Do not commit during the run.

```bash
git pull
git status --short
git rev-parse --short HEAD
```

Expected: `Already up to date.`, then nothing from `git status`, then the short hash. Put the hash into `terraform/gcp/envs/dev/terraform.tfvars`, for example `image_tag = "a1b2c3d"`.

**Why:** [2.2](notes/info_runbook_gcp.md#22-image-tag)

### 2.3 Plan

```bash
( set -x; terraform -chdir=terraform/gcp/envs/dev plan -no-color ) 2>&1 | tee .build/real-run/s2.3_plan.txt
echo "${PIPESTATUS[0]}"
```

Expected: `Plan: 11 to add, 0 to change, 0 to destroy.`, then `0`. Any `destroy` or a different number: stop and check.

**Why:** [2.3](notes/info_runbook_gcp.md#23-plan)

### 2.4 Create the registry only

Answer `yes` when the plan shows `1 to add`.

```bash
( set -x; terraform -chdir=terraform/gcp/envs/dev apply -no-color -target=module.content_hub.google_artifact_registry_repository.app ) 2>&1 | tee .build/real-run/s2.4_apply_registry.txt
echo "${PIPESTATUS[0]}"
```

Expected: the warnings "Resource targeting is in effect" and "Applied changes may be incomplete", then `Apply complete! Resources: 1 added, 0 changed, 0 destroyed.` and the output `registry_uri`.

**Console:** Ctrl+click a printed link to open it.

```bash
echo "https://console.cloud.google.com/artifacts?project=$PROJECT_ID"
```

Expected: the repository `content-hub-dev-app` in `europe-west1`, still empty.

**Why:** [2.4](notes/info_runbook_gcp.md#24-create-the-registry-only)

### 2.5 Build and push the image

Replace `YOUR_IMAGE_TAG` with the hash from step 2.2.

```bash
IMAGE="$(terraform -chdir=terraform/gcp/envs/dev output -raw registry_uri)/content-hub:YOUR_IMAGE_TAG"
echo "$IMAGE"
docker build --platform linux/amd64 -t "$IMAGE" .
( set -x; docker push "$IMAGE" ) 2>&1 | tee .build/real-run/s2.5_push.txt
echo "${PIPESTATUS[0]}"
```

Expected: every layer shows `Pushed`, and the last line is `YOUR_IMAGE_TAG: digest: sha256:... size: ...`. The output shows no progress bars, so a large layer can stay at `Waiting` for a minute.

**It hangs** (no new line for 3 minutes, and `docker info` answers `500`): press Ctrl+C, then try the two fixes in order.

1. **One upload at a time:** in Docker Desktop, open **Settings → Docker Engine**. If the JSON has no `"max-concurrent-uploads": 1`, add it and click **Apply & restart**. Then push again; layers already uploaded show `Layer already exists`.
2. **The classic image store:** if the setting is already there and the push still hangs on one layer, open **Settings → General**, turn off **Use containerd for pulling and storing images** and click **Apply & restart**. Wait until `docker info` prints a version, then build and push again; the classic store does not hold the image yet. Turn the setting back on after the run if you use it elsewhere.

   ```bash
   docker build --platform linux/amd64 -t "$IMAGE" .
   ( set -x; docker push "$IMAGE" ) 2>&1 | tee -a .build/real-run/s2.5_push.txt
   echo "${PIPESTATUS[0]}"
   ```

**Console:** Ctrl+click a printed link to open it.

```bash
echo "https://console.cloud.google.com/artifacts/docker/$PROJECT_ID/europe-west1/content-hub-dev-app?project=$PROJECT_ID"
```

Expected: the image `content-hub` with the tag from step 2.2.

**Why:** [2.5](notes/info_runbook_gcp.md#25-build-and-push-the-image)

### 2.6 Create the rest

**The cost starts here.** Cloud SQL takes about 10 minutes. Answer `yes` when the plan shows `10 to add`.

```bash
( set -x; date -u; terraform -chdir=terraform/gcp/envs/dev apply -no-color ) 2>&1 | tee .build/real-run/s2.6_apply.txt
echo "${PIPESTATUS[0]}"
```

Expected: `Apply complete! Resources: 10 added, 0 changed, 0 destroyed.`, then the three outputs: `registry_uri`, `service_url` and `sql_connection_name`.

- **It fails on a permission (`403`):** wait a few minutes, then run the same command again with `tee -a`.
- **It fails on Cloud Run:** do not run it again; read the logs (step 2.9).

**Console:** Ctrl+click a printed link to open it.

```bash
echo "https://console.cloud.google.com/sql/instances?project=$PROJECT_ID"
echo "https://console.cloud.google.com/run?project=$PROJECT_ID"
echo "https://console.cloud.google.com/security/secret-manager/secrets?project=$PROJECT_ID"
echo "https://console.cloud.google.com/iam-admin/serviceaccounts?project=$PROJECT_ID"
```

Expected, one line per link: the instance `content-hub-dev-db-...`, the service `content-hub-dev-app`, the secret `content-hub-dev-database-url` and the service account `content-hub-dev-app`.

**Why:** [2.6](notes/info_runbook_gcp.md#26-create-the-rest)

### 2.7 No drift

```bash
( set -x; terraform -chdir=terraform/gcp/envs/dev plan -no-color ) 2>&1 | tee .build/real-run/s2.7_plan_after_apply.txt
echo "${PIPESTATUS[0]}"
```

Expected: `No changes. Your infrastructure matches the configuration.`

**Why:** [2.7](notes/info_runbook_gcp.md#27-no-drift)

### 2.8 The app answers, but only to you

Until part 3, every `/api` route that reads the database answers `500`; `/docs` does not need the database. The first request can take about 10 seconds (a cold start).

```bash
SERVICE_URL=$(terraform -chdir=terraform/gcp/envs/dev output -raw service_url)
echo "$SERVICE_URL"
( set -x; curl -sS -o /dev/null -w '%{http_code}\n' "$SERVICE_URL/docs" ) 2>&1 | tee .build/real-run/s2.8_docs.txt
curl -sS -i -H "Authorization: Bearer $(gcloud auth print-identity-token)" "$SERVICE_URL/docs" 2>&1 | head -n 12 | tee -a .build/real-run/s2.8_docs.txt
```

Expected: first `403`, because a request without an identity is refused; then `HTTP/2 200`, `content-type: text/html` and the start of the Swagger UI's HTML. The second command is not traced, so the token stays out of the record.

**Why:** [2.8](notes/info_runbook_gcp.md#28-the-app-answers-but-only-to-you)

### 2.9 The start-up in the logs

Replace `YOUR_DATE` with the date of the run, for example `2026-12-20`, and keep the `T00:00:00Z` after it. Cloud Logging keeps the entries of earlier runs, and every run's service has the same name.

```bash
( set -x; gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="content-hub-dev-app" AND timestamp>="YOUR_DATET00:00:00Z"' \
  --project="$PROJECT_ID" --limit=30 --format='value(timestamp, textPayload)' ) 2>&1 | tee .build/real-run/s2.9_run_logs.txt
```

Expected, newest lines first, all from today: the `GET /docs` request from step 2.8 with `200 OK`, `Application startup complete.`, `Waiting for application startup.` and `Started server process [1]`. Some lines are empty. The refused request of step 2.8 does not reach the app, so it has no app log line.

**Console:** Ctrl+click a printed link to open it.

```bash
echo "https://console.cloud.google.com/run/detail/europe-west1/content-hub-dev-app/logs?project=$PROJECT_ID"
```

Expected: the same start-up lines as in the terminal, in the **Logs** tab of the service.

**Why:** [2.9](notes/info_runbook_gcp.md#29-the-start-up-in-the-logs)

<br>

## 3. Schema and seed

### 3.1 Start the Auth Proxy

In the **second terminal**, in the repository root:

```bash
cloud-sql-proxy --port 5433 "$(terraform -chdir=terraform/gcp/envs/dev output -raw sql_connection_name)"
```

Expected: `Listening on 127.0.0.1:5433`, then `The proxy has started successfully and is ready for new connections!` Leave it running.

**Why:** [3.1](notes/info_runbook_gcp.md#31-start-the-auth-proxy)

### 3.2 Read the database password

In the **first terminal**. Not recorded: no `set -x` and no `tee`.

```bash
DB_PASSWORD=$(gcloud secrets versions access latest --secret=content-hub-dev-database-url --project="$PROJECT_ID" | sed -E 's|^postgres://[^:]+:([^@]+)@.*|\1|')
echo ${#DB_PASSWORD}
```

Expected: `32`, the password length. `0` means that `PROJECT_ID` is empty; set it again as in [Before you start](#before-you-start).

**Why:** [3.2](notes/info_runbook_gcp.md#32-read-the-database-password)

### 3.3 Run the schema, then the seed

With **Docker Desktop**:

```bash
docker run --rm -e PGPASSWORD="$DB_PASSWORD" \
  -v "$PWD/db/init:/init:ro" -v "$PWD/db/seed:/seed:ro" \
  postgres:18.7 psql "host=host.docker.internal port=5433 user=content_hub dbname=content_hub" \
  -v ON_ERROR_STOP=1 -f /init/01-schema.sql -f /init/02-seed.sql 2>&1 | tee .build/real-run/s3.3_seed.txt
echo "${PIPESTATUS[0]}"
```

With **Docker Engine**, use `--network host` and `host=127.0.0.1` instead (not tested).

Expected: 12 `CREATE TABLE` lines, 12 `COPY <n>` lines (190 rows), 7 `setval` results, no `ERROR`, then `0`.

If it stops with an `ERROR`, do not run it again: the tables created before the error already exist.

**Why:** [3.3](notes/info_runbook_gcp.md#33-run-the-schema-then-the-seed)

### 3.4 Look at the tables in Cloud SQL Studio (optional)

Cloud SQL Studio is the query editor in the Console. The **Databases** page lists only the database, not its tables.

1. In the **first terminal**, print the password from step 3.2. Not recorded: no `set -x` and no `tee`.

   ```bash
   echo "$DB_PASSWORD"
   ```

   `echo ${#DB_PASSWORD}` in step 3.2 prints only the length; this prints the 32 characters themselves. Copy them, then run `clear`.

2. Open the instance list, click the instance `content-hub-dev-db-...`, then **Cloud SQL Studio** in the left menu.

   ```bash
   echo "https://console.cloud.google.com/sql/instances?project=$PROJECT_ID"
   ```

3. Log in with the database `content_hub`, the user `content_hub`, built-in authentication and the copied password.
4. The Explorer lists the 12 tables under the schema `public`. Run a query to check the seed:

   ```sql
   SELECT count(*) FROM post;
   ```

   Expected: `13`. The Explorer shows only the tables and their columns; a query shows the rows. Click **Untitled query**, type the query, then **Run**:

   ```sql
   SELECT id, title, published_on FROM post ORDER BY id;
   ```

   Expected: 13 rows in the **Results** grid, ids 1 to 13.

- **Read only:** change nothing here; the checks in part 4 expect the seed as it is.
- **It asks to enable an API:** stop. Enabling a service is a Part A request, not a step of this run.

**Why and more queries:** [3.4](notes/info_runbook_gcp.md#34-look-at-the-tables-in-cloud-sql-studio)

### 3.5 Stop the Auth Proxy and forget the password

1. In the second terminal, press Ctrl+C.
2. In the first terminal:

   ```bash
   unset DB_PASSWORD
   clear
   ```

<br>

## 4. Check the app

### 4.1 Start the app proxy

In the **second terminal**, in the repository root. It needs the component from step 1.7; without it, `gcloud` asks to install it and, with an apt install, stops with `component manager is disabled`.

```bash
PROJECT_ID=$(terraform -chdir=terraform/gcp/envs/dev output -raw sql_connection_name | cut -d: -f1)
gcloud run services proxy content-hub-dev-app --region=europe-west1 --project="$PROJECT_ID" --port=8080
```

Expected: it keeps running and prints the local address, `http://127.0.0.1:8080`. Leave it running. Every check below uses `http://localhost:8080`.

**A request answers `403`:** your project role lacks the permission to call the service. Stop the proxy, grant yourself the Cloud Run Invoker role on this one service, and start the proxy again. The grant is removed with the service in step 5.1.

```bash
gcloud run services add-iam-policy-binding content-hub-dev-app --region=europe-west1 --project="$PROJECT_ID" --member=user:YOUR_EMAIL --role=roles/run.invoker
```

**Why:** [4.1](notes/info_runbook_gcp.md#41-start-the-app-proxy)

### 4.2 The API

In the **first terminal**:

```bash
( set -x; for path in /api/blog /api/me /api/unknown; do curl -sS -i -w '\n' "http://localhost:8080$path"; done ) 2>&1 | tee .build/real-run/s4_api_checks.txt
```

| Request        | Expected                                |
| -------------- | --------------------------------------- |
| `/api/blog`    | `200` with the 13 seed posts            |
| `/api/me`      | `401` with `{"detail":"Not signed in"}` |
| `/api/unknown` | `404` with `{"detail":"Not Found"}`     |

**Why:** [4.2](notes/info_runbook_gcp.md#42-the-api)

### 4.3 The browser

Every address below starts with `http://localhost:8080`, the app proxy.

| Step | Action                                                                             | Expected                                              | Screenshot          |
| ---- | ---------------------------------------------------------------------------------- | ----------------------------------------------------- | ------------------- |
| 1    | Open `/blog`                                                                       | The seed posts, newest first                          | `s4_blog.png`       |
| 2    | Open `/blog/1` and press F5                                                        | The post, not a `404`                                 |                     |
| 3    | Open `/docs`                                                                       | The Swagger UI                                        |                     |
| 4    | **POST /api/mock-login** → **Try it out**, body `{ "person_id": 1 }` → **Execute** | `200` with `{"id": 1, "full_name": "Martha Lindley"}` | `s4_mock_login.png` |
| 5    | **GET /api/me** → **Try it out** → **Execute**                                     | `200` with the same person                            |                     |
| 6    | DevTools (F12) → **Application → Storage → Cookies** → `http://localhost:8080`     | `session_id` with ✓ **HttpOnly**, ✓ **Secure**, `Lax` |                     |
| 7    | At `/blog`, click **Add new post**, fill in the form and save                      | The new post at `/blog/14`                            | `s4_post_new.png`   |
| 8    | **Edit** the post, change the title and save                                       | The new title                                         |                     |
| 9    | **Delete** the post and confirm                                                    | Back at `/blog`; the post is gone                     |                     |
| 10   | In `/docs`: **POST /api/mock-logout** → **Execute**                                | `204`                                                 |                     |
| 11   | **GET /api/me** → **Execute**                                                      | `401` with `{"detail": "Not signed in"}`              |                     |

**Logged out after a pause:** after about 15 minutes without a request, Cloud Run scales to zero and the mock sessions are gone. Log in again (step 4).

**Why:** [4.3](notes/info_runbook_gcp.md#43-the-browser)

### 4.4 Look at the metrics in the Console (optional)

1. Open the service list and click the service `content-hub-dev-app`.

   ```bash
   echo "https://console.cloud.google.com/run?project=$PROJECT_ID"
   ```

2. Open **Observability → Metrics** and set the time range to **Last 3 hours**.

Expected: **Request count**, **Container instance count** and **Billable container instance time** show peaks at the time of the checks in 4.2 and 4.3. **Container instance count** drops back to 0 between the checks: Cloud Run scales to zero. Screenshot: `s4_run_metrics.png`.

- **No data yet:** the charts can lag a few minutes behind the requests. Refresh the page.
- **Mask:** the service URL in the header holds the project number. Hide it before you share the screenshot.

### 4.5 Stop the app proxy

In the second terminal, press Ctrl+C.

<br>

## 5. Remove everything

### 5.1 Destroy every resource of this app

Answer `yes` when the plan shows `11 to destroy`. Part A stays up.

```bash
( set -x; date -u; terraform -chdir=terraform/gcp/envs/dev destroy -no-color ) 2>&1 | tee .build/real-run/s5.1_destroy.txt
echo "${PIPESTATUS[0]}"
```

Expected: `Destroy complete! Resources: 11 destroyed.`

If it fails on one resource, stop and read the error: the remaining resources keep running and costing money.

**Console:** open the links of steps 2.4 and 2.6 again. Expected: none of them shows a resource of this app; Part A's resources stay.

**Why:** [5.1](notes/info_runbook_gcp.md#51-destroy-every-resource-of-this-app)

### 5.2 No instance left

```bash
( set -x; gcloud sql instances list --project="$PROJECT_ID" ) 2>&1 | tee .build/real-run/s5.2_after_destroy.txt
```

Expected: `Listed 0 items.` In a new terminal, set `PROJECT_ID` first, as in [Before you start](#before-you-start); the outputs are gone after `destroy`.

- **Never `gcloud projects delete`:** it removes Part A and the pipeline's state with it.
- **The next run:** gets a new instance name and needs part 3 again.

**Why:** [5.2](notes/info_runbook_gcp.md#52-no-instance-left)
