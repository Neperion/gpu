// Runs test programs built for wasm32-freestanding in Firefox or Safari, as
// chrome.mjs does in Chrome, through the browser's WebDriver: geckodriver
// or safaridriver, on the PATH. A program waits with JSPI (Firefox 153,
// Safari 27).
//
//   node tests/page/browser.mjs firefox|safari NOX.JS PROGRAM.wasm...
//
// Prints each program's output; exits 1 if one didn't end with code 0.
import http from "node:http";
import path from "node:path";
import { spawn } from "node:child_process";
import { setTimeout as sleep } from "node:timers/promises";
import { pageFiles } from "./page.mjs";

const [browser, noxPath, ...programs] = process.argv.slice(2);
const DRIVERS = {
    firefox: {
        command: (port) => ["geckodriver", "--port", String(port)],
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
        command: (port) => ["safaridriver", "-p", String(port)],
        wants: { browserName: "safari" },
    },
};
const driver = DRIVERS[browser];
if (!driver) {
    console.error("usage: node tests/page/browser.mjs firefox|safari NOX.JS PROGRAM.wasm...");
    process.exit(2);
}

const files = pageFiles(noxPath, programs);
const server = http.createServer((request, response) => {
    const file = files.get(new URL(request.url, "http://localhost").pathname);
    response.writeHead(file ? 200 : 404, { "content-type": file ? file[0] : "text/plain" });
    response.end(file ? file[1] : "");
});
await new Promise((ready) => server.listen(0, "localhost", ready));
const page = `http://localhost:${server.address().port}/page.html`;

// A WebDriver command: its result's `value`.
const port = 4444;
async function command(method, where, body) {
    const response = await fetch(`http://localhost:${port}${where}`, {
        method,
        headers: { "content-type": "application/json" },
        body: body === undefined ? undefined : JSON.stringify(body),
    });
    const { value } = await response.json();
    if (!response.ok) throw new Error(`${where}: ${value.error}: ${value.message}`);
    return value;
}

const [program, ...args] = driver.command(port);
const running = spawn(program, args, { stdio: "ignore" });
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
