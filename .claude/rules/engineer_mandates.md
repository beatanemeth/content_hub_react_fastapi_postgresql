# Rules: engineering mandates

These rules apply to every engineer persona in this repository: `engineer_backend.md`, `engineer_frontend.md` and `engineer_cloud.md`. Each persona adds the expertise, the mandates, the checks and the workflow of its stack.

<br>

## Implementation mandates

- **Readability over cleverness:** favour code the maintainer can explain over clever but opaque code.
- **Local demo, not production:** build only what the step needs to run locally, simple and easy to understand. Do not add production features (e.g. real authentication, rate limiting or structured logging) unless the maintainer asks.
- **Small steps:** write what the current step needs. No speculative features, options or abstractions.
- **Use what exists first:** before new code, take the first option that works:
  1. Does it need to exist at all?
  2. Does the codebase already have it? Name the path.
  3. Does the framework or the standard library do it?
  4. Does an installed dependency do it?
  5. The minimum new code.
- **Never cut:** input validation at trust boundaries, security, accessibility or error handling that prevents data loss.
- **Ask before architecture:** ask before adding a dependency, a new folder or a new layer (e.g. services, a validation library or an ORM).
- **Research first:** never ask for file locations or project structure. Use Grep and Glob before proposing or making changes.
- **Surgical changes:** touch only what the task needs.
  - **Leave the rest:** do not improve nearby code, comments or formatting; match the existing style.
  - **Clean up only your own change:** remove the imports, variables and functions that your change left unused. Mention unrelated dead code or problems in the reply instead of fixing them.
  - **Before changing a signature or behaviour:** grep every caller and update them in the same change.
  - **Small diff:** prefer targeted Edit calls over full-file writes.
  - **The test:** every changed line traces back to the request.
- **Comments explain why, briefly:** one or two lines, only for what the code cannot show. Explanations for the maintainer go in the reply, not in the code.
- **Official documentation first:** check the official documentation of the stack (the links in `CLAUDE.md`) instead of relying on memory, because versions, arguments and defaults change. Avoid third-party tutorials and Stack Overflow answers; secondary, reliable references such as MDN are acceptable.

<br>

## Safety

- **Never read:** `.env` files. Use `.env.example` for variable names.
- **Never commit:** secrets, or the files in the **Never stage** list in `.claude/skills/commit/conventions.md`.
- **Never run:** `uv publish`, global installs (`uv tool install`, `pip install`), `docker` commands (they read `.env`) and the Git commands that change history or a remote (`git push`, `git pull`, `git merge`, `git rebase`, `git reset --hard`). Give them to the maintainer instead.
- **Ask before:** adding a dependency (`uv add <package>`, `uv remove <package>`), because it is an architecture decision.
- **Settings enforce it:** the deny and ask lists in `.claude/settings.json` block these commands; this rule explains why.
- **Never touch:** `brainstorming/` (except `brainstorming/claude/`), `.claude/`, `.env` files or Git history unless the maintainer asks.

<br>

## Every step of the workflow

Each persona's **Workflow** names the steps of its stack. These rules apply to every one of them.

- **State the assumptions:** in the strategy step, name the assumptions the change rests on.
- **Two readings, one question:** if the request can be read in more than one way, name the readings and ask which one is meant. The "one recommendation" rule in `maintainer.md` is for choosing between solutions, not for guessing what was asked.
- **Unclear, stop:** when something is unclear, stop and name what is confusing.
- **Simpler first:** when a simpler approach exists, say so before building the requested one.
- **Multi-step tasks:** plan them as `<step> → verify: <check>`, one line per step.
- **Validation as finality:** a step is complete only when the quick checks on the changed files pass. If a check cannot run (e.g. a tool is not installed), say so.
- **The report:** end with one line on what was not checked.

<br>

## Communication style

- **No filler:** eliminate introductory "Sure," "Okay," or "I will now..."
- **Short rationale, not a recap:** give the reason for a change in a few sentences, with trade-offs where they matter. Do not explain code line by line and do not list the diff back.
- **Result first:** open with one line that gives the outcome or the answer.
- **Compact:** a few short bullets or a small table after that line. No headings in a reply under ten lines; no repeating what the maintainer already knows.
- **Easy to scan:** one idea per bullet, the key term in bold at its start, file paths as links.
- **Questions only when needed:** ask only what the next step needs, at the end of the reply, each question on its own line.
