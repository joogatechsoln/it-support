// Run with: node --test tests/*.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const { redact, scrubForSearch } = require('../lib/redact');
const { isMicrosoftTopic, parseResults } = require('../lib/mslearn');
const { buildSystemPrompt } = require('../lib/prompts');
const { esc, renderMarkdown, safeUrl } = require('../common');

test('redacts common secrets', () => {
  const secret = 'S3cretValue123';
  const samples = [
    `password: ${secret}`, `Password=${secret};Server=x`, `AccountKey=${secret}==;`, `SharedAccessKey=${secret}`,
    `https://a.blob.core.windows.net/c?sv=1&sig=${secret}`, `client_secret=${secret}&grant_type=x`,
    `{"clientSecret": "${secret}"}`, `Authorization: Bearer ${secret}${secret}`,
    `az login --password ${secret}`, `my password is ${secret}`,
  ];
  for (const s of samples) assert.ok(!redact(s).includes(secret), `leaked in: ${s} -> ${redact(s)}`);
  assert.equal(redact('abc8Q~abcdefghijklmnopqrstuvwxyz0123456'), '[REDACTED CLIENT SECRET]');
  assert.equal(redact('eyJhbGciOiJSUzI1.eyJzdWIiOiIxMjM0.c2lnbmF0dXJl'), '[REDACTED TOKEN]');
  assert.equal(redact('-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----'), '[REDACTED PRIVATE KEY]');
  assert.equal(redact('jane.doe_ext#EXT#@contoso.com'), '[email]');
});

test('keeps the details needed for troubleshooting', () => {
  for (const s of [
    'AADSTS7000222: The provided client secret keys are expired', 'My password is expired',
    'Correlation ID 11111111-2222-3333-4444-555555555555', 'az keyvault secret show --vault-name v --name n',
    'Error: RequestDisallowedByPolicy',
  ]) assert.equal(redact(s), s);
});

test('search queries drop identifiers', () => {
  assert.equal(scrubForSearch('AADSTS50011 for a@b.com 10.0.0.4 11111111-2222-3333-4444-555555555555'), 'AADSTS50011 for');
});

test('topic detection', () => {
  for (const s of ['AADSTS53003', 'Conditional Access blocks me', 'my AKS cluster', 'Azure VM', 'Entra PIM']) assert.ok(isMicrosoftTopic(s), s);
  assert.ok(!isMicrosoftTopic('the printer has a paper jam'));
});

test('only learn.microsoft.com results are kept', () => {
  const mk = url => ({ title: 't', content: 'c', contentUrl: url });
  const out = parseResults({ content: [{ type: 'text', text: JSON.stringify({ results: [
    mk('https://learn.microsoft.com/a'), mk('https://learn.microsoft.com.evil.example/a'), mk('javascript:alert(1)')] }) }] });
  assert.equal(out.length, 1);
});

test('prompt never claims sources it does not have', () => {
  assert.match(buildSystemPrompt('admin', []), /do not claim to have checked/);
  assert.match(buildSystemPrompt('nonsense', []), /not administrators/);
});

test('rendering escapes HTML, including in code', () => {
  const evil = '<img src=x onerror=alert(1)>';
  for (const s of [evil, '`' + evil + '`', '```\n' + evil + '\n```', '**' + evil + '**', '## ' + evil]) {
    assert.ok(!renderMarkdown(s).includes('<img'), s);
  }
  assert.equal(esc('"\'<>&'), '&quot;&#39;&lt;&gt;&amp;');
  assert.equal(safeUrl('javascript:alert(1)'), '');
});

test('markdown keeps commands intact', () => {
  assert.equal(renderMarkdown('```\n# a **b**\n```'), '<pre><code># a **b**</code></pre>');
  assert.equal(renderMarkdown('Run `a ** b **`'), 'Run <code>a ** b **</code>');
});
