# IT Support Desk — Supabase Setup Guide

Complete setup takes about 10 minutes.

---

## Step 1 — Create a Supabase project

1. Go to **https://supabase.com** → Sign up free
2. Click **New project**
3. Name it: `IT Support Desk`
4. Set a strong database password (save it)
5. Choose region closest to you (e.g. West EU for Uganda/Africa)
6. Click **Create new project** — wait ~2 minutes

---

## Step 2 — Run the database schema

1. In Supabase, go to **SQL Editor** (left sidebar)
2. Click **New query**
3. Open `supabase-schema.sql` from this folder
4. Copy the entire contents and paste into the SQL editor
5. Click **Run** (or press Ctrl+Enter)
6. You should see: `Success. No rows returned`
7. Repeat with `supabase-microsoft-content.sql` to add the Microsoft Entra and Azure guides

Already running an older version? Run `supabase-security-fix.sql` first, **immediately** (see README).

---

## Step 3 — Get your API keys

1. In Supabase go to **Settings** → **API**
2. Copy these two values:

```
Project URL:   https://xxxxxxxxxxxxxxxxxxxx.supabase.co
anon/public:   eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

---

## Step 4 — Add your keys to both HTML files

Open **mobile-app.html** and **desktop-admin.html** in VS Code or any text editor.

Find this section near the top of the `<script>` block in each file:

```javascript
const SUPABASE_URL = 'https://YOUR_PROJECT.supabase.co';
const SUPABASE_ANON_KEY = 'YOUR_ANON_KEY_HERE';
```

Replace with your actual values:

```javascript
const SUPABASE_URL = 'https://abcdefghijklmnop.supabase.co';
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSI...';
```

Do this in **both files**.

---

## Step 5 — Create the storage bucket

1. In Supabase go to **Storage** (left sidebar)
2. Click **New bucket**
3. Name: `ticket-photos`
4. Toggle **Public bucket** OFF (keep private)
5. Click **Create bucket**

---

## Step 6 — Create your first admin account

### Option A — Through the app (easiest):
1. Open `mobile-app.html` in a browser
2. Click **Create account**
3. Fill in your details and sign up
4. Check your email and click the confirmation link
5. Then go to Supabase → **SQL Editor** → run:

```sql
UPDATE public.profiles
SET role = 'admin'
WHERE id = (
  SELECT id FROM auth.users WHERE email = 'your@email.com'
);
```

6. Now open `desktop-admin.html` and sign in with the same credentials

### Option B — Invite users from Supabase:
1. Supabase → **Authentication** → **Users** → **Invite user**
2. Enter the admin's email
3. They'll receive an invite email with a login link
4. After they sign in, run the SQL above to grant admin role

---

## Step 7 — Enable email confirmations (optional)

By default Supabase requires email confirmation on signup.

To disable for internal testing:
1. Supabase → **Authentication** → **Settings**
2. Toggle **Enable email confirmations** OFF

To keep it on (recommended for production):
- Users must click the confirmation link in their email before logging in
- The confirmation email comes from Supabase by default

---

## Step 8 — Configure email sender (optional)

For production, set up a custom SMTP so emails come from your domain:
1. Supabase → **Settings** → **Auth** → **SMTP Settings**
2. Configure with your email provider (Gmail, SendGrid, Resend, etc.)

---

## Step 9 — Test the full flow

1. **Mobile (end user flow):**
   - Open `mobile-app.html` in Chrome on your phone or desktop
   - Sign up with a regular user account
   - Browse issues → start a troubleshooter → raise a ticket
   - Check "My Tickets" to see it submitted

2. **Desktop (admin flow):**
   - Open `desktop-admin.html` in Chrome on your desktop
   - Sign in with your admin account
   - The ticket appears instantly in the dashboard (realtime!)
   - Click the ticket → add a comment → change status → save resolution
   - The user sees the comment and status update in "My Tickets"

---

## Quick reference — where keys go

| File | Variable | Value |
|------|----------|-------|
| `mobile-app.html` | `SUPABASE_URL` | Your project URL |
| `mobile-app.html` | `SUPABASE_ANON_KEY` | Your anon key |
| Vercel environment | `FREELLMAPI_BASE_URL`, `FREELLMAPI_API_KEY`, `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Optional, required only for AI chat (see README) |
| `desktop-admin.html` | `SUPABASE_URL` | Your project URL |
| `desktop-admin.html` | `SUPABASE_ANON_KEY` | Your anon key |

---

## Database tables created

| Table | Purpose |
|-------|---------|
| `profiles` | User accounts (extends Supabase auth) |
| `tickets` | All support tickets |
| `comments` | Ticket comments (user-visible + internal) |
| `sessions` | Troubleshooter session logs |
| `support_categories` | Editable issue categories shown in the mobile app |
| `support_issues` | Editable troubleshooting guides and steps |

---

## Security notes

- **Row-level security (RLS)** is enabled on all tables
- Users can only see their own tickets
- Admins can see all tickets
- Internal comments are hidden from users
- Photos are stored privately — only accessible to the uploader and admins
- The `anon` key in the HTML is safe to expose — RLS enforces all permissions

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| "Access denied — admin accounts only" | Run the SQL to set role='admin' for your email |
| Tickets not appearing in realtime | Check Supabase → Database → Replication → `tickets` table is enabled |
| Photo upload fails | Confirm the `ticket-photos` storage bucket exists |
| Sign up email not arriving | Check spam folder, or disable email confirmation in Supabase Auth settings |
| `Failed to fetch` error | Your SUPABASE_URL or SUPABASE_ANON_KEY is wrong — double-check |
| CORS error | Make sure you're opening the HTML files in a browser (not directly from file://), or deploy to any web host |

---

*All data lives in your Supabase project — you own it completely.*
