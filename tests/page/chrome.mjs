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
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const [noxPath, ...programs] = process.argv.slice(2);
const { chromium } = await import(process.env.PLAYWRIGHT ?? "playwright");
const here = path.dirname(fileURLToPath(import.meta.url));
const ORIGIN = "http://localhost";

const PAGE = `<!doctype html>
<canvas width="64" height="48"></canvas>
<script type="module">
import { Gpu } from "./gpu.js";
window.run = async (name) => {
    const out = [];
    const decoder = new TextDecoder();
    const { load } = await import("./" + name.replace(/\\.wasm$/, ".js"));
    const gpu = new Gpu({ log: (text) => out.push(text + "\\n") });
    const program = await load(fetch(name), gpu.imports(), { write: (bytes) => out.push(decoder.decode(bytes)) });
    gpu.attach(program);
    let code;
    try {
        code = await program.runMain();
    } catch (e) {
        out.push("error: the program stopped: " + e.message + "\\n");
        code = 134;
    }
    return { code, output: out.join("") };
};
window.ready = true;
</script>`;

const files = new Map([
    ["/page.html", ["text/html", Buffer.from(PAGE)]],
    ["/nox.js", ["text/javascript", fs.readFileSync(noxPath)]],
    ["/gpu.js", ["text/javascript", fs.readFileSync(path.join(here, "../../js/gpu.js"))]],
]);
for (const p of programs) {
    files.set("/" + path.basename(p), ["application/wasm", fs.readFileSync(p)]);
    const glue = p.replace(/\.wasm$/, ".js");
    files.set("/" + path.basename(glue), ["text/javascript", fs.readFileSync(glue)]);
}

const browser = await chromium.launch({
    executablePath: process.env.CHROME,
    headless: true,
    args: ["--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--no-sandbox"],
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
