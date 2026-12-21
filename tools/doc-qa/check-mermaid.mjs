// Usage: node check-mermaid.mjs <docsDir>
// Parses every ```mermaid block with mermaid.parse() under jsdom; reports failures.
import { JSDOM } from "jsdom";
import fs from "node:fs";
import path from "node:path";

const dom = new JSDOM("<!DOCTYPE html><html><body></body></html>", { pretendToBeVisual: true });
globalThis.window = dom.window;
globalThis.document = dom.window.document;
try { globalThis.navigator = dom.window.navigator; } catch {}
globalThis.DOMParser = dom.window.DOMParser;
globalThis.Element = dom.window.Element;
globalThis.HTMLElement = dom.window.HTMLElement;

const { default: mermaid } = await import("mermaid");
mermaid.initialize({ startOnLoad: false });

const root = process.argv[2];
const files = [];
(function walk(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) walk(p); else if (p.endsWith(".md")) files.push(p);
  }
})(root);

let total = 0, failed = 0;
for (const f of files) {
  const text = fs.readFileSync(f, "utf8");
  const re = /```mermaid\r?\n([\s\S]*?)```/g;
  let m, i = 0;
  while ((m = re.exec(text))) {
    i++; total++;
    const line = text.slice(0, m.index).split("\n").length;
    try { await mermaid.parse(m[1]); }
    catch (err) {
      failed++;
      console.log(`FAIL ${path.relative(root, f)} block#${i} (line ${line}): ${String(err.message || err).split("\n").slice(0, 3).join(" | ")}`);
    }
  }
}
console.log(`mermaid blocks: ${total}, failed: ${failed}`);
