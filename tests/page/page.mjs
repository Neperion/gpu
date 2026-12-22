// The page that tests/page/chrome.mjs and browser.mjs run test programs in:
// each program built for wasm32-freestanding through its glue, with
// js/gpu.js, `main` through `suspending`, and a 64x48 canvas in the page.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));

const PAGE = `<!doctype html>
<canvas width="64" height="48"></canvas>
<script type="module">
import { Gpu } from "./gpu.js";
// tests/external.nox's pictures: a 4x4 canvas, texel (x, y) = (60x, 60y, 200, 255)
const picture = document.createElement("canvas");
picture.width = picture.height = 4;
{
    const c = picture.getContext("2d");
    for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
        c.fillStyle = "rgb(" + 60 * x + ", " + 60 * y + ", 200)";
        c.fillRect(x, y, 1, 1);
    }
}
const tests = {
    picture: () => picture,
    video_frame: () => new VideoFrame(picture, { timestamp: 0 }),
    close_frame: (frame) => frame.close(),
};
window.run = async (name) => {
    const out = [];
    const decoder = new TextDecoder();
    const { load } = await import("./" + name.replace(/\\.wasm$/, ".js"));
    const gpu = new Gpu({ log: (text) => out.push(text + "\\n") });
    const program = await load(fetch(name), { ...gpu.imports(), test: tests }, { write: (bytes) => out.push(decoder.decode(bytes)) });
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

// What the page's server has, by path: its type and its bytes. `noxPath`:
// the compiler's lib/js/nox.js; each PROGRAM.js (its glue, from `--js`)
// beside its PROGRAM.wasm.
export function pageFiles(noxPath, programs) {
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
    return files;
}
