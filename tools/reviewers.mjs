// The reviewers for review-pr.mjs, in the order they are tried. None of them gets any tool.
import { existsSync, writeFileSync } from 'node:fs';
import { delimiter, join } from 'node:path';

const AGY_MODEL = 'gemini-helium-high';
export const AGY_SETTINGS = {
  toolPermission: 'strict', useG1Credits: false,
  statusLine: { enabled: false }, title: { enabled: false },
  permissions: { allow: [], ask: [], deny: [
    'read_file(*)', 'write_file(*)', 'read_url(*)', 'execute_url(*)',
    'command(*)', 'unsandboxed(*)', 'mcp(*)'
  ] }
};
export const OPENCODE_CONFIG = {
  permissions: [{ action: '*', resource: '*', effect: 'deny' }],
  policies: [{ action: 'tool.use', resource: '*', effect: 'deny' }]
};

// A reason written here, so its message is safe to print.
class Unavailable extends Error {}

// The npm launcher on Windows is a .cmd file, which cannot be run without a shell.
export function opencodeBinary(env = process.env) {
  if (process.platform !== 'win32') return 'opencode';
  for (const folder of (env.PATH ?? env.Path ?? '').split(delimiter).filter(Boolean)) {
    for (const file of [join(folder, 'opencode.exe'),
      join(folder, 'node_modules', '@opencode', 'cli', 'bin', 'opencode.exe')]) {
      if (existsSync(file)) return file;
    }
  }
  return 'opencode';
}

function checkQuota(usage) {
  const rows = usage.split(/\r?\n/).map(line => line.split('\t'));
  for (const window of ['Weekly', 'Five Hour']) {
    const row = rows.find(([group, label]) => group === 'Gemini Models' && label === window + ' Limit Remaining');
    if (!row || !/^(?:100|[1-9]?\d)%$/.test(row[2])) throw new Unavailable('included usage cannot be confirmed');
    if (row[2] === '0%') throw new Unavailable(`no included ${window.toLowerCase()} quota remains`);
  }
}

function agy(execute, cwd, prompt) {
  checkQuota(execute('agy', ['usage'], cwd));
  return execute('agy', ['--model', AGY_MODEL, '--sandbox', '--disable-slash-commands',
    '--settings', JSON.stringify(AGY_SETTINGS), '--print-timeout', '600s', '--print', prompt], cwd);
}

const opencode = model => (execute, cwd, prompt) => {
  writeFileSync(join(cwd, 'opencode.jsonc'), JSON.stringify(OPENCODE_CONFIG));
  const binary = opencodeBinary();
  if (!execute(binary, ['--standalone', 'models'], cwd).split(/\r?\n/).includes(model)) {
    throw new Unavailable('model is not listed');
  }
  return execute(binary, ['--standalone', 'run', '--model', model, '--archived', '--', prompt], cwd);
};

export const REVIEWERS = [
  { name: `agy ${AGY_MODEL}`, ask: agy },
  { name: 'OpenCode ollama-cloud/deepseek-v4.1-flash:1214', ask: opencode('ollama-cloud/deepseek-v4.1-flash:1214') },
  { name: 'OpenCode opencode-go/deepseek-v4.1-flash', ask: opencode('opencode-go/deepseek-v4.1-flash') }
];

const reason = error => error.code === 'ENOENT' ? 'not installed'
  : error.code === 'ETIMEDOUT' ? 'timed out'
  : error instanceof Unavailable ? error.message
  // Other messages can contain the whole command line, diff included.
  : `command failed (${error.status ?? error.signal ?? error.code ?? 'unknown'})`;

// Returns a function that asks the first reviewer still working. A reviewer that
// fails is dropped for the rest of the run.
export function reviewChain(execute, cwd, say = console.log) {
  let next = 0;
  return prompt => {
    for (; next < REVIEWERS.length; next++) {
      const { name, ask } = REVIEWERS[next];
      try {
        const answer = ask(execute, cwd, prompt).trim();
        if (!answer) throw new Unavailable('no answer returned');
        return { name, answer };
      } catch (error) {
        say(`${name} unavailable: ${reason(error)}`);
      }
    }
    return null;
  };
}
