// Minimal client for the public Microsoft Learn MCP server (Streamable HTTP).
// Docs: https://learn.microsoft.com/en-us/training/support/mcp
// Use is subject to the Microsoft Learn Terms of Use.
// Every failure is non-fatal: the assistant still answers, just without sources.
const DEFAULT_URL = 'https://learn.microsoft.com/api/mcp';
const SEARCH_TOOL = 'microsoft_docs_search';

const MICROSOFT_TOPIC = /\b(entra|azure|azuread|aad|aadsts\w*|intune|conditional access|mfa|multi-?factor|authenticator|sspr|passkey|fido2|windows hello|single sign-?on|sso|saml|oidc|oauth|scim|pim|privileged identity|tenant|app registration|enterprise app\w*|service principal|managed identity|global secure access|private access|internet access|verified id|external id|b2[bc]|microsoft 365|m365|office 365|exchange online|sharepoint|onedrive|teams|defender|sentinel|purview|bicep|arm template|resource group|subscription|nsg|vnet|expressroute|application gateway|front door|key vault|blob|cosmos ?db|app service|function app|aks|logic apps?|microsoft graph|kusto|kql)\b/i;

function isMicrosoftTopic(text) {
  return MICROSOFT_TOPIC.test(text);
}

async function readRpc(response, id) {
  const body = await response.text();
  if (!(response.headers.get('content-type') || '').includes('text/event-stream')) {
    return JSON.parse(body);
  }
  for (const event of body.split(/\r?\n\r?\n/)) {
    const data = event.split(/\r?\n/).filter(l => l.startsWith('data:')).map(l => l.slice(5).trim()).join('\n');
    if (!data) continue;
    const message = JSON.parse(data);
    if (message.id === id) return message;
  }
  throw new Error('No response in event stream.');
}

function isLearnUrl(value) {
  try {
    const u = new URL(value);
    return u.protocol === 'https:' && u.hostname === 'learn.microsoft.com';
  } catch { return false; }
}

function parseResults(result) {
  let items = result?.structuredContent?.results;
  if (!items) {
    items = [];
    for (const block of result?.content || []) {
      if (block.type !== 'text') continue;
      try {
        const parsed = JSON.parse(block.text);
        items.push(...(Array.isArray(parsed) ? parsed : parsed.results || []));
      } catch { /* not JSON: we cannot attribute it to a URL, so skip it */ }
    }
  }
  return items
    .map(r => ({ title: String(r.title || 'Microsoft Learn'), url: r.contentUrl || r.url, content: String(r.content || '') }))
    .filter(r => r.content && isLearnUrl(r.url));
}

async function searchDocs(query, { url = DEFAULT_URL, timeoutMs = 7000, limit = 4 } = {}) {
  const signal = AbortSignal.timeout(timeoutMs);
  const headers = { 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream' };
  const post = payload => fetch(url, { method: 'POST', headers, signal, body: JSON.stringify({ jsonrpc: '2.0', ...payload }) });

  const init = await post({
    id: 1,
    method: 'initialize',
    params: { protocolVersion: '2025-03-26', capabilities: {}, clientInfo: { name: 'it-support-desk', version: '1.0.0' } },
  });
  if (!init.ok) throw new Error(`initialize failed (${init.status})`);
  const session = init.headers.get('mcp-session-id');
  if (session) headers['mcp-session-id'] = session;
  const initBody = await readRpc(init, 1);
  headers['mcp-protocol-version'] = initBody.result?.protocolVersion || '2025-03-26';
  await (await post({ method: 'notifications/initialized' })).text();

  const call = await post({ id: 2, method: 'tools/call', params: { name: SEARCH_TOOL, arguments: { query } } });
  if (!call.ok) throw new Error(`search failed (${call.status})`);
  const reply = await readRpc(call, 2);
  if (reply.error || reply.result?.isError) throw new Error(reply.error?.message || 'search tool error');
  return parseResults(reply.result).slice(0, limit);
}

module.exports = { searchDocs, isMicrosoftTopic, parseResults };
