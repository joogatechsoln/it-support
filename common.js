// Shared by mobile-app.html and desktop-admin.html (and unit tested in Node).
(function (root) {
  const ENTITIES = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

  // Use for EVERY database or AI string placed into innerHTML.
  function esc(value) {
    return String(value ?? '').replace(/[&<>"']/g, c => ENTITIES[c]);
  }

  function safeUrl(value) {
    return /^https:\/\//i.test(String(value)) ? String(value) : '';
  }

  function inline(text) {
    return esc(text)
      .split(/(`[^`\n]+`)/)
      .map((part, i) => i % 2
        ? `<code>${part.slice(1, -1)}</code>`
        : part.replace(/\*\*([^*\n]+)\*\*/g, '<strong>$1</strong>').replace(/^#{1,6} +(.+)$/gm, '<strong>$1</strong>'))
      .join('');
  }

  // Deliberately tiny Markdown subset. All input is escaped; no raw HTML or links.
  function renderMarkdown(text) {
    return String(text ?? '')
      .split(/^[ \t]*```[^\n]*$/m)
      .map((part, i) => i % 2
        ? `<pre><code>${esc(part.replace(/^\n|\n$/g, ''))}</code></pre>`
        : inline(part.replace(/^\n+|\n+$/g, '')).replace(/\n/g, '<br>'))
      .join('');
  }

  function renderReply(reply) {
    let html = renderMarkdown(reply.result);
    if (reply.truncated) html += '<div class="ai-meta">Answer cut off. Ask "continue".</div>';
    if (reply.sources?.length) {
      html += '<div class="ai-meta">Microsoft Learn pages searched:<ol>' + reply.sources.map(s =>
        `<li><a href="${esc(safeUrl(s.url))}" target="_blank" rel="noopener noreferrer">${esc(s.title)}</a></li>`).join('') + '</ol></div>';
    } else {
      html += '<div class="ai-meta">No documentation sources for this answer. Verify before acting.</div>';
    }
    if (reply.model) html += `<div class="ai-meta">AI-generated · ${esc(reply.model)}</div>`;
    return html;
  }

  // Calls /api/ai with the signed-in user's Supabase token. Throws on failure.
  async function askAssistant(sb, messages, audience) {
    const { data } = await sb.auth.getSession();
    const response = await fetch('/api/ai', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${data.session?.access_token || ''}` },
      body: JSON.stringify({ messages, audience }),
    });
    const body = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(body.error || `AI request failed (${response.status}).`);
    return body;
  }

  const api = { esc, safeUrl, renderMarkdown, renderReply, askAssistant };
  if (typeof module !== 'undefined') module.exports = api;
  else Object.assign(root, api);
})(this);
