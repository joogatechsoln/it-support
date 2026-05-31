# IT Support Desk

Static IT support ticketing app with a Supabase backend, a mobile user flow, an admin dashboard, and an optional Vercel serverless AI proxy.

## Pages

- `index.html` - entry page with links to both app surfaces
- `mobile-app.html` - staff/mobile ticket submission app
- `desktop-admin.html` - admin dashboard

## Required setup

1. Create a Supabase project.
2. Run `supabase-schema.sql` in the Supabase SQL editor.
3. Confirm `mobile-app.html` and `desktop-admin.html` contain your Supabase project URL and anon key.
4. Create your first account, then promote it to admin:

```sql
UPDATE public.profiles
SET role = 'admin'
WHERE id = (
  SELECT id FROM auth.users WHERE email = 'your@email.com'
);
```

## Vercel environment variables

Set this only if you want the AI chat to work:

```text
RAPIDAPI_KEY=your_rapidapi_key
```

The key is used by `api/ai.js` and should never be committed to GitHub.
