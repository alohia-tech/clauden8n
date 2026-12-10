# Gmail → Claude draft replies (local n8n)

An n8n workflow, running on this PC at http://localhost:5678, that checks Gmail every 5 minutes while n8n is running. For each new email that needs a reply, it has Claude write one and saves it as a **draft in the same thread**. Nothing is ever sent automatically: you review the draft and send it yourself.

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
| `scripts/start-n8n.ps1` | Starts the local n8n server |
| `scripts/deploy.ps1` | Fills in the placeholders from `.env` and creates or updates the workflow through the n8n API |
| `scripts/pull.ps1` | Downloads the live workflow back into the repo after you edit it in the n8n editor |
| `.env.example` | Settings template; copy it to `.env`, which is never committed |

## Install n8n locally (done once)

n8n is installed without admin rights in `%LOCALAPPDATA%\n8n-local`:
- `node-v24.22.3-win-x64\` is a portable Node 24. n8n's native modules have no builds for Node 26 yet.
- `app\` is n8n 2.50.9, installed with that Node's `npm install --prefix app n8n@2.50.9`.

To remove n8n completely, delete that folder and `%USERPROFILE%\.n8n`, which holds n8n's data.

## One-time setup

1. **Start n8n**: run `.\scripts\start-n8n.ps1` and leave that window open. Open http://localhost:5678 and create the owner account. This account is local and only exists on this PC.
2. **API key**: in n8n, go to **Settings → n8n API → Create an API key**. The API is at `http://localhost:5678/api/v1`.
3. **Google OAuth client**: local n8n has no one-click Google sign-in, so you create your own client:
   1. At console.cloud.google.com, create a project and enable the **Gmail API**.
   2. Under **OAuth consent screen**, choose *External*, fill in the app name and your email, and add yourself as a **test user**.
   3. Under **Credentials → Create credentials → OAuth client ID**, choose type *Web application* and add the redirect URI `http://localhost:5678/rest/oauth2-credential/callback`.
   4. Copy the client ID and client secret.
4. **n8n credentials** (in n8n, **Credentials → Add credential**):
   - **Gmail OAuth2 API**: paste the client ID and secret, then click *Sign in with Google*. Google warns that the app is unverified; continue, since it's your own app. Name it `Gmail account`.
   - **Anthropic API**: paste an API key from console.anthropic.com. Name it `Anthropic account`.
   - Open each credential and copy its ID from the last part of the browser URL.
5. **Gmail label**: in Gmail, create a label named exactly `AI-Drafted`.
6. **Find the label ID**: in n8n, open a blank workflow and add a **Gmail** node with Resource **Label** and Operation **Get Many**. Execute it and copy the `id` of `AI-Drafted`, which looks like `Label_123…`. Then delete that scratch workflow.
7. **`.env`**: copy `.env.example` to `.env` and fill in every value. `N8N_BASE_URL` is already set to `http://localhost:5678`.

While the Google app stays in *Testing* mode, Google expires its sign-in after 7 days. When Gmail nodes start failing with an auth error, open the Gmail credential in n8n and click *Sign in with Google* again.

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

- n8n runs only while `start-n8n.ps1` is open and the PC is awake. Mail that arrives in the meantime is picked up on the next poll, as long as it is still unread.
- Each email that reaches Claude costs one API call. Skipped senders cost nothing.
- Email content is sent to the Claude API. Don't point this at a mailbox whose mail must not leave your Google account.
- The workflow only creates drafts and adds labels. It never sends, deletes or archives mail.
