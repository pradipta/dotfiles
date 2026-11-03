---
description: Morning routine — warm ussh cert, reconnect GoLand, then digest meetings, email, calendar invites, Slack DMs/mentions, and open PRs.
---

Run my morning routine. Be concise; this is a daily standup-style digest, not an essay.

## Step 1 — Machine prep (run the helper script)
Run: `bash ~/.claude/scripts/morning-prep.sh all`

This warms the ussh certificate (I approve one MFA only if the cert is stale) and opens
the JetBrains Toolbox app so I can attach GoLand on the go-code devpod. Report cert
status and Toolbox launch result in one line each. If the script says the cert is still
valid, note that no MFA was needed.

## Step 2 — Today's meetings
Use the google-workspace skill to list today's Google Calendar events. My calendar is
`Asia/Kolkata` (IST) — render all times in IST unless my calendar says otherwise. Show
a compact timeline: time, title, and a join link if present. Flag any conflicts or
anything starting within the next 60 minutes.

Gotcha: `calendar.py update` ignores `--timezone` and reads a naive datetime as UTC.
Always pass the offset inline (`2026-01-31T16:00:00+05:30`), then re-read the event to
confirm the time actually landed where you meant.

## Step 3 — Email & calendar invites
Use the google-workspace skill.

**A. Unread email** — `gmail.py triage --max 25`. Group into three buckets, newest
first, one line each:
- **Needs action** — anything with a deadline, "[Action Required]", or a direct ask of me
- **Review requests** — CP/ERD/design reviews where I'm a listed stakeholder
- **FYI** — announcements, automated notices, no reply expected
Call out any deadline landing within 3 days.

**B. Calendar invites awaiting RSVP** — list upcoming events (next 7 days) where my own
`responseStatus` is `needsAction`, plus recent `Invitation:` / `Updated invitation:`
emails. Separate **new invites I haven't seen** from **long-standing recurring series
I've just never formally accepted** — only the first group is usually worth acting on.
Don't RSVP to anything without asking me first.

## Step 4 — Slack DMs & mentions
Use the slack skill to surface unread DMs and @-mentions from the last ~16 hours.
Group by conversation, one-line summary each, newest first. Skip channel noise I'm not
tagged in. Call out anything that looks like it needs a reply today.

## Step 5 — Diffs / PRs (two buckets)
Show both of these as separate groups, one line each, most urgent/stalest first:

Use the code-mcp `search_review_items` tool for both buckets:

**A. Waiting on my review** — `state:open reviewer:@me sort:updated_asc`
**B. My own open diffs/PRs** — `state:open author:@me sort:updated_asc`

For bucket A, separate items whose `source_status` is *needs review* (genuinely waiting
on me) from ones already **accepted** (waiting on their author to land) — only the first
group is actionable. For bucket B, show title, age/last-update, and **reviewer/approval
status** (who still needs to review, or if it's approved and ready to land) — that's the
signal for who to nudge. For GitHub PRs, `get_github_pull_request_metadata` with
`_response_fields` gives requested reviewers and review-comment count without pulling the
whole description.

Do NOT use `get_user_inbox` — it rejects `user_email` ("no longer supported; use
user_name") while its schema still accepts only `user_email`, so it is broken both ways.
`@me` in search needs no email, so nothing to ask for.

If a bucket is empty, say so ("no reviews pending" / "no open diffs").
(Personal github.com PRs are separate — `bash ~/.claude/scripts/morning-prep.sh prs`.)

## Output format
Finish with a tight summary in this shape:

```
☀️  Morning — <date>
🔐 Cert: <status>   💻 GoLand: <status>
📅 Meetings (N):   <first/next few>
📧 Email (N):      <n unread — top action item + any deadline <3d>
📨 Invites (N):    <new invites awaiting RSVP>
💬 Slack:          <n DMs, m mentions — top items>
👀 To review (N):  <oldest / most urgent waiting on me>
🔀 My diffs (N):   <stalest one + who to nudge>
⚡ Today's first thing: <the one item starting soonest or most urgent>
```

Keep the whole thing scannable in ~15 seconds.
