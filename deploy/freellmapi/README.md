# Running FreeLLMAPI for the IT Support Desk

[FreeLLMAPI](https://github.com/tashfeenahmed/freellmapi) (MIT) is a long-running Node server with a SQLite database.
**It cannot run inside Vercel serverless functions.** Run it on an always-on machine with Docker: a small VPS, or a
server with a public IP and DNS name. A laptop on `localhost` is not reachable from Vercel.

```bash
cd deploy/freellmapi
cp .env.example .env        # set ENCRYPTION_KEY and DOMAIN
docker compose up -d
```

Open ports 80 and 443. Keep port 3001 closed.

From your own computer, open a tunnel, then browse to http://localhost:3001:

```bash
ssh -L 3001:127.0.0.1:3001 user@your-server
```

1. Create the dashboard account. If it asks for a setup code, read it with `docker compose logs freellmapi`.
2. On **Keys**, add your free provider keys. Add several, so there is somewhere to fail over to.
3. On the fallback chain, disable providers whose data terms you cannot accept (see below).
4. Copy the unified key into Vercel as `FREELLMAPI_API_KEY`, and set `FREELLMAPI_BASE_URL=https://your-domain`.

Test:

```bash
curl https://your-domain/v1/chat/completions \
  -H "Authorization: Bearer YOUR_UNIFIED_KEY" -H "Content-Type: application/json" \
  -d '{"model":"auto","messages":[{"role":"user","content":"Say OK"}]}'
```

`https://your-domain/` should return 404.

## Before using this with real company data

- Each upstream free tier has its own terms. Some may log prompts or train on them, and some restrict business or
  production use. Review the terms for every provider you enable.
- FreeLLMAPI describes its own limits: no frontier models, variable latency and no SLA. Read its README and
  disclaimer before relying on it.
- The app redacts common secret patterns and email addresses, but redaction cannot catch everything. Tenant names,
  resource names, IP addresses and log contents can still reach a provider.
- Back up the `freellmapi-data` volume and your `ENCRYPTION_KEY`.
