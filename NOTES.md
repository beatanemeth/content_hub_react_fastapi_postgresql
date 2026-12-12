# Notes

This file is the build log: the commands, files and checks, in the order the project was built.

<br>

## Goal

The project teaches how a **FastAPI** server is set up by building a small JSON REST API. The data is stored in **PostgreSQL**, and a **React** frontend calls the API.

<br>

## Out of scope

- **Sign-in and sign-up:** there is none; every staff member may create, edit and delete posts.
- **Protected routes:** no page checks who is calling. The write endpoints need the mock session cookie, set by `POST /api/mock-login` in `/docs` or `blog.http`, and answer `401` without it.
- **Detailed input validation:** the browser checks only that each field is filled in (`required`), and the API's Pydantic model checks only that `title`, `summary` and `body` are non-empty strings, that `categories` and `tags` are non-empty lists of labels, and that `published_on` is a real date in the form `YYYY-MM-DD`. Invalid input gets FastAPI's `422`. A post id that is not a whole number from 1 to 2147483647 also gets `422`, before the handler runs. An unknown category or tag label gets `400`. The author is not in the body; it comes from the mock session. The database still enforces its own rules, such as unique labels and foreign keys.
- **Error screens:** the UI shows the API's error message as plain text. There are no error pages, toast messages or retry buttons.
- **Pages beyond the blog:** About, Events, Contact and the footer links show the not-found page.
- **Mobile layout:** the UI is designed for desktop screens only.
- **Automated tests:** the endpoints are checked by hand with `blog.http`.

> The workaround for the out-of-scope parts, and the reasons for it, are in [info_out_of_scope_workaround.md](docs/notes/info_out_of_scope_workaround.md).

<br>

**Build log steps in development order**

## 1. Local Git set-up

The Git hooks in `.githooks/` turn merge messages into `chore: merge branch '<name>'` and refuse commits on `main`. The commands to run once after cloning, and the notes on how Git finds the hooks, are in [.githooks/README.md](.githooks/README.md).

<br>

## 2. Project guide for Claude Code

[CLAUDE.md](CLAUDE.md) gives Claude Code the project context, the repository layout and the documentation to read. The rules in `.claude/rules/` set how Claude works and writes, the skills in `.claude/skills/` prepare branches and commits, and `.claude/settings.json` holds the permissions. The reference docs for Claude are in `docs/claude/`.

<br>

## 3. Set up the Python project and code style

Create `pyproject.toml` with the `[project]` table:

```toml
[project]
name = "content_hub_react_fastapi_postgresql"
version = "0.1.0"
requires-python = ">=3.14"
dependencies = []
```

Add Ruff (linter and formatter) and Pyright (type checker) as development dependencies:

```bash
uv add --dev ruff pyright   # adds both tools to the dev group, creates .venv/ and uv.lock
```

The settings live in `pyproject.toml`:

| Section                       | Setting                                    | Purpose                                                                       |
| ----------------------------- | ------------------------------------------ | ----------------------------------------------------------------------------- |
| `[tool.ruff.lint]`            | `select = ["E", "F", "I", "UP", "B", "D"]` | Checks basic errors, import order, modern syntax, common bugs and docstrings. |
| `[tool.ruff.lint]`            | `ignore = ["D100", "D101"]`                | Docstrings are required on functions, not on modules or Pydantic models.      |
| `[tool.ruff.lint.pydocstyle]` | `convention = "numpy"`                     | Docstrings follow the NumPy style.                                            |
| `[tool.pyright]`              | `typeCheckingMode = "standard"`            | Pyright checks types at its default level.                                    |
| `[tool.pyright]`              | `venvPath = "."`, `venv = ".venv"`         | Pyright finds the installed packages in `.venv/`.                             |

Run the checks in the project root:

```bash
uv run ruff check            # lint rules
uv run ruff format --check   # formatting, without changing files
uv run pyright               # type checks
```

**Notes:**

- **Project name:** packaging tools treat `-`, `_` and `.` in a project name as the same character. The name matches the folder name, and `uv.lock` stores its normalised form, `content-hub-react-fastapi-postgresql`.
- **Python version:** Ruff reads `requires-python = ">=3.14"` from `[project]`, so it needs no target version of its own.
- **Formatter defaults:** Ruff's formatter uses double quotes and a line length of 88, so it needs no settings.
- **Code blocks in Markdown:** Ruff's formatter also checks the Python code blocks in Markdown files, so the examples in `.claude/rules/` follow the same style as the code.
- **Standard, not strict:** `standard` is Pyright's default level. Strict mode also reports every value whose type a third-party package leaves unknown.
- **Editor:** VS Code's Pylance reads `[tool.pyright]` too, so the editor finds the packages in `.venv/`. It takes the Python version from the selected interpreter, though. With the system Python (3.10), it marks newer names such as `datetime.UTC` (Python 3.11) in red. Run **Python: Select Interpreter** once and pick `./.venv/bin/python`.
- **Node.js:** Pyright is written in TypeScript. The PyPI package is a wrapper that uses `nodeenv` to get Node.js when it is not installed.

<br>

## 4. Add FastAPI and run the server

Add FastAPI with its standard extra:

```bash
uv add "fastapi[standard]"
```

Start the server in the project root:

```bash
uv run fastapi dev app/main.py
```

- **API:** `http://127.0.0.1:8000/api/...`
- **Swagger UI:** `http://127.0.0.1:8000/docs`, where every route can be called by hand.

Check the endpoints with `blog.http` (the VS Code REST Client extension). Run the requests from top to bottom: the write requests come after the mock login, because they need its session cookie.

**Notes:**

- **`[standard]` extra:** it adds the `fastapi` command and the Uvicorn server. Without it, `fastapi dev` does not exist.
- **`fastapi dev`:** it restarts the server on every saved file. `fastapi run` starts it without reloading, as in production.
- **`app/__init__.py`:** it makes `app/` a package. Without it, `fastapi dev` loads `main.py` as a top-level module, and the `from app.… import …` lines fail.
- **REST Client cookies:** REST Client keeps the cookies between requests, so every request after the mock login is signed in until the mock logout.
