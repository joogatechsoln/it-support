// AI proxy: browser -> this function -> your self-hosted FreeLLMAPI router.
// https://github.com/tashfeenahmed/freellmapi
const { redact, scrubForSearch } = require('../lib/redact');
const { searchDocs, isMicrosoftTopic } = require('../lib/mslearn');
const { buildSystemPrompt } = require('../lib/prompts');

const MAX_MESSAGES = 12;
const MAX_MESSAGE_CHARS = 8000;
const MAX_TOTAL_CHARS = 32000;
const RATE_LIMIT = 12; // requests per user per minute, per warm instance (best effort)
const hits = new Map();

function rateLimited(userId) {
  const now = Date.now();
  const recent = (hits.get(userId) || []).filter(t => now - t < 60000);
  if (recent.length >= RATE_LIMIT) { hits.set(userId, recent); return true; }
  recent.push(now);
  hits.set(userId, recent);
  return false;
}

// Only user/assistant turns are accepted; a client-sent "system" turn is dropped.
function cleanMessages(input) {
  if (!Array.isArray(input)) return null;
  const turns = input
    .filter(m => m && (m.role === 'user' || m.role === 'assistant') && typeof m.content === 'string' && m.content.trim())
    .slice(-MAX_MESSAGES)
    .map(m => ({ role: m.role, content: redact(m.content.slice(0, MAX_MESSAGE_CHARS)) }));
  let total = turns.reduce((n, m) => n + m.content.length, 0);
  while (turns.length > 1 && total > MAX_TOTAL_CHARS) total -= turns.shift().content.length;
  return turns.length && turns[turns.length - 1].role === 'user' ? turns : null;
}

// Confirms the caller is signed in, and reads their role using their own token (RLS applies).
async function authenticate(req, env) {
  const token = /^Bearer (.+)$/.exec(req.headers.authorization || '')?.[1];
  if (!token) return null;
  const base = env.SUPABASE_URL.replace(/\/+$/, '');
  const headers = { apikey: env.SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` };
  const signal = AbortSignal.timeout(8000);
  const userRes = await fetch(`${base}/auth/v1/user`, { headers, signal });
  if (!userRes.ok) return null;
  const user = await userRes.json();
  if (!user?.id) return null;
  const profileRes = await fetch(`${base}/rest/v1/profiles?select=role&id=eq.${encodeURIComponent(user.id)}`, { headers, signal });
  const rows = profileRes.ok ? await profileRes.json() : [];
  return { id: user.id, isAdmin: rows[0]?.role === 'admin' };
}

function searchQuery(messages) {
  const asked = messages.filter(m => m.role === 'user').map(m => m.content);
  let text = asked[asked.length - 1];
  // Follow-ups such as "still failing" need the previous question for context.
  if (text.length < 60 && asked.length > 1) text = `${asked[asked.length - 2].slice(0, 200)} ${text}`;
  return scrubForSearch(text).slice(0, 350);
}

module.exports = async function handler(req, res) {
  if (req.method !== 'POST') {
    res.setHeader('Allow', 'POST');
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const env = process.env;
  const missing = ['FREELLMAPI_BASE_URL', 'FREELLMAPI_API_KEY', 'SUPABASE_URL', 'SUPABASE_ANON_KEY'].filter(k => !env[k]);
  if (missing.length) {
    console.error('AI proxy missing environment variables:', missing.join(', '));
    return res.status(500).json({ error: 'AI service is not configured.' });
  }

  try {
    const user = await authenticate(req, env);
    if (!user) return res.status(401).json({ error: 'Please sign in again to use the AI assistant.' });
    if (rateLimited(user.id)) return res.status(429).json({ error: 'Too many requests. Wait a minute and try again.' });

    const messages = cleanMessages(req.body?.messages);
    if (!messages) return res.status(400).json({ error: 'messages must end with a non-empty user message.' });

    // Admin mode is decided by the database role, never by the browser alone.
    const audience = req.body?.audience === 'admin' && user.isAdmin ? 'admin' : 'user';

    let docs = [];
    const query = searchQuery(messages);
    const conversation = messages.map(m => m.content).join('\n');
    if (env.AI_DOCS_GROUNDING !== 'off' && query && isMicrosoftTopic(conversation)) {
      try {
        docs = await searchDocs(query, { url: env.MSLEARN_MCP_URL || undefined });
      } catch (error) {
        console.warn('Microsoft Learn search unavailable:', error.message);
      }
    }

    const base = env.FREELLMAPI_BASE_URL.replace(/\/+$/, '').replace(/\/v1$/, '');
    const upstream = await fetch(`${base}/v1/chat/completions`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${env.FREELLMAPI_API_KEY}` },
      signal: AbortSignal.timeout(45000),
      body: JSON.stringify({
        model: env.FREELLMAPI_MODEL || 'auto:smart',
        messages: [{ role: 'system', content: buildSystemPrompt(audience, docs) }, ...messages],
        temperature: 0.2,
        max_tokens: audience === 'admin' ? 2000 : 900,
        stream: false,
      }),
    });

    const data = await upstream.json().catch(() => ({}));
    if (!upstream.ok) {
      console.error('FreeLLMAPI error', upstream.status, data.error?.message || '');
      if (upstream.status === 429) return res.status(429).json({ error: 'All free AI models are busy or out of quota. Try again shortly.' });
      return res.status(502).json({ error: 'The AI provider could not answer. Try again, or raise a ticket.' });
    }

    const result = data.choices?.[0]?.message?.content;
    if (typeof result !== 'string' || !result.trim()) {
      return res.status(502).json({ error: 'The AI provider returned an empty answer. Try again.' });
    }

    return res.status(200).json({
      result,
      truncated: data.choices[0].finish_reason === 'length',
      sources: docs.map(({ title, url }) => ({ title, url })),
      model: upstream.headers.get('x-routed-via') || data.model || null,
      audience,
    });
  } catch (error) {
    console.error('AI proxy failure:', error);
    const timedOut = error.name === 'TimeoutError' || error.name === 'AbortError';
    return res.status(timedOut ? 504 : 502).json({
      error: timedOut ? 'The AI service took too long to answer. Try again.' : 'The AI service could not be reached.',
    });
  }
};
