// Holds the flash counts taken with reduced flash against the normal ones:
//   node tools/flash-compare.mjs normal.log reduced.log [normal.log reduced.log ...]
// The logs are what the counting tools under godot/tests print. No case may
// count more with reduced flash, nor either side more than its own limit.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const LIMITS = {normal: 3, reduced: 2.5};

// flash_energy.gd and flash_final.gd, at the smallest area, which is the rule.
const ROW = /^\w+ \| (.+?) \| over 2\.5%(?: \| as shown)?: \d+ changes, ([\d.]+) flashes\/s/;
// flash_match.gd.
const MATCH = /^over 2\.5% of the picture, (.+?): \d+ opposing changes, most flashes in a second ([\d.]+)/;

// Each case of one log and its flashes in the busiest second.
export function counts(text) {
  const found = new Map();
  const missed = [];
  const add = (name, value) => {
    if (found.has(name)) missed.push(`${name} is counted twice in one log`);
    found.set(name, Number(value));
  };
  for (const line of text.split(/\r?\n/)) {
    const row = ROW.exec(line) ?? MATCH.exec(line);
    if (row) add(row[1], row[2]);
    else if (line.startsWith('BLOW|')) {
      // flash_blows.gd and flash_echo.gd: move, place, player, distance, count.
      const part = line.split('|');
      add(part.slice(2, 6).join(' '), part[6]);
    } else if (/^(MISSED |WRONG\|)/.test(line)) missed.push(line);
  }
  return {found, missed};
}

export function compare(normalText, reducedText) {
  const sides = {normal: counts(normalText), reduced: counts(reducedText)};
  const problems = [];
  for (const [side, {found, missed}] of Object.entries(sides)) {
    problems.push(...missed.map(line => `${side}: ${line}`));
    if (!found.size) problems.push(`${side}: no counts in the log`);
    for (const [name, value] of found) {
      if (value > LIMITS[side]) problems.push(`${side}: ${name} counts ${value}, over ${LIMITS[side]}`);
    }
  }
  const {normal, reduced} = sides;
  for (const [name, value] of reduced.found) {
    const plain = normal.found.get(name);
    if (plain === undefined) problems.push(`${name} is counted with reduced flash only`);
    else if (value > plain) problems.push(`${name} counts ${value} with reduced flash, ${plain} without`);
  }
  for (const name of normal.found.keys()) {
    if (!reduced.found.has(name)) problems.push(`${name} is not counted with reduced flash`);
  }
  return {cases: normal.found.size, problems};
}

function main(paths) {
  if (!paths.length || paths.length % 2) {
    console.error('Usage: node tools/flash-compare.mjs normal.log reduced.log [...]');
    return 2;
  }
  let failures = 0;
  for (let i = 0; i < paths.length; i += 2) {
    const {cases, problems} = compare(readFileSync(paths[i], 'utf8'), readFileSync(paths[i + 1], 'utf8'));
    console.log(`${paths[i]} against ${paths[i + 1]}: ${cases} cases, ${problems.length} problems`);
    for (const problem of problems) console.log(`  ${problem}`);
    failures += problems.length;
  }
  return failures ? 1 : 0;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  process.exitCode = main(process.argv.slice(2));
}
