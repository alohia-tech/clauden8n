# Project notes for Claude Code

n8n Cloud workflow that drafts Gmail replies with Claude. See README.md for setup.

## Rules
- `workflows/gmail-draft-replies.json` is the source of truth. Keep its `__PLACEHOLDERS__` (credential IDs, label ID, email, model, system prompt); never commit real IDs, API keys or the owner's email address.
- The system prompt lives only in `prompts/reply-system-prompt.md`. `deploy.ps1` inserts it into the "Build Claude request" Code node as `__SYSTEM_PROMPT_JSON__`.
- Secrets live only in `.env` (gitignored). Don't print `.env` contents.
- The workflow must never send email. It may only create drafts and add labels.
- Scripts target Windows PowerShell 5.1: no `&&`, ternaries or `??`.
- After changing the workflow JSON, run `.\scripts\deploy.ps1 -DryRun` to check that it renders to valid JSON.
- Claude is called through the HTTP Request node (Messages API, structured output) rather than n8n's LangChain nodes, because LangChain prompt templates break on `{}` braces.
