// Changes single values in JSON text and leaves every other character as it was.

// Where each value starts and ends, by its path: "moves/3/damage". The text is
// parsed by JSON.parse first, so only valid JSON gets here.
export function locate(text) {
  let at = 0;
  const found = new Map();
  const skip = () => { while (/\s/.test(text[at])) at++; };
  const string = () => {
    const from = at;
    for (at++; text[at] !== '"'; at++) if (text[at] === '\\') at++;
    at++;
    return JSON.parse(text.slice(from, at));
  };
  const value = path => {
    skip();
    const from = at, open = text[at];
    if (open === '{' || open === '[') {
      const close = open === '{' ? '}' : ']';
      at++;
      for (let i = 0, skipped = skip(); text[at] !== close; i++, skip()) {
        let key = i;
        if (open === '{') { key = string(); skip(); at++; }
        value([...path, key]);
        skip();
        if (text[at] === ',') at++;
      }
      at++;
    } else if (open === '"') string();
    else while (at < text.length && !/[\s,\]}]/.test(text[at])) at++;
    found.set(path.join('/'), [from, at]);
  };
  value([]);
  return found;
}

// changes: [[path, value]].
export function patch(text, changes) {
  const found = locate(text);
  const spans = changes.map(([path, value]) => {
    const span = found.get(path);
    if (!span) throw Error('No value at ' + path);
    return [...span, JSON.stringify(value)];
  });
  for (const [from, to, written] of spans.sort((a, b) => b[0] - a[0])) {
    text = text.slice(0, from) + written + text.slice(to);
  }
  return text;
}
