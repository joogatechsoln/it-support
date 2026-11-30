// Strips credentials before text leaves our server. Free-tier AI providers may
// log prompts, so treat everything sent to them as visible to a third party.
// This is a safety net based on patterns, NOT a guarantee.
const RULES = [
  [/-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----|$)/g, '[REDACTED PRIVATE KEY]'],
  [/\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*/g, '[REDACTED TOKEN]'],
  [/\b(Bearer)\s+[A-Za-z0-9._~+/=-]{16,}/gi, '$1 [REDACTED]'],
  // Connection strings (Storage, Service Bus, SQL ...)
  [/\b(AccountKey|SharedAccessKey|SharedAccessSignature|Password|Pwd)=("[^"]*"|'[^']*'|[^;\s"']+)/gi, '$1=[REDACTED]'],
  // SAS signatures and OAuth form fields
  [/([?&](?:sig|client_secret|code|refresh_token|access_token|id_token)=)[^&\s"']+/gi, '$1[REDACTED]'],
  // Entra application client secrets
  [/(?<![A-Za-z0-9_~.-])[A-Za-z0-9_~.-]{3}\dQ~[A-Za-z0-9_~.-]{31,34}(?![A-Za-z0-9_~.-])/g, '[REDACTED CLIENT SECRET]'],
  [/\b((?:client[_ -]?secret|api[_ -]?key|password|passwd|pwd|secret|token)["']?\s*[:=]\s*)("[^"\n]*"|'[^'\n]*'|[^\s,;"']+)/gi, '$1[REDACTED]'],
  [/(--(?:password|client-secret|secret|account-key|sas-token|admin-password)[ =])("[^"]*"|'[^']*'|\S+)/gi, '$1[REDACTED]'],
  // "my password is Summer2026!" (value must contain a digit or symbol, so "password is expired" survives)
  [/\b(pass(?:word|code)\s+is\s+)(?=\S*[\d!@#$%^&*])\S+/gi, '$1[REDACTED]'],
  // Email addresses / UPNs
  [/\b[A-Za-z0-9._%+#-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b/g, '[email]'],
];

function redact(text) {
  return RULES.reduce((out, [re, sub]) => out.replace(re, sub), String(text));
}

// Search queries need even less context: also drop IDs and IP addresses.
function scrubForSearch(text) {
  return redact(text)
    .replace(/\[(REDACTED[^\]]*|email)\]/g, ' ')
    .replace(/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/gi, ' ')
    .replace(/\b(?:\d{1,3}\.){3}\d{1,3}\b/g, ' ')
    .replace(/https?:\/\/\S+/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

module.exports = { redact, scrubForSearch };
