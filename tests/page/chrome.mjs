// Runs test programs built for wasm32-freestanding in headless Chrome, as
// a page would (each through its glue, with js/gpu.js; `main` through
// `suspending`), with a 64x48 canvas in the page. Needs Playwright
// (PLAYWRIGHT: where its index.mjs is, else the package `playwright`) and
// a Chrome with WebGPU and JSPI (CHROME: its path, else Playwright's own).
//
//   node tests/page/chrome.mjs NOX.JS PROGRAM.wasm...
//
// NOX.JS: the compiler's lib/js/nox.js; each PROGRAM.js (its glue, from
// `--js`) beside its PROGRAM.wasm. Prints each program's output; exits 1
// if one didn't end with code 0.
import path from "node:path";
import { pageFiles } from "./page.mjs";

const [noxPath, ...programs] = process.argv.slice(2);
const { chromium } = await import(process.env.PLAYWRIGHT ?? "playwright");
const ORIGIN = "http://localhost";
const files = pageFiles(noxPath, programs);

const browser = await chromium.launch({
    executablePath: process.env.CHROME,
    headless: true,
    // (ANGLE on Vulkan: with GL, SwiftShader imports no external textures)
    args: ["--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--no-sandbox", "--use-angle=vulkan", "--enable-features=Vulkan", "--use-vulkan=swiftshader"],
});
const page = await browser.newPage();
page.on("pageerror", (e) => console.log(`[page error] ${e.message}`));
await page.route(`${ORIGIN}/**`, (route) => {
    const file = files.get(new URL(route.request().url()).pathname);
    if (!file) return route.fulfill({ status: 404, body: "" });
    return route.fulfill({ status: 200, contentType: file[0], body: file[1] });
});
await page.goto(`${ORIGIN}/page.html`);
await page.waitForFunction(() => window.ready === true);
let failed = 0;
for (const p of programs) {
    const name = path.basename(p);
    const { code, output } = await page.evaluate((n) => window.run(n), name);
    process.stdout.write(`== ${name}\n${output}`);
    if (code !== 0) {
        console.log(`exit code ${code}`);
        failed++;
    }
}
await browser.close();
process.exit(failed > 0 ? 1 : 0);
