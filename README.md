# IT Support Desk

Static IT support ticketing app with a Supabase backend, a mobile user flow, an admin dashboard, Microsoft Entra and Azure troubleshooting, and an optional AI assistant powered by a self-hosted [FreeLLMAPI](https://github.com/tashfeenahmed/freellmapi) router.

## Pages

- `index.html` - entry page with links to both app surfaces
- `mobile-app.html` - staff/mobile ticket submission app
- `desktop-admin.html` - admin dashboard

## Microsoft Entra and Azure support

| Part | What it does |
|------|--------------|
| Guide content | 17 Entra and Azure categories, 8 end-user guides, 40 admin guides |
| Mobile app | General IT / Entra / Azure tabs and the AI assistant (safe, non-admin advice) |
| Admin dashboard | AI Assistant (engineer mode), Guide Library, **Diagnose with AI** on tickets |
| AI proxy (`api/ai.js`) | Requires sign-in, redacts common secrets, searches Microsoft Learn, calls FreeLLMAPI |

Guides cover common problems, not every one. For the rest, the AI assistant gives suggestions based on the model's
knowledge plus any Microsoft Learn excerpts it retrieves. It can be wrong: verify before changing production, and
open a Microsoft support case when needed. The app does **not** connect to your Microsoft tenant or Azure
subscription, so it cannot read logs or make changes.

## Required setup

1. Create a Supabase project.
2. Run `supabase-schema.sql` in the Supabase SQL editor.
3. Run `supabase-microsoft-content.sql`.
4. Confirm `mobile-app.html` and `desktop-admin.html` contain your Supabase project URL and anon key.
5. Create your first account, then promote it to admin:

```sql
UPDATE public.profiles
SET role = 'admin'
WHERE id = (
  SELECT id FROM auth.users WHERE email = 'your@email.com'
);
```

### Upgrading an existing installation

> **Do step 1 now, even if you deploy nothing else.** Earlier versions let any user make themselves an admin.

1. Run `supabase-security-fix.sql`. Then check the admin list it prints. It does not demote anyone.
   If you find an admin you don't recognise, set their role to `user`, delete or ban the account, and treat ticket data as exposed.
2. Run `supabase-microsoft-content.sql`.
3. Set up the AI assistant (below) and redeploy.

## AI assistant (optional)

`browser -> Vercel /api/ai -> your FreeLLMAPI server -> free AI providers`

1. Host FreeLLMAPI on an always-on server. It cannot run on Vercel: see [deploy/freellmapi](deploy/freellmapi/README.md).
2. Add these Vercel environment variables (see `.env.example`):

| Variable | Required | Purpose |
|----------|----------|---------|
| `FREELLMAPI_BASE_URL` | yes | HTTPS address of your FreeLLMAPI gateway |
| `FREELLMAPI_API_KEY` | yes | Unified key from FreeLLMAPI. Never commit it |
| `SUPABASE_URL` | yes | Verifies the caller is signed in |
| `SUPABASE_ANON_KEY` | yes | Same anon key as in the HTML files |
| `FREELLMAPI_MODEL` | no | Default `auto:smart` |
| `AI_DOCS_GROUNDING` | no | `off` disables Microsoft Learn search |

`RAPIDAPI_KEY` is no longer used. Remove it from Vercel and revoke it.

### Data handling

- Chat text goes to whichever providers you enable in FreeLLMAPI. Check their data and usage terms.
- Common secret formats and email addresses are redacted first. This is pattern matching and will miss things.
  Names, tenant and resource names, IDs and IP addresses are generally **not** removed.
- For Microsoft-related questions, a shortened query (with emails, GUIDs, IPv4 addresses and URLs removed) goes to
  the public [Microsoft Learn MCP server](https://learn.microsoft.com/en-us/training/support/mcp), subject to the
  Microsoft Learn Terms of Use. If it is unavailable, answers show that no sources were used.
- The rate limit is per serverless instance, so it is best effort and not a hard quota.

## Tests

```bash
node --test tests/*.test.js
```
