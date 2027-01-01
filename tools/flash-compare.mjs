// Holds the flash counts taken with reduced flash against the normal ones:
//   node tools/flash-compare.mjs normal.log reduced.log [normal.log reduced.log ...]
// The logs are what the counting tools under godot/tests print. No case may
// count more with reduced flash, nor either side more than its own limit. A case
// looked at and accepted is listed below, by name. A match is read for its worst
// window too: there reduced above normal is a fault only if it is also above
// normal's figure for the whole picture.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const LIMITS = {normal: 3, reduced: 2.5};

// Each holds only for its own scene and player ({normal, reduced, name, who}), up
// to its ceiling, and with no more changes in the whole scene than its changes,
// or than normal where it has none; why says why. Add none without asking.
export const ACCEPTED = [{normal: 'normal', reduced: 'reduced', name: 'ultimate far side',
  who: 'Five Finger Mountain by player 2', ceiling: 1.5, changes: 6,
  why: 'fewer changes in the whole scene than with normal flash, only closer together, and 1.5 is far under the limit'}];

// flash_energy.gd and flash_final.gd, at the smallest area, which is the rule.
const ROW = /^(\w+) \| (.+?) \| over 2\.5%(?: \| as shown)?: (\d+) changes, (\d+\.\d+) flashes\/s/;
// flash_match.gd.
const MATCH = /^over 2\.5% of the picture, (as shown): (\d+) opposing changes, most flashes in a second (\d+\.\d+),/;
const WINDOW = /^inside any one window of .+, as shown: most flashes in a second (\d+\.\d+)$/;
const WHOLE = 'as shown';
const WORST = 'worst window';
// What a line of one of those begins with: one that does not go on as it should
// was cut off.
const BEGUN = /^(\w+ \| .+? \| over 2\.5%( \| as shown)?:|over 2\.5% of the picture, as shown:|inside any one window)/;
// Every field of a line of flash_blows.gd.
const BLOW_FIELDS = 14;
const NUMBER = /^\d+\.\d+$/;

// Each case of one log: its flashes in the busiest second, and, where the tool
// prints them, its number of changes, its mode and who it is: the two fighters, or
// the Ultimate and the player.
export function counts(text) {
  const found = new Map();
  const who = new Map();
  const missed = [];
  const add = (name, value) => {
    // Not a number passes every comparison, so it is never counted.
    if (!Object.values(value).every(one => typeof one === 'string' || Number.isFinite(one) && one >= 0)) {
      missed.push(`${name} has a count that is no number`);
      return;
    }
    if (found.has(name)) missed.push(`${name} is counted twice in one log`);
    found.set(name, value);
  };
  for (const line of text.split(/\r?\n/)) {
    const row = ROW.exec(line);
    const match = MATCH.exec(line);
    const window = WINDOW.exec(line);
    if (row) add(row[2], {mode: row[1], changes: Number(row[3]), rate: Number(row[4])});
    else if (match) add(match[1], {changes: Number(match[2]), rate: Number(match[3]), of: 'match'});
    else if (window) add(WORST, {rate: Number(window[1])});
    else if (line.startsWith('BLOW|')) {
      // flash_blows.gd and flash_echo.gd: move, place, player, distance, count.
      const part = line.split('|');
      if (part.length !== BLOW_FIELDS || !NUMBER.test(part[6])) missed.push(`cut off or malformed: ${line}`);
      else add(part.slice(2, 6).join(' '), {rate: Number(part[6])});
    } else if (line.startsWith('FIGHTERS|')) {
      const [, name, pair] = line.split('|');
      who.set(name, pair);
    } else if (line.startsWith('LANDED ')) {
      const [name, ultimate] = line.slice(7).split(' | ');
      who.set(name, ultimate);
    } else if (/^(MISSED |WRONG\|)/.test(line)) missed.push(line);
    else if (BEGUN.test(line)) missed.push(`cut off or malformed: ${line}`);
  }
  const whole = found.get(WHOLE)?.of === 'match';
  if (whole && !found.has(WORST)) missed.push('a match with no worst window');
  if (!whole && found.has(WORST)) missed.push('a worst window with no whole picture');
  return {found, who, missed};
}

export function compare(normalText, reducedText, exceptions = ACCEPTED) {
  const sides = {normal: counts(normalText), reduced: counts(reducedText)};
  const problems = [];
  const accepted = [];
  for (const [side, {found, missed}] of Object.entries(sides)) {
    problems.push(...missed.map(line => `${side}: ${line}`));
    if (!found.size) problems.push(`${side}: no counts in the log`);
    for (const [name, {rate}] of found) {
      if (rate > LIMITS[side]) problems.push(`${side}: ${name} counts ${rate}, over ${LIMITS[side]}`);
    }
  }
  const {normal, reduced} = sides;
  for (const [name, value] of reduced.found) {
    const plain = normal.found.get(name);
    if (plain === undefined) {
      problems.push(`${name} is counted with reduced flash only`);
      continue;
    }
    const listed = exceptions.find(one => one.name === name && one.normal === plain.mode
      && one.reduced === value.mode && one.who === normal.who.get(name)
      && one.who === reduced.who.get(name));
    const said = `${name} counts ${value.rate} with reduced flash, ${plain.rate} without`;
    if (listed && value.rate <= plain.rate) {
      problems.push(`${said}: its exception is no longer needed, take it out of ACCEPTED`);
    } else if (listed && value.rate <= listed.ceiling && value.changes <= (listed.changes ?? plain.changes)) {
      accepted.push(`${said}: accepted, ${listed.why}`);
    } else if (value.rate > plain.rate && !(name === WORST && value.rate <= normal.found.get(WHOLE)?.rate)) {
      problems.push(listed
        ? `${said}, ${value.changes} changes against ${plain.changes}: beyond its exception`
        : said);
    }
  }
  for (const name of normal.found.keys()) {
    if (!reduced.found.has(name)) problems.push(`${name} is not counted with reduced flash`);
  }
  return {cases: normal.found.size, problems, accepted};
}

function main(paths) {
  if (!paths.length || paths.length % 2) {
    console.error('Usage: node tools/flash-compare.mjs normal.log reduced.log [...]');
    return 2;
  }
  let failures = 0;
  for (let i = 0; i < paths.length; i += 2) {
    const {cases, problems, accepted} = compare(readFileSync(paths[i], 'utf8'), readFileSync(paths[i + 1], 'utf8'));
    console.log(`${paths[i]} against ${paths[i + 1]}: ${cases} cases, ${problems.length} problems`);
    for (const line of accepted) console.log(`  ${line}`);
    for (const problem of problems) console.log(`  ${problem}`);
    failures += problems.length;
  }
  return failures ? 1 : 0;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  process.exitCode = main(process.argv.slice(2));
}
