// Runs long jobs, such as the flash counts, in batches that can be taken up again:
//   node tools/batches.mjs jobs.json out-folder [--free=5120]
// jobs.json: {"command": [program and what every batch shares], "timeout": seconds,
// "batches": {"name": [its own arguments], or
// {"args": [...], "env": {variables for this batch alone}}}}. "{godot}" as the program is the
// project's own Godot. Each batch writes out-folder/name.log, and name.done once it
// ends with exit 0 and no script or shader error. The .done says what was run: the
// program, the arguments, the batch's own variables, the game's commit and whether
// the tree had changes. A batch is not run again only where all of that is the same,
// with no changes in the tree, and its log is there. One run at a time works in a
// folder, and a batch starts only with that many MB of memory free.
import { execFileSync, spawn } from 'node:child_process';
import { closeSync, existsSync, mkdirSync, openSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { freemem } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { findGodot } from './godot.mjs';
import { stop } from './process.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const ERRORS = /SCRIPT ERROR|SHADER ERROR/g;
const NAME = /^[\w][\w.,-]*$/;

const alive = pid => {
  try { process.kill(pid, 0); return true; }
  catch (error) { return error.code === 'EPERM'; }
};

// The commit of the game a batch runs, and whether the tree differs from it. A
// tree that cannot be asked counts as changed.
function gameState() {
  const git = (...args) => execFileSync('git', args, {cwd: root, encoding: 'utf8', windowsHide: true}).trim();
  try { return {commit: git('rev-parse', 'HEAD'), changed: git('status', '--porcelain') !== ''}; }
  catch { return {commit: 'unknown', changed: true}; }
}

// Takes the folder for this run, also from one that ended without letting go. The
// lock also names the batch in hand: a program that outlived its run holds it.
// Not guarded: two runs taking over the same dead lock in the same instant.
export function lock(folder) {
  const path = join(folder, 'lock');
  for (let again = false; ; again = true) {
    try {
      writeFileSync(path, String(process.pid), {flag: 'wx'});
      const release = () => rmSync(path, {force: true});
      release.batch = pid => writeFileSync(path, `${process.pid} ${pid}`);
      return release;
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
      const holders = readFileSync(path, 'utf8').split(' ').map(Number);
      const holder = holders.find(pid => pid && alive(pid));
      if (again || !holders[0] || holder) throw Error(`${path} is held by process ${holder ?? 'unknown'}`);
      rmSync(path, {force: true});
    }
  }
}

// Godot gets private folders, so a run never touches real saves or editor settings.
function privateFolders() {
  const env = {...process.env};
  for (const name of ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME']) {
    env[name] = join(root, '.local', 'user', name.toLowerCase());
    mkdirSync(env[name], {recursive: true});
  }
  return env;
}

// One batch, its output straight into the log. The exit code, or why there is none.
function start([program, ...args], log, env, timeout, started) {
  return new Promise(done => {
    const file = openSync(log, 'w');
    const child = spawn(program, args, {cwd: root, env, windowsHide: true, stdio: ['ignore', file, file]});
    if (child.pid) started(child.pid);
    let late = false;
    const timer = setTimeout(() => { late = true; stop(child); }, timeout);
    const drop = () => stop(child);
    process.once('exit', drop);
    const end = code => {
      clearTimeout(timer);
      process.removeListener('exit', drop);
      closeSync(file);
      done(late ? 'timed out' : code);
    };
    child.once('error', error => end(error.message));
    child.once('exit', end);
  });
}

export async function runBatches(jobs, folder, {free = 5120, available = () => freemem() / 2 ** 20,
  wait = 60000, say = console.log, game = gameState} = {}) {
  const names = Object.keys(jobs.batches ?? {});
  if (!names.length || names.some(name => !NAME.test(name)) || !jobs.command?.length) {
    throw Error('The jobs need a command and batches, each named as a file can be');
  }
  if (new Set(names.map(name => name.toLowerCase())).size !== names.length) {
    throw Error('Two batches differ only in case, and would write the same files');
  }
  mkdirSync(folder, {recursive: true});
  const release = lock(folder);
  try {
    const command = [...jobs.command];
    if (command[0] === '{godot}') command[0] = await findGodot(root);
    const env = privateFolders();
    const left = [];
    for (const name of names) {
      const done = join(folder, name + '.done');
      const log = join(folder, name + '.log');
      const one = jobs.batches[name];
      const {args, env: own} = Array.isArray(one) ? {args: one} : one;
      const state = game();
      const what = JSON.stringify({program: command, args, env: own ?? {}, ...state});
      if (existsSync(done)) {
        const other = readFileSync(done, 'utf8') !== what ? 'what is run differs from what was done'
          : state.changed ? 'the tree has changes' : existsSync(log) ? '' : 'its log is gone';
        if (!other) continue;
        say(`${name}: ${other}, running again`);
        rmSync(done);
      }
      if (available() < free) {
        say(`${name}: waiting for ${free} MB free`);
        while (available() < free) await new Promise(next => setTimeout(next, wait));
      }
      const code = await start([...command, ...args], log, {...env, ...own}, (jobs.timeout ?? 5400) * 1000,
        release.batch);
      const errors = (readFileSync(log, 'utf8').match(ERRORS) ?? []).length;
      if (code === 0 && !errors) writeFileSync(done, what);
      else left.push(name);
      say(`${name}: exit ${code}, ${errors} errors, ${new Date().toLocaleTimeString()}`);
    }
    say(`${names.length - left.length} of ${names.length} done${left.length ? `, not: ${left.join(' ')}` : ''}`);
    return left;
  } finally {
    release();
  }
}

async function main([file, folder, ...options]) {
  const free = options.length ? /^--free=(\d+)$/.exec(options[0]) : null;
  if (!folder || options.length > 1 || (options.length && !free)) {
    console.error('Usage: node tools/batches.mjs jobs.json out-folder [--free=MB]');
    return 2;
  }
  // So that a stopped run lets go of the folder and stops its batch.
  for (const signal of ['SIGINT', 'SIGTERM']) process.once(signal, () => process.exit(130));
  const left = await runBatches(JSON.parse(readFileSync(file, 'utf8')), folder,
    free ? {free: Number(free[1])} : {});
  return left.length ? 1 : 0;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  process.exitCode = await main(process.argv.slice(2)).catch(error => { console.error(error.message); return 2; });
}
