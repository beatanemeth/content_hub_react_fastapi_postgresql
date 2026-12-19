# Runbook explained: the reasons behind each step

> The reasons behind the steps of [runbook_gcp.md](../runbook_gcp.md). The headings use the runbook's step numbers; steps that need no explanation are left out.

<br>

## Google Cloud services used in this project

| Service               | Created by               | Used for                                                                                                   |
| --------------------- | ------------------------ | ---------------------------------------------------------------------------------------------------------- |
| **Cloud Billing**     | Part A                   | The billing account (or the Free Trial credit) and the budget alerts at 50 % and 90 %                      |
| **Cloud Storage**     | Part A                   | The state bucket `<project-id>-tfstate`; this app's state is under the prefix `content-hub-dev`            |
| **IAM**               | This app (`iam.tf`)      | The service account `content-hub-dev-app`, with the **Cloud SQL Client** role and access to the one secret |
| **Artifact Registry** | This app (`registry.tf`) | The Docker repository that stores the image you push in step 2.5                                           |
| **Cloud SQL**         | This app (`sql.tf`)      | The PostgreSQL 18 instance, the database `content_hub` and its user                                        |
| **Secret Manager**    | This app (`secrets.tf`)  | The secret `content-hub-dev-database-url`, which holds `DATABASE_URL` with the generated password          |
| **Cloud Run**         | This app (`run.tf`)      | Runs the container; private, so every request must carry the identity of someone allowed to call it        |
| **Cloud Logging**     | Automatic                | Collects what the container prints, such as `Application startup complete` (step 2.9)                      |

Two programs on your laptop are not services: the Cloud SQL Auth Proxy (step 1.6) and the app proxy, `gcloud run services proxy` (step 4.1).

<br>

## How to run the commands

Every command works from the repository root:

- **`-chdir` moves Terraform, not the shell:** Terraform switches into `terraform/gcp/envs/dev` before it does anything, so it finds `main.tf`, `terraform.tfvars`, `backend.hcl` and `.terraform/` there.
- **The rest stays in the root:** `| tee .build/real-run/...` writes to the root's `.build/`, `docker build ... .` uses the root as the build context, and `-v "$PWD/db/init:..."` uses the root's `db/`.

The Terraform outputs are gone after `destroy`. So step 5.2 uses `PROJECT_ID` as typed at the start of the run, not an output.

<br>

## Records of the run

Two kinds of record prove the deployment together: **terminal output** saved as text files, and two **screenshots** of the app in the browser, which the terminal cannot show.

- **Save first to `.build/real-run/`:** the folder is git-ignored, so nothing is published by accident. After the run, only cleaned copies go to `docs/real_run_gcp/manual/` (text, with a README table: file, what it shows, command) and its `screenshots/` folder.
- **`2>&1 | tee <file>`:** the output still shows on screen and is also written to the file; the `yes` prompt of `apply` and `destroy` still works. `tee -a` appends. `-no-color` keeps colour codes out of Terraform's files.
- **`( set -x; ... )`:** the shell writes each command, with a `+` in front, before it runs it, so the file holds the command as well as its output. Variables appear with their real values, so a command that holds a secret is never traced: the identity token in step 2.8 and the password in part 3.
- **Did the command succeed?** With `| tee`, the shell reports the result of `tee`. `echo "${PIPESTATUS[0]}"` right after prints the command's own result: `0` means success.
- **Hide before publishing:** the project ID, the project number, your email, the billing account ID and the service URL. In text files, replace them with `<project-id>`, `<project-number>`, `<email>`, `<billing-account-id>` and `<service-url>`; in screenshots, cover them. Part A's project stays up after the run, so its ID stays private too.

<br>

## 1. Before the first run

### 1.1 Log in twice

The first login is for `gcloud`, the second for Terraform and the Auth Proxy (Application Default Credentials). Both are saved in `~/.config/gcloud/` and are not tied to one project.

### 1.2 Part A request: two more APIs

[Part A](../cloud_architecture_gcp.md#part-a)'s `scripts/bootstrap.sh` enables `run`, `artifactregistry` and `iam`, but not these two:

- **Cloud SQL Admin API** (`sqladmin`): Terraform uses it to create and delete the instance; the Auth Proxy uses it to find the instance.
- **Secret Manager API** (`secretmanager`): it stores the secret that holds `DATABASE_URL`.

An API stays enabled after `destroy`, so after the first run both are already on. Enabling only adds to the project, so it is a request to Part A that this repository may make by hand.

### 1.4 Connect Terraform to the state bucket

- **Downloads the providers** (`google` and `random`) into `.terraform/`. The committed lock file decides their exact versions.
- **Connects to the state bucket:** Terraform reads and writes its state in `gs://<project-id>-tfstate/content-hub-dev/`, not in a local file. Other states in the same bucket stay apart under their own prefixes.

### 1.5 Let Docker push to Artifact Registry

The command adds `gcloud` as the login helper for `europe-west1-docker.pkg.dev` in `~/.docker/config.json`, so `docker push` needs no password.

**`docker info`:** Docker Desktop runs the Docker engine inside a small virtual machine. When the link to it is broken, every `docker` command answers `500 Internal Server Error`, so a broken engine shows up here and not in the middle of step 2.5.

### 1.6 Install the Cloud SQL Auth Proxy

- **Why you need it:** the Cloud SQL instance has a public IP address, but no address is on its allow list, so `psql` cannot connect to it directly.
- **How it connects:** the proxy logs in with your Google account (step 1.1) and opens an encrypted tunnel; `psql` sees a normal local database on port `5433`.

Cloud Run reaches the database in the same way, through a built-in connector. That is why the app's service account needs the **Cloud SQL Client** role.

**`command not found`:** Ubuntu's `~/.profile` adds `~/.local/bin` to the `PATH` at login, but only when the folder already exists. So a new folder needs a new login.

<br>

## 2. Deploy

### 2.2 Image tag

The tag is the short hash of the **Git commit**, so you can always tell which code an image runs.

- **A clean working tree:** a modified file in `backend/` or `frontend/` would go into the image, but the hash would not show it.
- **The same tag twice:** Docker pushes `content-hub:<tag>` in step 2.5, and Terraform tells Cloud Run to run `content-hub:<tag>` in step 2.6. `terraform.tfvars` holds it once for both.
- **Take the hash last:** every new commit changes `HEAD`.

### 2.3 Plan

`plan` lists what `apply` would create, change or delete, and changes nothing. It catches a missing `image_tag` or a wrong project ID before any resource costs money. The image shows `(known after apply)`, because the registry does not exist yet.

### 2.4 Create the registry only

Cloud Run starts the image during `apply`, so the image must be in the registry first. `-target` limits this `apply` to one resource. Both warnings are normal with `-target`; step 2.6 creates the rest.

### 2.5 Build and push the image

- **The image name:** read from the output `registry_uri`, which avoids a mistyped project ID.
- **No progress bars:** with `| tee`, Docker does not write to a terminal, so it prints a line only when a layer starts or finishes.
- **A hanging push:** the upload leaves Docker Desktop's virtual machine through the same virtual network as the `docker` commands. Several uploads at once can break that network. With `max-concurrent-uploads` set to `1`, Docker uploads one layer at a time.
- **The containerd image store:** with it, the push can hang on one layer even with one upload at a time; the record then shows a single layer at `Waiting`. The classic image store pushes the same image layer by layer, so it lists every layer and finishes. The store holds its own images, so the image is built again after the switch.

**Docker Desktop vs Cloud Build:** the image is built on the laptop. Cloud Build (`gcloud builds submit`) is the alternative: it builds the image on a temporary GCP machine and pushes it to the registry from there.

|                      | Docker Desktop                                        | Cloud Build                                                   |
| -------------------- | ----------------------------------------------------- | ------------------------------------------------------------- |
| **Where it builds**  | A virtual machine on the laptop                       | A temporary machine in GCP                                    |
| **What is uploaded** | The finished image                                    | The source folder                                             |
| **Set-up**           | Docker Desktop and the credential helper (step 1.5)   | The Cloud Build API on the Part A project, and its IAM grants |
| **Cost**             | None                                                  | Build minutes, with a free tier                               |
| **Weak point**       | Docker Desktop's network and engine (the hangs above) | One more GCP service to enable, grant and keep track of       |

- **Why Docker Desktop here:** it needs nothing new in GCP, and the image pushed is the image built and run locally. The digest in the push record proves that the registry holds those exact bytes.
- **When Cloud Build is better:** when the laptop's upload fails, or when CI should build without a laptop.

### 2.6 Create the rest

- **The duration:** Cloud SQL takes about 10 minutes. `date -u` writes the UTC start time at the top of the file.
- **A finished `apply`:** Terraform waits until the Cloud Run revision is ready, so the app has already started and reached the database.
- **A failed `apply` on a permission:** a new grant can take a few minutes to reach every Google service.

### 2.7 No drift

A second `plan` after `apply` should find nothing left to do. A listed change usually means that GCP filled in a default that the `.tf` file sets differently; then every `apply` would change it again (**drift**), and the `.tf` file needs a fix.

### 2.8 The app answers, but only to you

- **`403` without an identity:** Cloud Run refuses the request before it reaches the container. `run.tf` grants `run.invoker` to nobody, so only an identity that already holds the permission gets through. This record proves that the app is private.
- **`200` with an identity:** `gcloud auth print-identity-token` prints a short-lived token for your account. Cloud Run accepts it because your project role includes the permission to call the service.
- **Not traced:** with `set -x`, the token would appear in the record.
- **Why `/docs`:** the tables do not exist until part 3, so the `/api` routes that read the database answer `500`. FastAPI serves `/docs` without the database.
- **The cold start:** after about 15 minutes without a request, Cloud Run stops the instance (scale to zero) and starts a new one first.

### 2.9 The start-up in the logs

This step checks the start-up from **inside** Cloud Run.

- **`PROJECT_ID`:** typed once at the start of the run, in [Before you start](../runbook_gcp.md#before-you-start).
- **The time filter:** `destroy` removes the service, but Cloud Logging keeps its entries for 30 days. Every run's service has the same name, so without `timestamp>=` the entries of an earlier run mix in.
- **`Application startup complete.`:** Uvicorn prints it when the lifespan has finished, and the lifespan opens the connection pool. So the container started, read `DATABASE_URL` from the secret and reached the database.

If the app fails to start, the error (a wrong password, a missing permission) appears here and not in `curl`.

<br>

## 3. Schema and seed

The schema and the seed run with `psql` in a `postgres:18.7` container, so the laptop needs no `psql` of the right version.

### 3.1 Start the Auth Proxy

Port `5433`, because the Compose database uses `5432`.

### 3.2 Read the database password

The password is the part of `DATABASE_URL` between `content_hub:` and `@`:

```text
postgres://content_hub:<password>@/content_hub?host=/cloudsql/<connection-name>
```

The step is not recorded, so the password never reaches a file. `echo ${#DB_PASSWORD}` prints only the length.

### 3.3 Run the schema, then the seed

- **The mounts:** `db/seed` is mounted on `/seed`, the path that `\copy` reads in `02-seed.sql`.
- **`ON_ERROR_STOP=1`:** stops at the first error. A second run after an error fails on `already exists`.

**Docker Desktop and Docker Engine:** Docker Desktop runs containers inside a small virtual machine, so `--network host` gives the container the network of that machine, where nothing listens on `127.0.0.1:5433`. `host.docker.internal` is Docker Desktop's name for the laptop. With Docker Engine, `--network host` really is the laptop's network.

### 3.4 Look at the tables in Cloud SQL Studio

- **Structure vs rows:** the Explorer lists the tables and their columns. The rows appear only as the result of a query, in the **Results** grid. The grid looks like a spreadsheet, but its cells cannot be edited.
- **No Auth Proxy:** Studio connects from the Console, so it works with or without the proxy of step 3.1. It needs only the database password.

**More queries:** each one only reads. After step 4.3, the `post` count changes while a post is created and deleted, then returns to 13.

- **Each post with its author:** `post` stores only `author_id`; the join looks up the name in `person`.

  ```sql
  SELECT p.id, p.title, pe.full_name AS author, p.published_on
  FROM post p JOIN person pe ON pe.id = p.author_id
  ORDER BY p.published_on DESC;
  ```

- **Each post with its categories in one cell:** `string_agg` joins the labels from the link table `post_category`.

  ```sql
  SELECT p.id, p.title, string_agg(c.label, ', ' ORDER BY c.label) AS categories
  FROM post p
  JOIN post_category pc ON pc.post_id = p.id
  JOIN category c ON c.id = pc.category_id
  GROUP BY p.id, p.title
  ORDER BY p.id;
  ```

- **The staff with their job titles:**

  ```sql
  SELECT pe.full_name, s.job_title, s.joined_on
  FROM staff s JOIN person pe ON pe.id = s.person_id
  ORDER BY s.joined_on;
  ```

- **Events with their venue:** an online event has no venue, so the `LEFT JOIN` keeps it in the list.

  ```sql
  SELECT e.title, e.start_at, e.status, e.is_online, v.name AS venue
  FROM event e LEFT JOIN venue v ON v.id = e.venue_id
  ORDER BY e.start_at;
  ```

- **Row counts of several tables:** they match the `COPY` lines in `s3.3_seed.txt`.

  ```sql
  SELECT 'person' AS table_name, count(*) FROM person
  UNION ALL SELECT 'post', count(*) FROM post
  UNION ALL SELECT 'post_tag', count(*) FROM post_tag
  UNION ALL SELECT 'event', count(*) FROM event;
  ```

<br>

## 4. Check the app

### 4.1 Start the app proxy

- **What it does:** it listens on `http://localhost:8080`, adds your identity token to every request and forwards it to Cloud Run over HTTPS. The browser and `curl` need no token of their own.
- **One address:** the browser sees only `localhost:8080`, so the session cookie belongs to that one host.
- **The `Secure` cookie on HTTP:** browsers ignore the HTTPS requirement of a `Secure` cookie when it is set by `localhost`.
- **No role in Terraform:** the project Owner role already allows the call. If your role does not, the runbook grants Cloud Run Invoker by hand, on this one service; `destroy` removes the grant with the service.

### 4.2 The API

| Request        | Shows                                                |
| -------------- | ---------------------------------------------------- |
| `/api/blog`    | The app reads the seeded database through the socket |
| `/api/me`      | Without a cookie, the app knows no one               |
| `/api/unknown` | Unknown API paths get JSON, not the React page       |

**`-w '\n'`:** the response bodies end without a new line, so without it the next line of the record would stick to the end of the JSON.

### 4.3 The browser

| Check                      | Shows                                                        |
| -------------------------- | ------------------------------------------------------------ |
| Reload of `/blog/1`        | The fallback to `index.html` works on Cloud Run              |
| `GET /api/me` → `200`      | The browser sent the cookie back, and the app recognised you |
| The cookie in DevTools     | The cookie is HttpOnly, Secure and Lax                       |
| The new post at `/blog/14` | The `setval` of the seed worked: the next id after 13        |
| Logout → `204`             | Writing and signing out work end to end                      |

- **The login response shows no `set-cookie` header:** browsers hide that header from page JavaScript, including Swagger UI. DevTools shows the cookie.
- **Logged out after a pause:** the mock sessions live in the memory of the only instance, which stops after about 15 minutes without a request.

<br>

## 5. Remove everything

### 5.1 Destroy every resource of this app

- **The order:** Cloud Run goes first; the instance goes last (about 2 minutes).
- **The database user:** it is only removed from the state (`deletion_policy = "ABANDON"`); deleting the instance removes it in Cloud SQL.
- **Part A stays:** `destroy` deletes only the 11 resources in this app's state. The project, the budget, the state bucket and the enabled APIs were created outside this state, so they stay.

### 5.2 No instance left

- **The next run gets a new instance name:** the `random_id` suffix changes with every new instance. Google's page now says that a deleted name can be reused at once; the suffix stays in case it cannot.
- **Seed again after every new instance:** a new instance is empty.
