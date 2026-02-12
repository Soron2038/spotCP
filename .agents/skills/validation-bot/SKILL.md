---
name: validate-commits
description: Validate git commit messages against Conventional Commits specification. Checks format compliance, message quality, scope consistency, and provides actionable feedback. Use when reviewing commits on a branch, after a push, on PRs, or as a scheduled audit.
---

# Validate Commits

Validate git commit messages against the [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) specification with additional quality checks.

## When to Use

- A user asks to check, validate, or review commit messages
- A push or PR event is received (cloud agent trigger)
- Scheduled audit of recent commit history
- Before merging a branch

## Instructions

### Step 1: Determine the Commit Range

Identify which commits to validate based on context:

- **If a branch name or PR is provided:** Compare against the default branch (`main` or `master`). Run:
  ```
  git log --oneline origin/main..HEAD
  ```
- **If a specific range is given** (e.g., "last 10 commits"): Use that range.
- **If triggered by a push/webhook:** Validate only the new commits from the push event payload.
- **If no context is given:** Default to the last 20 commits on the current branch:
  ```
  git log --oneline -20
  ```

### Step 2: Parse Each Commit Message

For each commit, retrieve the full message:

```
git log --format="%H%n%B%n---END---" <range>
```

### Step 3: Validate Format (Conventional Commits)

Each commit message **must** match this structure:

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

#### Allowed Types

| Type       | Purpose                                           |
|------------|---------------------------------------------------|
| `feat`     | A new feature                                     |
| `fix`      | A bug fix                                         |
| `docs`     | Documentation only changes                        |
| `style`    | Formatting, missing semi-colons, etc. (no logic)  |
| `refactor` | Code change that neither fixes a bug nor adds feature |
| `perf`     | Performance improvement                           |
| `test`     | Adding or correcting tests                        |
| `build`    | Changes to build system or external dependencies  |
| `ci`       | CI configuration changes                          |
| `chore`    | Other changes that don't modify src or test files |
| `revert`   | Reverts a previous commit                         |

#### Format Rules

1. **Type is required** and must be lowercase, from the allowed list above.
2. **Scope is optional**, enclosed in parentheses: `feat(auth): add login`.
3. **Colon + space** must follow type/scope: `fix: ...` not `fix:...` or `fix : ...`.
4. **Description must start lowercase** (no capital letter after the colon).
5. **Description must not end with a period.**
6. **Subject line (first line) must not exceed 72 characters.**
7. **Body, if present,** must be separated from subject by one blank line.
8. **Breaking changes** must be indicated by `!` before `:` and/or a `BREAKING CHANGE:` footer.
9. **Revert commits** should reference the reverted commit hash in the body.

### Step 4: Validate Quality

Beyond format, check for quality issues:

- **Too vague:** Reject descriptions like "fix bug", "update", "changes", "wip", "stuff", "misc". The description should explain *what* changed.
- **Too long (subject):** Flag subjects over 72 characters. Suggest moving detail to the body.
- **Scope consistency:** Collect all scopes used in the commit range. Flag any scope that appears only once if similar scopes exist (e.g., `auth` vs `authentication` — suggest unifying).
- **Repeated squash-worthy commits:** Flag sequences of 3+ commits with identical type and scope that could likely be squashed (e.g., `fix(api): typo`, `fix(api): another typo`, `fix(api): missed one`).
- **Empty body on breaking changes:** If a commit has `!` or `BREAKING CHANGE:` footer, the body should explain *why* it's breaking and what consumers need to change.

### Step 5: Generate Report

Produce a structured report with the following sections:

**Summary Line:**
`✅ X/Y commits valid` or `❌ X/Y commits have issues`

**Per-Commit Details (only for commits with issues):**

For each problematic commit, show:
- Short hash + subject line
- List of violations with severity:
  - 🔴 **Error**: Format violations (wrong type, missing colon+space, exceeds length)
  - 🟡 **Warning**: Quality issues (vague description, scope inconsistency, squash candidates)
- Suggested fix showing the corrected message

**Scope Summary (if 5+ commits in range):**
List all scopes found with their frequency. Flag inconsistencies.

**Actionable Next Steps:**
Suggest concrete commands if fixes are needed:
- `git rebase -i HEAD~N` for rewording
- `git commit --amend` for the most recent commit

### Step 6: Set Exit Behavior

- If **all commits pass**: Confirm with the summary line. Done.
- If **only warnings**: Show the report, note that these are recommendations, not blockers.
- If **any errors**: Show the report. Clearly state these commits do not conform to the spec.

## Examples

### Valid Commits
```
feat(auth): add OAuth2 login flow
fix: resolve race condition in queue processor
docs(readme): update installation instructions
feat!: drop support for Node 14
refactor(api): extract validation middleware
chore: update dependencies to latest patch versions
```

### Invalid Commits
```
Fixed the bug                    → Missing type prefix
feat: Add new feature            → Description starts with capital letter
feat(auth) add login             → Missing colon after scope
update stuff                     → Missing type, vague description
feat: add the thing.             → Description ends with period
```

### Example Report Output

```
❌ 3/5 commits have issues

  a1b2c3d  Fixed the login bug
  🔴 Missing type prefix. Expected: fix: resolve login bug
  🟡 Consider a more specific description

  d4e5f6g  feat: Add OAuth flow
  🔴 Description must start lowercase → feat: add OAuth flow

  g7h8i9j  feat: update
  🟡 Description too vague — explain what was updated

Scopes: (none used) — consider adding scopes for clarity in larger projects

💡 To fix the last commit: git commit --amend
💡 To fix older commits: git rebase -i HEAD~5
```

## Configuration

The skill uses sensible defaults but can be adjusted via environment variables or a `.commitlintrc.yaml` in the repo root:

| Setting               | Default | Description                            |
|-----------------------|---------|----------------------------------------|
| `MAX_SUBJECT_LENGTH`  | 72      | Maximum subject line length            |
| `REQUIRE_SCOPE`       | false   | Whether scope is mandatory             |
| `ALLOWED_SCOPES`      | (any)   | Restrict to a list of allowed scopes   |
| `REQUIRE_BODY`        | false   | Whether body is mandatory              |
| `SQUASH_THRESHOLD`    | 3       | Flag after N similar consecutive commits |

If a `.commitlintrc.yaml` exists in the repository, read it and apply those overrides before validation.

## Important Notes

- Do **not** automatically rewrite or amend commits. Only report findings and suggest fixes.
- When running as a cloud agent on a PR, post findings as a clear summary — not inline comments on individual files.
- Merge commits and commits authored by bots (e.g., `dependabot`, `renovate`) should be skipped by default.
- If the repository has no prior Conventional Commits history, note this in the report and suggest gradual adoption rather than flagging every historic commit.


