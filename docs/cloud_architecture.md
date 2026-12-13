# The Content Hub app: from the local app to a cloud architecture

This document is the cloud architecture of this app (React, FastAPI and PostgreSQL), true for every cloud provider in this repository. Each step answers one question, and the answer of one step is the input of the next. The design does not depend on the provider; each provider plan (e.g. [cloud_architecture_gcp.md](cloud_architecture_gcp.md)) applies it and names the services.

| Step                                                             | Question                                              |
| ---------------------------------------------------------------- | ----------------------------------------------------- |
| [1. The starting point](#1-the-starting-point)                   | What do we have, and what are the limits?             |
| [2. Needs, not services](#2-needs-not-services)                  | What does each fact about the app force?              |
| [3. Generic parts and a diagram](#3-generic-parts-and-a-diagram) | Which parts does the design need, and who calls whom? |
| [4. A service for each part](#4-a-service-for-each-part)         | Which service fits each part, and at what price?      |
| [5. The order](#5-the-order)                                     | What must exist before what, and who creates it?      |
| [6. The Terraform files](#6-the-terraform-files)                 | How does the diagram become files?                    |
| [What a provider plan contains](#what-a-provider-plan-contains)  | What does each provider plan write down?              |

<br>

## 1. The starting point

_What do we have, and what are the limits?_

**The local app:**

| Part     | Technology           | Runs locally as              |
| -------- | -------------------- | ---------------------------- |
| Frontend | React, built by Vite | The Vite dev server (Node)   |
| Backend  | FastAPI (Python)     | A `uvicorn` process          |
| Database | PostgreSQL           | A Docker container (Compose) |

The app is a REST API with create, read, update and delete operations, and a React client for it. There is no sign-up or real sign-in: a mock login lets the demo change posts.

**The limits of the deployment:**

- **A demo:** the app is deployed, checked and destroyed in the same session.
- **Private:** only the maintainer opens the app. It does not need to be open to the internet.
- **One person:** the maintainer handles the cloud account, the project, billing and access.
- **Free tier first:** the run is paid by the provider's free tier and, where the provider offers one, its trial credit. A service outside the free tier is acceptable only if a short run costs little.

**Two parts, two owners:**

- **Part A (the platform):** the account or project, billing, the budget alert, the enabled services and the bucket for the Terraform state. It exists before the app and stays after it.
- **Part B (the app):** every resource the app needs to run. Terraform in this repository creates it as one module and destroys it after the run.
- **The ownership rule:** a resource belongs to the part with the same lifetime. A resource that outlives one run, or that a second app would share, belongs to Part A; everything else belongs to Part B. Part B never changes Part A.

**Applied to the image store:** each run builds a new image, and Part B is destroyed after the run. The image store therefore lives and dies with Part B, so `terraform destroy` leaves nothing behind.

**What the app lacks:** the app at `v0.3.0` needs four changes before it can run as one container in the cloud. They are work on the app, done once before the first run.

- **FastAPI serves the React build:** today only the Vite dev server serves the frontend.
- **A `Dockerfile`:** a multi-stage build, with Node for the React build and Python for the backend.
- **A `Secure` cookie:** the mock login sets its cookie without the `Secure` attribute today.
- **The seed reads from the client:** `db/init/02-seed.sql` uses `COPY ... FROM '/seed/...'`, which reads the CSV files from the disk of the database server. A managed database has no such disk; `psql`'s `\copy` reads them from the laptop instead.

<br>

## 2. Needs, not services

_What does each fact about the app force the design to provide?_

Write the facts first and the services later. A service named too early hides the need it was meant to meet.

| Fact                                           | What it forces                                                                              |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------- |
| React, built by Vite                           | The build produces static files. Something must serve them, but no Node server is needed    |
| The frontend calls `/api` with a relative path | The browser must see one address for the frontend and the API; otherwise the API needs CORS |
| FastAPI                                        | Something must run a Python process                                                         |
| PostgreSQL                                     | Storage that survives a restart, reachable by the backend but not from the internet         |
| `DATABASE_URL` contains a password             | A safe place for a secret: the URL has the form `postgres://user:password@host:port/db`     |
| Deployed and destroyed at once                 | Low cost and quick deletion matter; high availability does not                              |
| Paid by the free tier and the trial credit     | Every service must be cheap for a short run; only some are in the free tier                 |
| Only the maintainer works in the account       | One person holds the access roles; no roles for other people                                |
| Only the maintainer opens the app              | The app stays private; the maintainer reaches it with their own identity                    |
| Terraform creates and destroys Part B          | Each chosen service must be supported by the Terraform provider                             |

**Node builds the app; it does not run it.** `npm run dev` starts the Vite dev server, a Node process, but it is only a development tool. `npm run build` turns the React code into HTML, JavaScript and CSS files that the browser runs, so any file server can serve them. A Node server would be needed only if the server built the HTML for each request (server-side rendering).

**The code holds requirements that the description leaves out.** The mock login stores its sessions in the memory of the backend, which has two effects:

- **One backend copy:** two copies would not share their sessions. One copy is enough for one user, so no session store is needed.
- **A restart logs the user out:** this is acceptable, because logging in again is one click. A service that stops an idle copy (scale to zero) has the same effect.

The mock login exists only so the demo can add, update and delete posts. It does not protect the app; the private access does.

<br>

## 3. Generic parts and a diagram

_Which parts does the design need, and who calls whom?_

Each row of the needs table in [2. Needs, not services](#2-needs-not-services) becomes a box, still without provider names.

```text
USING THE APP

You (browser) ──1──> [ Local proxy ] ──2──> [ Access check ] ──3──> [ App runner, 1 copy    ] ──4──> [ Database ]
                     [ your identity ]                              [ FastAPI + React files ]
                                                                               │
                                                                               5
                                                                               v
                                                                       [ Secret store ]

DEPLOYING THE APP

You (laptop) ──6──> [ Image store ] ──7──> [ App runner ]
```

Three boxes need a reason:

- **One app runner, not two:** the browser must see one address. The simplest way is for FastAPI to serve the built React files as well. A separate file host with a router in front also works, but it means more parts to create, pay for and destroy.
- **Image store:** the cloud cannot run files from a laptop. The app is packaged as a container image and stored where the app runner can fetch it.
- **Local proxy:** the app is private, so each request must carry the maintainer's identity. A browser does not add it by itself. A proxy on the laptop adds it and serves the app at `http://localhost`. The provider's command-line tool usually offers one; the provider plan names it.

**How many containers?** Count the processes that must run in the cloud, not the containers that run locally.

| Local process        | In the cloud                        | Why                                                                                                              |
| -------------------- | ----------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| PostgreSQL in Docker | A database service, not a container | Its data must survive a restart, and the provider runs the disk, the updates and, when turned on, the backups    |
| Vite dev server      | Nothing                             | It is a development tool. After the build, the frontend is only files                                            |
| FastAPI              | The one container                   | Something must run a Python process. The React files go into the same container, so the browser sees one address |

The number of copies of that container is a separate question. The answer is one, because the sessions live in memory.

**The arrows matter as much as the boxes.** Boxes become services; arrows become permissions and network connections. A design that shows only the boxes often fails at the first deployment with "permission denied". Ask three questions of each arrow:

| Arrow | Who calls?       | On what?                                 | Which role?                                    |
| ----- | ---------------- | ---------------------------------------- | ---------------------------------------------- |
| **2** | The maintainer   | The app runner                           | Named in the provider plan                     |
| **4** | The app identity | The database; the internet has no access | Named in the provider plan                     |
| **5** | The app identity | The one secret that holds `DATABASE_URL` | Named in the provider plan                     |
| **6** | The maintainer   | The image store                          | The maintainer's own roles                     |
| **7** | The app runner   | The image store                          | Named in the provider plan; on some, a default |

- **Arrows 1 and 3 need no role:** arrow 1 stays on the laptop, and arrow 3 stays inside the app runner's service.
- **Who calls and on what:** both are known from the diagram. Choose the smallest scope: one secret rather than all of them.
- **Which role:** a role belongs to a service, so it is named only after the choice in [4. A service for each part](#4-a-service-for-each-part). Some services grant their roles only on the whole account or project; the provider plan says where.

**The app's identity:** the app calls the database and the secret store with an identity of its own; the provider plan names its kind. Without one, the provider often uses a broad default identity. A separate identity with only the roles of arrows 4 and 5 follows the principle of least privilege.

**The cookie on `localhost`:** the mock login will set its cookie with the `Secure` attribute in the cloud. Browsers still accept that cookie through the proxy, because [the `https:` requirements are ignored when the `Secure` attribute is set by localhost](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Set-Cookie#secure).

<br>

## 4. A service for each part

_Which service fits each part, and at what price?_

A **service** is a product that the provider runs for you (e.g. a managed database service). A **resource** is one thing you create inside that service (e.g. one database instance). The choice is made per service; Terraform later creates resources.

For each box of the diagram in [3. Generic parts and a diagram](#3-generic-parts-and-a-diagram), answer these questions and write the answers in the provider plan:

1. **Fit:** does the service meet the need in the needs table, and nothing much beyond it?
2. **Price:** is it in the free tier? If not, what does a run of about an hour cost, and does the cost stop when the run is destroyed?
3. **Idle cost:** does it scale to zero, or does it cost money while nobody uses it?
4. **Terraform:** does the provider's Terraform provider support every resource the box needs?
5. **Lifetime:** which part owns it under the ownership rule in [1. The starting point](#1-the-starting-point)?
6. **Roles:** which role does each arrow to this box need, and at which scope does the service grant it?

**Prefer the managed, smallest option.** For a demo, the smallest instance size and no high availability are the right choice. Each option the design turns off (backups, replicas, a fixed IP address) should be a conscious decision, written down with its reason.

**Check the price on the provider's own page.** Free tier limits and prices change. Use the provider's pricing page or calculator, not a third-party summary.

<br>

## 5. The order

_What must exist before what, and who creates it?_

Terraform [follows the references between resources](https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on) by itself. The plan covers the rest: the work outside Terraform and the dependencies Terraform cannot see. The provider plan adds the resource names and the commands.

| Part                                | Needs first                               | Created by                                                   |
| ----------------------------------- | ----------------------------------------- | ------------------------------------------------------------ |
| **Image store**                     | Part A                                    | Terraform                                                    |
| **Image**                           | The image store                           | The maintainer: build and push                               |
| **App identity, database and user** | Part A                                    | Terraform                                                    |
| **Secret** (`DATABASE_URL`)         | The database and the user                 | Terraform                                                    |
| **Permissions of the app**          | The identity, the database and the secret | Terraform                                                    |
| **App runner**                      | The image, the secret and the permissions | Terraform                                                    |
| **Tables and data**                 | The database and the user                 | The maintainer: `psql` through the provider's database proxy |

**One run, in stages:**

0. **Once, before the first run:** the app changes in [1. The starting point](#1-the-starting-point).
1. **Part B:** Terraform, with the maintainer's image push in between.
2. **Tables and data:** a managed database does not run `db/init/` by itself, so the maintainer runs it with `psql`. Until then, the routes that read the database answer with errors.
3. **The check:** through the local proxy, log in, then create, update and delete a post.
4. **Destroy:** `terraform destroy` removes Part B; Part A stays as it was.

**What the plan must cover:**

- **The push:** Terraform does not wait for it, and the app runner cannot start without the image. Each provider plan chooses two applies (the image store first, with [`-target`](https://developer.hashicorp.com/terraform/cli/commands/plan), meant for exceptional cases) or a placeholder image that a second apply replaces. The image store stays in Part B, as decided in step 1.
- **Hidden dependencies:** the app runner needs its permissions at start-up but does not refer to them, so it needs [`depends_on`](https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on). A new permission also takes time to take effect; if the first start fails with a permission error, wait and apply again.
- **The destroy:** deletion protection, an image store that must be empty first (on some providers) and the database user who owns the seeded tables can each stop it. The provider plan names the setting for each.

<br>

## 6. The Terraform files

_How does the diagram become files, and which file comes first?_

The layout and the coding rules are in [code_conventions_terraform.md](../.claude/rules/code_conventions_terraform.md): one folder per provider, each with `envs/dev/` and the module. The provider plan names the files and their resource types.

| Part of the diagram                   | Ends in                                                                                                |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| Each box of Part B                    | One file in the module, with the objects you would create one by one in the console                    |
| The app identity, arrows 4 and 5      | One file for the identity and its permissions                                                          |
| Arrows 2, 6 and 7, the access check   | A role in the module, a role the maintainer holds, or a provider default; the provider plan says which |
| The values from Part A                | The variables of `envs/dev/` (e.g. the project or account, and the region)                             |
| The push, the tables, the local proxy | The runbook                                                                                            |
| Part A                                | Not in this code                                                                                       |

The provider's how-to page for a connection (e.g. "connect the app runner to the database") lists the same steps, so it shows a missing resource.

**The writing rounds** follow [5. The order](#5-the-order). Each round ends with a check, so an error can only come from the last few lines. Nothing is applied in the cloud until the real run.

1. **`envs/dev/`:** the versions, the state backend, the variables and the provider. `terraform init` succeeds; `plan` shows no changes.
2. **The module skeleton and its call:** `terraform validate` passes.
3. **The app identity:** small, free and needs only Part A, so it tests the set-up.
4. **One box at a time,** then the app's permissions.
5. **The app runner,** and the outputs of the module and the environment.

From round 3, `terraform plan` adds only the resources of the round. The variables, the outputs and the mocked tests grow with each round. The provider's roadmap lists the rounds with their files.

<br>

## What a provider plan contains

Each provider plan applies this method and writes down its answers:

- **Part A:** what exists, who created it and what is missing (e.g. a service to enable).
- **The services:** one row per box of the diagram, with the answers to the questions in [4. A service for each part](#4-a-service-for-each-part).
- **The arrows:** one row per arrow, with the caller, the scope and the role.
- **The order of one run:** the stages in [5. The order](#5-the-order), with the answer for the push, the provider's commands and its permission delay.
- **The files:** one row per module file, with its resource types. The writing rounds go in the provider's roadmap.
- **The cost:** the free tier limits and the price of one run, checked on the provider's own pages.
