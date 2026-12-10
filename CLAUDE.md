# Project notes for Claude Code

A local n8n workflow (http://localhost:5678) that drafts Gmail replies with Google Gemini (free tier). See README.md for setup.
n8n runs on the portable Node 24 in `%LOCALAPPDATA%\n8n-local`, started by `scripts\start-n8n.ps1`. Don't use the system Node 26: n8n's native modules don't build on it.

## Rules
- `workflows/gmail-draft-replies.json` is the source of truth. Keep its `__PLACEHOLDERS__` (credential IDs, label ID, email, model, system prompt); never commit real IDs, API keys or the owner's email address.
- The system prompt lives only in `prompts/reply-system-prompt.md`. `deploy.ps1` inserts it into the "Build Gemini request" Code node as `__SYSTEM_PROMPT_JSON__`.
- Secrets live only in `.env` (gitignored). Don't print `.env` contents.
- The workflow must never send email. It may only create drafts and add labels.
- Scripts target Windows PowerShell 5.1: no `&&`, ternaries or `??`.
- After changing the workflow JSON, run `.\scripts\deploy.ps1 -DryRun` to check that it renders to valid JSON.
- Gemini is called through the HTTP Request node (`generateContent` with a JSON `responseSchema`, `googlePalmApi` credential) rather than n8n's LangChain nodes, because LangChain prompt templates break on `{}` braces.
