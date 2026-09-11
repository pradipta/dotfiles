---
description: Fill the week-on-week running doc — pull my diffs, Fliprs and ERDs, ask what's missing, then publish newest-first.
---

Update my WoW (week-on-week) running doc. Be efficient with tool calls; this runs weekly and
most of it is mechanical. Doc:
https://docs.google.com/document/d/1iYMmBVnQ3pzrYOMedEjZTApGA1GnfPu_Yl8jFOCU8F8/edit

My email is pradipta.s@uber.com.

## Step 1 — Week bounds and current state
Run: `bash ~/.claude/scripts/wow-prep.sh weeks 8`

Weeks are **Monday-anchored** and headings read `# Week of <Mon DD, YYYY>` (e.g. `# Week of Sep 07, 2026`).
Then download the doc with the google-workspace skill (`download_docs.py`) and back it up:
`bash ~/.claude/scripts/wow-prep.sh backup <path-to-downloaded.md>`

Diff the week headings already in the doc against the 8 the script printed. **Anything missing
is what you fill** — normally just the current week, but it silently backfills if I skipped some.
If nothing is missing, say so and offer to enrich the current week instead of rewriting.

## Step 2 — Pull the mechanical data
Run these in parallel, scoped to the earliest missing week's Monday:

- **My diffs** — code-mcp `get_review_items` with `author_emails=["pradipta.s@uber.com"]`,
  `created_after=<earliest missing Monday>`, `page_size=100`. Output is large; it gets persisted
  to a file — parse that file with a short python one-liner rather than reading it whole.
  Split into **Merged Diffs** (GITHUB_MERGED / PHABRICATOR_PUBLISHED), **Raised Diff** (still open,
  or closed without landing — say which), and **Fliprs** (the `Change for property type …`
  Phabricator diffs; label each by its property name, not the uuid).
- **Diffs I reviewed** — same tool with `assignee_emails=["pradipta.s@uber.com"]`. Filter hard:
  drop anything where I'm one of dozens of `code_inbox` mass-suggested reviewers (a 2000-file diff
  with 100 assignees is noise, not a review). Keep team diffs, attribute each to its author.
- **My ERDs** — uPlan `getProjectsV2` with `authorId: "pradipta.s@uber.com"` and **`product: 1`**
  (the `product` field is required or the call errors; 1 = ERD). Note status changes
  (WIP → review → APPROVED) against what the doc already says.

## Step 3 — Ask me what the tools can't know
Draft the entries first, then ask me all of this in **one** AskUserQuestion round (multi-select
where it fits), showing the draft so I have context:

1. **Key Highlight/Win** — required, one line per week. Never invent this.
2. **ERDs I reviewed for others** — uPlan cannot be queried by approver (`approverId` by email
   returns nothing, and `includeApproverContexts` comes back empty), so list the team ERDs that
   were active that week and let me pick. Get them via `getProjectsV2` with
   `assetUUIDs: ["4bcdb924-e15f-4aea-8076-d8035cb5a71a"]` (u4b-experiences), `product: 1`.
   Do **not** try to scan `getGDocComments` across every ERD — the output is enormous.
3. **Off-code work** — mentorship, interviews, oncall, incidents, design reviews, docs.
4. **Blockers / frustrations** — anything that slowed me down. These are worth recording verbatim;
   they matter at perf time.

Accept "nothing" for any of these and just omit the bullet.

## Step 4 — Publish
The Docs API has no prepend, so keep the doc **newest-first** by rebuilding the whole file:
new weeks on top, then every existing week reproduced **verbatim**. Write with
`write_docs.py "<url>" <full.md>` (no `--append`). The doc is plain markdown now — there are no
Google Docs date chips or rich-link chips left to preserve.

Entry shape, matching what's already there:

```
# Week of Sep 07, 2026

* **What I Did (Tech Execution, Designs, Reviews, Mentorship):**
  * Merged Diffs:
    * [go-code#123456](url) — one-line description
  * Raised Diff:
  * Fliprs:
    * [D1234567](url) — property.name dialup
  * ERDs:
  * Reviewed for others:
    * [D1234567](url) — title (author)
  * <one-line theme note, only if the week has a clear arc>
* **Key Highlight/Win:**
  * <my answer>
```

Always give each link a short description — a bare link is useless six months later. Re-download
afterwards and confirm the week headings are present and in order.

## Step 5 — Report
One tight summary: weeks filled, counts (merged / raised / Fliprs / ERDs / reviews), and anything
I left blank. If the Friday reminder isn't installed, mention `bash ~/.claude/scripts/wow-prep.sh install`.
