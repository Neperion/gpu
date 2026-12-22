// Runs test programs built for wasm32-freestanding in a browser, as a page
// would: each through its glue, with js/gpu.js, `main` through
// `suspending` (JSPI: Chrome 137, Firefox 153, Safari 27), and a 64x48
// canvas in the page. The browser is driven through its WebDriver, which
// must be on the PATH: chromedriver, geckodriver or safaridriver (once
// allowed with `sudo safaridriver --enable`; in a virtual machine Safari
// has WebGPU after `defaults write -g WebKitAllowWebGPUOnVMs -bool true`).
//
//   node tests/page/browser.mjs chrome|firefox|safari NOX.JS PROGRAM.wasm...
//
// NOX.JS: the compiler's lib/js/nox.js; each PROGRAM.js (its glue, from
// `--js`) beside its PROGRAM.wasm. CHROME: Chrome's path, if chromedriver
// doesn't find it. Prints each program's output; exits 1 if one didn't end
// with code 0.
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { spawn } from "node:child_process";
import { setTimeout as sleep } from "node:timers/promises";
import { fileURLToPath } from "node:url";

const [browser, noxPath, ...programs] = process.argv.slice(2);
const here = path.dirname(fileURLToPath(import.meta.url));

const PORT = 4444;
const DRIVERS = {
    chrome: {
        command: ["chromedriver", `--port=${PORT}`],
        wants: {
            browserName: "chrome",
            "goog:chromeOptions": {
                binary: process.env.CHROME,
                // (ANGLE on Vulkan: with GL, SwiftShader imports no external textures)
                args: ["--headless=new", "--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--no-sandbox", "--use-angle=vulkan", "--enable-features=Vulkan", "--use-vulkan=swiftshader"],
            },
        },
    },
    firefox: {
        command: ["geckodriver", "--port", `${PORT}`],
        wants: {
            browserName: "firefox",
            "moz:firefoxOptions": {
                args: ["-headless"],
                // (on Linux it has WebGPU only when asked, and a driver on
                // the processor, such as lavapipe, is on its blocklist)
                prefs: { "dom.webgpu.enabled": true, "gfx.webgpu.ignore-blocklist": true },
            },
        },
    },
    safari: {
        command: ["safaridriver", "-p", `${PORT}`],
        wants: { browserName: "safari" },
    },
};
const driver = DRIVERS[browser];
if (!driver || !noxPath) {
    console.error("usage: node tests/page/browser.mjs chrome|firefox|safari NOX.JS PROGRAM.wasm...");
    process.exit(2);
}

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
    video_frame: () => {
        try {
            return new VideoFrame(picture, { timestamp: 0 });
        } catch {                            // (Safari 27: "Canvas has no frame")
            const { data } = picture.getContext("2d").getImageData(0, 0, 4, 4);
            return new VideoFrame(data, { format: "RGBA", codedWidth: 4, codedHeight: 4, timestamp: 0 });
        }
    },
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

// What the page's server has, by path: its type and its bytes.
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
const server = http.createServer((request, response) => {
    const file = files.get(new URL(request.url, "http://localhost").pathname);
    response.writeHead(file ? 200 : 404, { "content-type": file ? file[0] : "text/plain" });
    response.end(file ? file[1] : "");
});
await new Promise((ready) => server.listen(0, "localhost", ready));
const page = `http://localhost:${server.address().port}/page.html`;

// A WebDriver command: its result's `value`.
async function command(method, where, body) {
    const response = await fetch(`http://localhost:${PORT}${where}`, {
        method,
        headers: { "content-type": "application/json" },
        body: body === undefined ? undefined : JSON.stringify(body),
    });
    const { value } = await response.json();
    if (!response.ok) throw new Error(`${where}: ${value.error}: ${value.message}`);
    return value;
}

const [program, ...args] = driver.command;
const running = spawn(program, args, { stdio: "ignore" });
running.on("error", (e) => {
    console.error(`${program}: ${e.message}`);
    process.exit(2);
});
let failed = 0;
let session;
try {
    for (let tries = 0; ; tries++) {         // (the driver takes a moment to listen)
        try {
            await command("GET", "/status");
            break;
        } catch (e) {
            if (tries === 50) throw e;
            await sleep(200);
        }
    }
    const made = await command("POST", "/session", { capabilities: { alwaysMatch: driver.wants } });
    session = `/session/${made.sessionId}`;
    await command("POST", `${session}/timeouts`, { script: 120_000 });
    await command("POST", `${session}/url`, { url: page });
    const adapter = await command("POST", `${session}/execute/async`, {
        script: `const done = arguments[0];
            if (!navigator.gpu) return done("no WebGPU");
            navigator.gpu.requestAdapter().then((a) => done(a
                ? [a.info?.vendor, a.info?.architecture, a.info?.device, a.info?.description].filter((s) => s).join(", ") || "an adapter without a name"
                : "no adapter"), (e) => done("no adapter: " + e.message));`,
        args: [],
    });
    console.log(`${made.capabilities.browserName} ${made.capabilities.browserVersion}: ${adapter}`);
    for (const p of programs) {
        const name = path.basename(p);
        const { code, output } = await command("POST", `${session}/execute/async`, {
            script: `const [name, done] = arguments;
                const fail = (e) => done({ code: 1, output: "error: " + e.message + "\\n" });
                const go = () => window.ready ? window.run(name).then(done, fail) : setTimeout(go, 50);
                go();`,
            args: [name],
        }).catch((e) => ({ code: 1, output: `${e.message}\n` }));
        process.stdout.write(`== ${name}\n${output}`);
        if (code !== 0) {
            console.log(`exit code ${code}`);
            failed++;
        }
    }
} finally {
    if (session) await command("DELETE", session).catch(() => {});
    running.kill();
    server.close();
}
process.exit(failed > 0 ? 1 : 0);
