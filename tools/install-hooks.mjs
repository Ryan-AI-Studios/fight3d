// Sets up the pre-push art check: node tools/install-hooks.mjs
// The hooks folder belongs to the repository, so one run covers every worktree.
import { execFileSync } from 'node:child_process';
import { chmodSync, copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const MARK = '# fight3d art check';
const tools = fileURLToPath(new URL('./', import.meta.url));

export function install(root) {
  const hooks = resolve(root, execFileSync('git', ['rev-parse', '--git-path', 'hooks'],
    {cwd: root, encoding: 'utf8'}).trim());
  const hook = join(hooks, 'pre-push');
  if (existsSync(hook) && !readFileSync(hook, 'utf8').includes(MARK)) {
    throw Error(`${hook} is someone else's; it was left alone`);
  }
  mkdirSync(hooks, {recursive: true});
  // Copies, so that the check also runs in a worktree whose branch lacks these files.
  for (const file of ['art-rules.mjs', 'pre-push.mjs']) copyFileSync(join(tools, file), join(hooks, file));
  writeFileSync(hook, `#!/bin/sh
${MARK}
command -v node >/dev/null 2>&1 || { echo "WARNING: node not found, art not checked" >&2; exit 0; }
exec node "$(dirname "$0")/pre-push.mjs"
`);
  chmodSync(hook, 0o755);
  return hook;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.length > 2) throw new Error('Unknown argument: ' + process.argv[2]);
  console.log('Installed ' + install(process.cwd()));
}
