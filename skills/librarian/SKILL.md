---
name: librarian
description: Check out a remote git repo into a local cache to read or search its source. Use when the user points to a repo by URL or `owner/repo`, or when you need to inspect the code of a dependency that is not on disk.
allowed-tools: Bash(*/skills/librarian/checkout.sh *)
---

# Librarian

```bash
${CLAUDE_SKILL_DIR}/checkout.sh <repo> [--ref <ref>] [--refresh]
```

Prints the path of a local checkout; search and read there. `<repo>` is `owner/repo` or any URL of the repo, single-quoted. Rerun it whenever you return to a repo: cached checkouts return fast and stay fresh.

Pick the checkout by what the answer depends on:

- **The project as it is today**: no flags. The default branch, fetched at most once an hour; add `--refresh` when the last hour's commits matter.
- **A specific version**: `--ref <tag|branch|commit>`. A separate worktree pinned to that ref. For a dependency of the current project, take the version from the lockfile so you read the code that actually runs. For a deep link (`/tree/<ref>/...`, `/blob/<ref>/...`), pass its ref yourself: the script keeps only the repo part of a URL.

The cache is shared across sessions, so treat it as read-only: to make edits, copy the checkout into your working area and edit the copy.

Clean up only when the user asks: `--list` shows idle days and size, `--prune <days>` deletes checkouts idle longer.
