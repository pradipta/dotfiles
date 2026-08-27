---
description: Morning routine — warm ussh cert, reconnect GoLand, then digest meetings, Slack DMs/mentions, and open PRs.
---

Run my morning routine. Be concise; this is a daily standup-style digest, not an essay.

## Step 1 — Machine prep (run the helper script)
Run: `bash ~/.claude/scripts/morning-prep.sh all`

This warms the ussh certificate (I approve one MFA only if the cert is stale) and opens
the JetBrains Toolbox app so I can attach GoLand on the go-code devpod. Report cert
status and Toolbox launch result in one line each. If the script says the cert is still
valid, note that no MFA was needed.

## Step 2 — Today's meetings
Use the google-workspace skill to list today's Google Calendar events (Pacific time
unless my calendar says otherwise). Show a compact timeline: time, title, and a join
link if present. Flag any conflicts or anything starting within the next 60 minutes.

## Step 3 — Slack DMs & mentions
Use the slack skill to surface unread DMs and @-mentions from the last ~16 hours.
Group by conversation, one-line summary each, newest first. Skip channel noise I'm not
tagged in. Call out anything that looks like it needs a reply today.

## Step 4 — Diffs / PRs (two buckets)
Show both of these as separate groups, one line each, most urgent/stalest first:

**A. Waiting on my review** — Uber diffs/PRs assigned to me or needing my action.
Use uber-dev:code-inbox (or the code-mcp `get_user_inbox` `assigned_to_me` view).

**B. My own open diffs/PRs** — authored by me and still in review, so I can follow up
on reviewers. Use the code-mcp `get_user_inbox` `authored_by_me` view (or
`get_review_items` with my author email + lifecycle `in_review`). For each, show the
title, age/last-update, and **reviewer/approval status** (who still needs to review,
or if it's approved and ready to land) — that's the signal for who to nudge.

If a bucket is empty, say so ("no reviews pending" / "no open diffs"). If my Uber email
is needed and unknown, ask rather than guess (domains vary: @uber.com vs @ext.uber.com).
(Personal github.com PRs are separate — `bash ~/.claude/scripts/morning-prep.sh prs`.)

## Output format
Finish with a tight summary in this shape:

```
☀️  Morning — <date>
🔐 Cert: <status>   💻 GoLand: <status>
📅 Meetings (N):   <first/next few>
💬 Slack:          <n DMs, m mentions — top items>
👀 To review (N):  <oldest / most urgent waiting on me>
🔀 My diffs (N):   <stalest one + who to nudge>
⚡ Today's first thing: <the one item starting soonest or most urgent>
```

Keep the whole thing scannable in ~15 seconds.
