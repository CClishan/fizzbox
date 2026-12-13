#!/usr/bin/env node

import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, statSync } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const KOROO_ROOT = resolve(process.argv[2] || process.env.KOROO_ROOT || "../koroo-blog");
const PUBLIC = join(KOROO_ROOT, "public");
const FIZZBOX_PUBLIC = join(PUBLIC, "fizzbox");

const files = [
  { from: join(HERE, "landing.html"), to: join(KOROO_ROOT, "app", "fizzbox", "landing.html") },
  { from: join(HERE, "landing.css"), to: join(FIZZBOX_PUBLIC, "landing.css") },
  { from: join(HERE, "landing.js"), to: join(FIZZBOX_PUBLIC, "landing.js") },
  { from: join(HERE, "assets", "favicon.svg"), to: join(FIZZBOX_PUBLIC, "favicon.svg") },
  { from: join(HERE, "assets", "wordmark.svg"), to: join(FIZZBOX_PUBLIC, "wordmark.svg") },
  { from: join(HERE, "assets", "app-icon.webp"), to: join(FIZZBOX_PUBLIC, "app-icon.webp") },
  { from: join(HERE, "assets", "lab-preview.webp"), to: join(PUBLIC, "previews", "lab", "fizzbox.webp") },
];

const screensDir = join(HERE, "assets", "screens");
if (!existsSync(screensDir)) {
  console.error(`Missing screens directory: ${screensDir}`);
  process.exit(1);
}

for (const name of readdirSync(screensDir).sort()) {
  if (!name.endsWith(".webp")) continue;
  files.push({
    from: join(screensDir, name),
    to: join(FIZZBOX_PUBLIC, "screens", basename(name)),
  });
}

const agentsDir = join(HERE, "assets", "agents");
if (!existsSync(agentsDir)) {
  console.error(`Missing agents directory: ${agentsDir}`);
  process.exit(1);
}

for (const name of readdirSync(agentsDir).sort()) {
  if (!name.endsWith(".webp") && name !== "LICENSE-LobeHub.txt") continue;
  files.push({
    from: join(agentsDir, name),
    to: join(FIZZBOX_PUBLIC, "agents", basename(name)),
  });
}

const fontsDir = join(HERE, "assets", "fonts");
if (!existsSync(fontsDir)) {
  console.error(`Missing fonts directory: ${fontsDir}`);
  process.exit(1);
}

for (const name of readdirSync(fontsDir).sort()) {
  if (!name.endsWith(".woff2") && name !== "OFL-Allo.txt") continue;
  files.push({
    from: join(fontsDir, name),
    to: join(FIZZBOX_PUBLIC, "fonts", basename(name)),
  });
}

const missingSources = files.filter((file) => !existsSync(file.from));
if (missingSources.length) {
  console.error("Missing source files:");
  for (const file of missingSources) console.error(`  - ${file.from}`);
  process.exit(1);
}

let bytes = 0;
for (const file of files) {
  mkdirSync(dirname(file.to), { recursive: true });
  copyFileSync(file.from, file.to);
  bytes += statSync(file.to).size;
  console.log(`copied  ${file.to}`);
}

const auditSources = ["landing.html", "landing.css", "landing.js"].map((name) => join(HERE, name));
const referenced = new Map();
const pattern = /(?<![A-Za-z0-9._-])\/fizzbox\/[A-Za-z0-9._/-]+/g;

for (const source of auditSources) {
  const text = readFileSync(source, "utf8");
  for (const match of text.matchAll(pattern)) {
    const url = match[0].replace(/[.,]+$/, "");
    if (!referenced.has(url)) referenced.set(url, new Set());
    referenced.get(url).add(basename(source));
  }
}

const missingAssets = [];
for (const [url, sources] of [...referenced].sort(([a], [b]) => a.localeCompare(b))) {
  const relative = url.replace(/^\/fizzbox\//, "");
  const onDisk = join(FIZZBOX_PUBLIC, relative);
  if (!existsSync(onDisk)) {
    missingAssets.push({ url, sources: [...sources], onDisk });
  }
}

if (missingAssets.length) {
  console.error("\nAsset audit failed. Missing /fizzbox references:");
  for (const item of missingAssets) {
    console.error(`  - ${item.url} (referenced by ${item.sources.join(", ")})`);
    console.error(`    expected at ${item.onDisk}`);
  }
  process.exit(1);
}

console.log("\nAsset audit");
for (const [url] of [...referenced].sort(([a], [b]) => a.localeCompare(b))) {
  console.log(`  ok      ${url}`);
}

console.log(
  `\nExported ${files.length} files (${(bytes / 1024 / 1024).toFixed(2)} MB) to ${KOROO_ROOT}`
);
console.log(`Audited ${referenced.size} unique /fizzbox references across landing.html, landing.css, landing.js.`);
