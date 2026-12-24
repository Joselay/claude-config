---
name: librarian
description: Check out a remote git repository into a reusable local cache. Use when you need to read or search across the source of a repo that is not on disk, such as a URL or `owner/repo` the user points to, or a dependency whose code you need to inspect.
allowed-tools: Bash(*/skills/librarian/checkout.sh *)
---

# Librarian

Read a remote repository from a local checkout: one command prints its path, and your normal search and read tools work there.

```bash
${CLAUDE_SKILL_DIR}/checkout.sh <repo> [--ref <ref>] [--refresh]
```

`<repo>` is `owner/repo` or any git or web URL of the repo, deep links included; single-quote URLs. Stdout is the path and nothing else. Call it again on every later reference to the same repo: an existing checkout returns instantly and stays fresh.

Pick the checkout by what the answer depends on:

- **The project as it is today**: no flags. You get the default-branch checkout, fetched at most once an hour. Add `--refresh` when the answer depends on commits from the last hour.
- **A specific version**: `--ref <tag|branch|commit>`. You get a separate worktree pinned to that ref. For a dependency of the current project, take the ref from the lockfile so you read the code that actually runs.

The cache is shared across sessions and read-only by convention. When the task needs edits, copy the checkout into your working area and edit the copy.

Housekeeping runs only on the user's request: `--list` shows each checkout's idle days and size, `--prune <days>` deletes the ones idle longer. `--help` documents the cache layout and environment overrides.
