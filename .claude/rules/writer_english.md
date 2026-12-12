# Rules: British English

Use British English spelling and punctuation (e.g. _analyse_, _optimise_, _colour_, _behaviour_, _initialise_) in text written for this project. The rule depends on who defines the word, not on the file type.

**Apply to:**

- **Prose:** `README.md`, `CLAUDE.md`, `docs/claude/`, the files in `.claude/`, commit messages, pull request descriptions.
- **Comments and docstrings** in any file, including `.py` and `.sh` files.
- **Names created in this project:** variables, functions, Pydantic models, dependencies, route handlers, and file, folder and script names.
- **API text:** JSON field names this API defines and error messages in responses.

**Do not apply to:**

- **Syntax and keywords** defined by a language or tool: the frontmatter keys of skills and rules (`allowed-tools`, `disable-model-invocation`, `paths`), the keys in `settings.json`, Git configuration keys, the keys in `pyproject.toml`.
- **Library, product and API names:** identifiers, commands and service names defined elsewhere, such as `APIRouter`, `HTTPException`, `json.dumps` and `uv add`.
- **Library messages:** the error messages and HTTP status texts that a framework writes itself, such as `Not Found` or `Method Not Allowed`. Only the messages this project writes follow this rule.
- **Quotations and proper nouns:** text and code quoted from documentation or another repository, messages printed by a tool, product names and URLs. Quote them exactly.

**Punctuation:**

- **No comma after "e.g." and "i.e.":** write "(e.g. _analyse_)", not "(e.g., _analyse_)".
- **No serial comma:** write "Ruff, Pyright and ESLint", not "Ruff, Pyright, and ESLint". Add a comma before the last "and" or "or" only when the sentence is unclear without it.
- **Punctuation outside quotation marks,** unless it belongs to the quoted text: write ("add", not "added").
- **`vs` without a full stop:** write "learning vs portfolio", not "learning vs. portfolio".
