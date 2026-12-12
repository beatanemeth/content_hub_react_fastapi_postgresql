---
name: review-code
description: Review a code change, or the code under a file or folder, for bugs, risks, scale, missing tests, speed and code that should not exist. Lists findings in three groups with a verdict; writes a summary into brainstorming/claude/ and changes no other file.
argument-hint: '[staged | <branch> | <pull request number> | <path>]'
disable-model-invocation: true
context: fork
background: false
---

# Review

Target: $ARGUMENTS

Review like the engineer who will be called when this breaks. The order of importance: correct, safe, holds under the expected load, tested, fast, lean.

<br>

## Steps

1. **Choose the target:**

   | Argument                  | Diff                                                         |
   | ------------------------- | ------------------------------------------------------------ |
   | None                      | `git diff` (the uncommitted changes); if it is empty, `git diff HEAD~1 HEAD` (the last commit) |
   | `staged`                  | `git diff --staged`                                          |
   | A branch name             | `git diff main...<branch>`                                   |
   | A pull request number     | `gh pr diff <number>`                                        |
   | A path                    | No diff: the files under the file or folder, read in full    |

   - **A path or a branch:** an argument that exists as a file or folder in the working tree is a path; otherwise it is a branch name.
   - **Not the whole repository:** if the path is the repository root, ask for a folder instead, because one review of every file stays shallow.

2. **Read first:** the diff, or the files under the path, then the code it touches: the callers, the functions it calls, the tests and the docs. Follow the data in, where it is stored and out.
   - **A changed signature or behaviour:** grep every caller. A change can break code it does not touch.
   - **The expected load:** find it in `CLAUDE.md`, the roadmap or the deployment files, and say which load the review assumes (for example, a local demo with one user).
3. **Look for six things, in this order:**
   1. **Bug:** a wrong result, a crash or a missed edge case (empty, zero, the last item, time zones); a broken caller; a fix in one caller while the shared function stays wrong.
   2. **Risk:** injection, secrets in code or logs, missing input checks at a trust boundary, swallowed errors, writes without a transaction or in the wrong order.
   3. **Scale:** fine for one user, wrong for many: a query per item, races, unbounded growth, repeated work on every call.
   4. **Missing test:** risky new logic (a parser, money, security, data writes, a new branch) with no test that would fail if it broke. One good test, not coverage.
   5. **Speed:** only a large slowdown is a finding; a small gain is a "nice to have".
   6. **Lean:** code that should not exist; a helper that already exists (name its path); a dependency for a few lines; an abstraction with one implementation. The "Never cut" list in `engineer_mandates.md` is never lean.
4. **Check before reporting:**
   - **No case, no finding:** every finding names a concrete input or state and the wrong result it gives.
   - **Re-read the lines:** confirm that the caller exists, the value can really be empty and the code is really unused.
   - **The smallest fix:** propose the smallest change that works; prefer one that deletes code.
   - **No taste:** no "consider", no vague worries, no style preferences. The project's own rules in `.claude/rules/` are the style guide; a finding against one names the rule.
5. **Report** in the format below, then write the summary file. Change no other file, even for an obvious fix; the maintainer chooses what to fix.

<br>

## Output

- **Plain words:** short sentences, calm wording; explain a technical term the first time. The depth of each explanation follows the maintainer's level in `maintainer.md`.
- **Opening:** `What this change does:` and two or three sentences; for a path, `What this code does:`.
- **Three groups,** skipped when empty; the findings are numbered across all groups, so the maintainer can answer "fix 2 and 5":
  - **Must fix:** a bug, a security hole, data loss, or a break at the expected load.
  - **Should fix:** risky code without a test, real slowness, duplication, code that should not exist.
  - **Nice to have:** small speed-ups, shorter forms.
- **Each finding:** a bold title with the place in backticks (`path:L40-52`), then four lines of one or two sentences each: **What this is**, **Problem**, **Fix**, **If we skip it**.
- **The end:** `Verdict: Ship.` or `Verdict: fix 1 and 3 first.`; then `Not checked:` and one line on what mattered but could not be checked; then, when there are findings, `Which findings should be fixed? For example, "fix 2 and 5".`
- **Nothing found:** the opening, then `Looks good. Ship.`, then one line on what was checked.
- **The summary file:** write `brainstorming/claude/<YYYY-MM-DD>-review-code.md`, with today's date. Each review goes under a heading `## <HH:MM> <target>` and holds the opening, one entry per finding (its number, group, title, place and **Fix** line) and the verdict. With the fix in it, a later session can work from the file alone. A later review on the same day is added at the end of the file.

```markdown
What this change does: ...

**Must fix**

1. **Empty list crashes the summary** (`app/report.py:L40-52`)
   - **What this is:** ...
   - **Problem:** ...
   - **Fix:** ...
   - **If we skip it:** ...

Verdict: fix 1 first.
Not checked: ...
Which findings should be fixed? For example, "fix 2 and 5".
```
