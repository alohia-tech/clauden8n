# Gmail → Claude draft replies (n8n Cloud)

An n8n workflow that checks Gmail every 5 minutes. For each new email that needs a reply, it has Claude write one and saves it as a **draft in the same thread**. Nothing is ever sent automatically: you review the draft and send it yourself.

Every email the workflow has handled gets the Gmail label `AI-Drafted`, so it is processed only once.

## How it works

```
Gmail Trigger ─► Classify sender ─► Skip? ──yes──────────────────────────────────────► Label AI-Drafted
                                      └─no─► Get thread ─► Build Claude request ─► Claude: write reply
                                                ─► Parse reply ─► Needs reply? ─yes─► Create draft ─► Label AI-Drafted
                                                                               └─no───────────────► Label AI-Drafted
```

- **Classify sender** skips mail from you, no-reply and notification addresses, mailing lists and auto-submitted mail, without calling Claude.
- **Claude: write reply** calls the Claude Messages API with structured JSON output, `{needs_reply, reply_body}`. Claude also decides that FYI mail or newsletters need no reply.
- The reply rules (tone, language, placeholders such as `[confirm date]`) are in [prompts/reply-system-prompt.md](prompts/reply-system-prompt.md).

## Files

| Path | What it is |
|------|-----------|
| `workflows/gmail-draft-replies.json` | The workflow, with `__PLACEHOLDERS__` instead of IDs and personal details |
| `prompts/reply-system-prompt.md` | Claude's instructions; inserted into the workflow at deploy time |
| `scripts/deploy.ps1` | Fills in the placeholders from `.env` and creates or updates the workflow through the n8n API |
| `scripts/pull.ps1` | Downloads the live workflow back into the repo after you edit it in the n8n editor |
| `.env.example` | Settings template; copy it to `.env`, which is never committed |

## One-time setup

1. **n8n Cloud**: sign up at n8n.io and note your instance URL, for example `https://yourname.app.n8n.cloud`.
2. **API key**: in n8n, go to **Settings → n8n API → Create an API key**.
3. **Credentials** (in n8n, **Credentials → Add credential**):
   - **Gmail OAuth2 API**: click *Sign in with Google*. Name it `Gmail account`.
   - **Anthropic API**: paste an API key from console.anthropic.com. Name it `Anthropic account`.
   - Open each credential and copy its ID from the last part of the browser URL.
4. **Gmail label**: in Gmail, create a label named exactly `AI-Drafted`.
5. **Find the label ID**: in n8n, open a blank workflow and add a **Gmail** node with Resource **Label** and Operation **Get Many**. Execute it and copy the `id` of `AI-Drafted`, which looks like `Label_123…`. Then delete that scratch workflow.
6. **`.env`**: copy `.env.example` to `.env` and fill in every value.

## Deploy

Run these in PowerShell from the project folder:

```powershell
.\scripts\deploy.ps1 -DryRun     # renders .deploy\rendered.local.json; sends nothing
.\scripts\deploy.ps1             # create/update the workflow (inactive)
.\scripts\deploy.ps1 -Activate   # create/update and start polling Gmail
```

If PowerShell refuses to run the scripts, allow local scripts for your user once:
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

## Test before activating

1. Deploy without `-Activate`.
2. From another address, send yourself an email that asks a question.
3. In n8n, open the workflow and click **Execute workflow**. Check each node's output.
4. In Gmail, the thread should have a draft reply and the `AI-Drafted` label, and nothing should have been sent.
5. Send a newsletter-style email or forward one from a no-reply address. It should get the label but no draft.
6. If all looks right, run `.\scripts\deploy.ps1 -Activate`.

If **Claude: write reply** fails with an `anthropic-version` error, n8n's Anthropic credential may be adding its own version header. Remove the `anthropic-version` header from the node and try again.

## Changing things

- **Reply style**: edit `prompts/reply-system-prompt.md`, then run `deploy.ps1`.
- **Model**: change `CLAUDE_MODEL` in `.env`, then run `deploy.ps1`. The default is `claude-opus-5-5`; `claude-sonnet-5-5` and `claude-haiku-5-5` are cheaper.
- **Which emails are checked**: edit the Gmail search in the Gmail Trigger node's `q` filter.
- **Edited in the n8n editor?** Run `.\scripts\pull.ps1`, review with `git diff`, then commit.

## Cost and privacy notes

- Each email that reaches Claude costs one API call. Skipped senders cost nothing.
- Email content is sent to the Claude API. Don't point this at a mailbox whose mail must not leave your Google account.
- The workflow only creates drafts and adds labels. It never sends, deletes or archives mail.
