# Content hub: a JSON REST API with FastAPI and PostgreSQL

A learning project to practise **FastAPI**, **Python**, **PostgreSQL** and REST API design by building a small JSON REST API for blog posts. The posts are stored in PostgreSQL, which runs in a Docker container.

> The API rebuilds the Express API of [content_hub_react_express_postgresql](https://github.com/beatanemeth/content_hub_react_express_postgresql) in FastAPI. The **React** frontend comes from the same repository, and its pages are adapted to the FastAPI API step by step.

> The full build log, step by step, is in [NOTES.md](NOTES.md).

> The app has no sign-in or sign-up and only the blog post endpoints. The workaround for the missing parts, and the reasons for it, are in [info_out_of_scope_workaround.md](docs/notes/info_out_of_scope_workaround.md).

> **Authorship note:** Planned by me, implemented with Claude Code. Content by me, wording by Claude.

<br>

## Evolution roadmap

Each version is built in phases: see the [backend roadmap](docs/claude/evolution_roadmap_backend.md) and the [frontend roadmap](docs/claude/evolution_roadmap_frontend.md). The design of the deployment is in [cloud_architecture_gcp.md](docs/cloud_architecture_gcp.md).

- **v0.1.0:** API endpoint development with in-memory storage, tested through the REST Client extension in VS Code (`blog.http`). [Release notes](https://github.com/beatanemeth/content_hub_react_fastapi_postgresql/releases/tag/v0.1.0)
- **v0.2.0:** PostgreSQL integration. [Release notes](https://github.com/beatanemeth/content_hub_react_fastapi_postgresql/releases/tag/v0.2.0)
- **v0.3.0:** simple frontend with React. [Release notes](https://github.com/beatanemeth/content_hub_react_fastapi_postgresql/releases/tag/v0.3.0)
- **v0.4.0:** Terraform deployment to GCP. [Release notes](https://github.com/beatanemeth/content_hub_react_fastapi_postgresql/releases/tag/v0.4.0)

`blog.http` holds the manual requests; each tag holds the copy that matches its API. To test a version with its `blog.http`:

1. `docker compose down -v`, so that the version starts from its own seed data.
2. `git checkout <tag>`.
3. Start the database and the server as in the table. The server command is always `uv run fastapi dev app/main.py`.

| Version | Database, in the project root   | Server, started in |
| ------- | ------------------------------- | ------------------ |
| v0.1.0  | None: the posts are in memory   | The project root   |
| v0.2.0  | `docker compose up -d`          | The project root   |
| v0.3.0  | `docker compose up -d`          | `backend/`         |
| v0.4.0  | `docker compose up -d postgres` | `backend/`         |

<br>

## Architecture

![Architecture: frontend, API and database](docs/assets/architecture.png)

Solid arrows point from a file to the file that uses it. Dashed arrows show the path of an HTTP request.

<br>

## Technical details

| Item             | Version         |
| ---------------- | --------------- |
| Operating system | Linux Mint 21.2 |
| uv               | 0.13.7          |
| Python           | 3.14.10         |
| FastAPI          | 0.168.0         |
| PostgreSQL       | 18              |
| asyncpg          | 0.32.0          |
| Ruff             | 0.17.7          |
| Pyright          | 1.1.414         |
| Node.js          | 24.14.0         |
| React            | 19.3.1          |
| React Router     | 8.5.1           |
| Vite             | 8.3.8           |
| Tailwind CSS     | 4.3.5           |

<br>

## Run the API

In the project root:

```bash
cp .env.example .env             # then set real values in .env
docker compose up -d postgres    # starts PostgreSQL and loads the seed data
```

In `backend/`:

```bash
uv sync                          # installs the dependencies into backend/.venv/
uv run fastapi dev app/main.py   # starts the server on port 8000
```

Keep the server running while you test the endpoints:

- **Swagger UI:** `http://localhost:8000/docs`
- **Requests:** `blog.http` holds the requests for the endpoints; run them from top to bottom with the VS Code REST Client extension.
- **Reset the data:** the posts stay in the `postgres_data` volume across restarts. `docker compose down -v`, then `docker compose up -d postgres`, starts again from the seed data.

<br>

## Run the frontend

In `frontend/`, with the API running:

```bash
npm install   # installs the dependencies into node_modules/
npm run dev   # starts the Vite dev server on port 5173
```

- **App:** `http://localhost:5173`
- **Node.js version:** Volta reads `volta.node` in `package.json` and switches to Node.js 24.14.0 inside `frontend/`.
- **API calls:** the Vite dev server forwards every `/api` request to `http://localhost:8000`.

<br>

## Log in to write posts

Reading is public. Adding, editing and deleting a post need a mock session cookie in the browser; without it, the app shows `Not signed in`. The app has no login page, so the login runs in the Swagger UI:

1. In the same browser as the app, open `http://localhost:8000/docs`.
2. In the **session** group, open **POST /api/mock-login** and click **Try it out**.
3. Set the request body to `{ "person_id": 1 }` and click **Execute**. The answer is `200` with `{"id": 1, "full_name": "Martha Lindley"}`.
4. Go back to `http://localhost:5173/blog`. Add, edit and delete now work.

- **`localhost`, not `127.0.0.1`:** a cookie belongs to a host name, and the port does not matter. A login at `127.0.0.1:8000` saves the cookie for `127.0.0.1`, so the app at `localhost:5173` does not send it.
- **Not with `blog.http`:** the REST Client extension keeps its own cookies inside VS Code, so a login there does not reach the browser.
- **Staff members:** `person_id` 1 to 4 are staff in the seed data. The logged-in person becomes the author of a new post. Any other id gives `401 Unknown staff member`.
- **Logged out after a restart:** the sessions live in the server's memory. `fastapi dev` restarts the server on every saved backend file, so log in again after a change. `uv run fastapi run app/main.py` starts the server without auto-reload.
- **Log out:** run **POST /api/mock-logout** in the same way (`204`).

<br>

## Run the app as one container

The same image as on GCP: the React build and the API on one port. In the project root:

```bash
docker compose up -d   # builds the image, starts PostgreSQL, then the app
```

- **App:** `http://localhost:8080`; the Swagger UI at `http://localhost:8080/docs`.
- **Log in:** as in [Log in to write posts](#log-in-to-write-posts), at `http://localhost:8080/docs`, then go back to `http://localhost:8080/blog`.
- **After a code change:** `docker compose up -d --build` builds the image again.

<br>

## Run the app on GCP

Terraform in `terraform/gcp/` creates the app on Cloud Run, with its database on Cloud SQL.

| Deployment                    | Runbooks, in order                                                                                                                                                            | Reasons behind the steps                                                | Records of a real run                                           |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- | --------------------------------------------------------------- |
| **Manual, from the terminal** | [Part A: platform set-up](docs/deploy_gcp/manual/runbook_part_a_platform_setup.md), once<br>[Part B: the app](docs/deploy_gcp/manual/runbook_part_b_deployment.md), every run | [info_runbook_part_b.md](docs/deploy_gcp/manual/info_runbook_part_b.md) | [docs/real_run_gcp/manual/](docs/real_run_gcp/manual/README.md) |
| **From GitHub Actions** | [Part A: platform set-up](docs/deploy_gcp/github_actions/runbook_part_a_platform_setup.md), once<br>[Part B: the app](docs/deploy_gcp/github_actions/runbook_part_b_deployment.md), every run | The same as for the manual deployment | Deploy: [log](docs/real_run_gcp/github_actions/run_deploy.txt), [screenshot](docs/real_run_gcp/github_actions/run_deploy.png)<br>Destroy: [log](docs/real_run_gcp/github_actions/run_destroy.txt), [screenshot](docs/real_run_gcp/github_actions/run_destroy.png) |

- **Access:** the service requires authentication. `gcloud run services proxy` serves it on `http://localhost:8080`, for the browser and `curl`; log in as in the container above.

<br>

## Page snapshots

![Home page](docs/assets/ui_snapshots/01_home_page.png)

![Blog posts listing page](docs/assets/ui_snapshots/02_blog_posts_listing_page.png)

_Note: the next three images were taken at different zoom levels, so that each page fits on one screen._

![Single blog post page](docs/assets/ui_snapshots/03_blog_single_post_page.png)

![Edit blog post](docs/assets/ui_snapshots/04_blog_edit_post.png)

![Create blog post](docs/assets/ui_snapshots/05_blog_create_post.png)
