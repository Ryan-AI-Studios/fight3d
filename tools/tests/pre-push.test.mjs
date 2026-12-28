import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';
import { install } from '../install-hooks.mjs';

test('a push with art in any commit is refused, others go through', () => {
  const folder = mkdtempSync(join(tmpdir(), 'hook-'));
  const work = join(folder, 'work');
  const git = (...args) => execFileSync('git', ['-C', work, '-c', 'user.name=t', '-c', 'user.email=t@t.invalid', ...args],
    {encoding: 'utf8', stdio: 'pipe'});
  const commit = (path, text) => {
    mkdirSync(dirname(join(work, path)), {recursive: true});
    writeFileSync(join(work, path), text);
    git('add', '-f', path);
    git('commit', '-qm', path);
  };
  const push = branch => spawnSync('git', ['-C', work, 'push', '-q', 'origin', branch], {encoding: 'utf8'});
  try {
    execFileSync('git', ['init', '-q', '--bare', join(folder, 'far.git')]);
    execFileSync('git', ['init', '-q', '-b', 'main', work]);
    git('remote', 'add', 'origin', join(folder, 'far.git'));
    install(work);
    commit('a.txt', 'plain');
    assert.equal(push('main').status, 0, 'plain files go through');
    for (const [name, path, text] of [['folder', 'godot/art/x.json', '{}'], ['type', 'view/body.glb', 'x'],
      ['renamed', 'view/body.dat', 'glTF' + 'x'.repeat(2000)],
      ['small', 'view/tiny.dat', 'glTF' + 'x'.repeat(20)],
      // Over the size that is read many to a call.
      ['large', 'view/huge.dat', 'glTF' + 'x'.repeat((1 << 26) + 1)]]) {
      git('switch', '-q', '-c', name, 'main');
      commit(path, text);
      // Removing it again does not take it out of the history.
      git('rm', '-q', path);
      git('commit', '-qm', 'removed');
      const refused = push(name);
      assert.notEqual(refused.status, 0, name);
      assert.match(refused.stderr, /Push refused/, name);
    }

    // A file git cannot read must not hide the others read with it.
    git('switch', '-q', '-c', 'broken', 'main');
    commit('a.dat', randomBytes(4000));
    commit('b.dat', 'glTF' + 'x'.repeat(20));
    const id = git('rev-parse', 'HEAD:a.dat').trim();
    const stored = join(work, '.git', 'objects', id.slice(0, 2), id.slice(2));
    const half = readFileSync(stored).subarray(0, 2000);
    chmodSync(stored, 0o644);
    writeFileSync(stored, half);
    // git would not send a broken file, so the hook is run by itself.
    const hook = (...args) => spawnSync(process.execPath,
      [...args, join(work, '.git', 'hooks', 'pre-push.mjs')], {cwd: work, encoding: 'utf8',
        input: `refs/heads/broken ${git('rev-parse', 'HEAD').trim()} refs/heads/broken ${'0'.repeat(40)}\n`});
    let run = hook();
    assert.match(run.stderr, /Push refused[\s\S]*b\.dat/);
    assert.equal(run.status, 1);

    // One that cannot be read at all refuses too, and is named with the art.
    writeFileSync(stored, 'not an object');
    run = hook();
    assert.match(run.stderr, /private art[\s\S]*b\.dat[\s\S]*could not be checked[\s\S]*a\.dat[\s\S]*--no-verify/);
    assert.equal(run.status, 1);

    // Faults that a repository cannot be made to have: a stand-in git has them.
    git('switch', '-q', '-c', 'faults', 'main');
    commit('plain.dat', 'nothing private');
    const faulty = body => {
      const file = join(folder, 'fault.mjs');
      writeFileSync(file, `import child from 'node:child_process';
        import { syncBuiltinESMExports } from 'node:module';
        const { execFileSync, spawnSync } = child;
        ${body}
        syncBuiltinESMExports();`);
      return hook('--import', pathToFileURL(file).href);
    };
    assert.equal(faulty('').status, 0, 'nothing wrong, nothing refused');
    run = faulty(`child.execFileSync = (cmd, args, options) => {
          if (args.includes('--batch')) throw new Error('fault');
          return execFileSync(cmd, args, options);
        };
        child.spawnSync = (cmd, args, options) => args.includes('blob')
          ? {stdout: Buffer.from('no')} : spawnSync(cmd, args, options);`);
    assert.match(run.stderr, /could not be checked[\s\S]*plain\.dat/, 'cut short');
    assert.equal(run.status, 1, 'cut short');
    run = faulty(`child.execFileSync = (cmd, args, options) => {
          if (args.includes('rev-list')) throw new Error('fault');
          return execFileSync(cmd, args, options);
        };`);
    assert.match(run.stderr, /art check could not run: fault/);
    assert.equal(run.status, 1, 'any fault');
  } finally {
    rmSync(folder, {recursive: true, force: true});
  }
});
