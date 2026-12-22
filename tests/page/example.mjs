// Plays examples/web (examples/window.nox in a page: media's canvas,
// gpu's WebGPU) in headless Chrome for two seconds, then presses
// Escape: the program must have drawn frames without a GPU error.
//
//   node tests/page/example.mjs NOX.JS MEDIA
//
// NOX.JS: the compiler's lib/js/nox.js; MEDIA: the media library's folder.
// examples/web/window.wasm and its glue window.js must be built first
// (examples/web/index.html says how). Needs Playwright
// (PLAYWRIGHT: where its index.mjs is, else the package `playwright`) and
// a Chrome with WebGPU and JSPI (CHROME: its path, else Playwright's own).
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const [noxPath, mediaPath] = process.argv.slice(2);
const { chromium } = await import(process.env.PLAYWRIGHT ?? "playwright");
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), "../..");
const ORIGIN = "http://localhost";
const files = new Map([
    ["/index.html", ["text/html", path.join(root, "examples/web/index.html")]],
    ["/window.wasm", ["application/wasm", path.join(root, "examples/web/window.wasm")]],
    ["/window.js", ["text/javascript", path.join(root, "examples/web/window.js")]],
    ["/gpu.js", ["text/javascript", path.join(root, "js/gpu.js")]],
    ["/nox.js", ["text/javascript", noxPath]],
    ["/media.js", ["text/javascript", path.join(mediaPath, "js/media.js")]],
    ["/media-sound.js", ["text/javascript", path.join(mediaPath, "js/media-sound.js")]],
]);

const browser = await chromium.launch({
    executablePath: process.env.CHROME,
    headless: true,
    args: ["--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--no-sandbox"],
});
const page = await browser.newPage({ viewport: { width: 800, height: 450 } });
const logs = [];
page.on("console", (m) => logs.push(m.text()));
page.on("pageerror", (e) => logs.push(`page error: ${e.message}`));
await page.route(`${ORIGIN}/**`, (route) => {
    const file = files.get(new URL(route.request().url()).pathname);
    if (!file) return route.fulfill({ status: 404, body: "" });
    return route.fulfill({ status: 200, contentType: file[0], body: fs.readFileSync(file[1]) });
});
await page.goto(`${ORIGIN}/index.html`);
await page.waitForTimeout(2000);
const running = await page.evaluate(() => window.noxMedia?.running ?? false);
const canvas = await page.evaluate(() => { const c = document.querySelector("canvas"); return c ? [c.width, c.height] : null; });
await page.keyboard.press("Escape");
await page.waitForTimeout(500);
const stopped = await page.evaluate(() => !window.noxMedia?.running);
await browser.close();

console.log(logs.join("\n"));
const end = logs.map((l) => /^(\d+) frames, GPU errors: (\d+)$/.exec(l)).find((m) => m);
const frames = end ? Number(end[1]) : 0;
console.log(`canvas ${JSON.stringify(canvas)}, running ${running}, stopped by Escape ${stopped}, ${frames} frames`);
const ok = running && stopped && canvas && end && frames >= 10 && end[2] === "0"
    && !logs.some((l) => l.startsWith("page error") || l.startsWith("gpu:"));
process.exit(ok ? 0 : 1);
