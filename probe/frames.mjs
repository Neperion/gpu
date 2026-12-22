// Throwaway: which video frames Safari makes, imports and copies.
import { spawn } from "node:child_process";
import http from "node:http";
import { setTimeout as sleep } from "node:timers/promises";
const [browser] = process.argv.slice(2);
const wants = browser === "safari" ? { browserName: "safari" } : { browserName: "chrome", "goog:chromeOptions": { binary: process.env.CHROME, args: ["--headless=new", "--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--no-sandbox", "--use-angle=vulkan", "--enable-features=Vulkan", "--use-vulkan=swiftshader"] } };
const server = http.createServer((q, r) => { r.writeHead(200, { "content-type": "text/html" }); r.end("<!doctype html><p>frames</p>"); });
await new Promise((ok) => server.listen(0, "localhost", ok));
const p = browser === "safari" ? spawn("safaridriver", ["-p", "4445"]) : spawn("chromedriver", ["--port=4445"]);
await sleep(2000);
const cmd = async (m, w, b) => { const r = await fetch("http://localhost:4445" + w, { method: m, headers: { "content-type": "application/json" }, body: b && JSON.stringify(b) }); const j = await r.json(); if (!r.ok) throw new Error(JSON.stringify(j.value).slice(0, 400)); return j.value; };
const s = await cmd("POST", "/session", { capabilities: { alwaysMatch: wants } });
const at = "/session/" + s.sessionId;
await cmd("POST", at + "/timeouts", { script: 60000 });
await cmd("POST", at + "/url", { url: `http://localhost:${server.address().port}/` });
const script = `const done = arguments[0]; (async () => {
  const out = [];
  const a = await navigator.gpu.requestAdapter(); const d = await a.requestDevice();
  const canvas = (n, attach, off, soft) => { const c = off ? new OffscreenCanvas(n, n) : document.createElement("canvas"); c.width = c.height = n; if (attach) document.body.append(c); const x = c.getContext("2d", soft ? { willReadFrequently: true } : undefined); for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { x.fillStyle = "rgb(" + 60 * (i & 3) + "," + 60 * (j & 3) + ",200)"; x.fillRect(i, j, 1, 1); } return c; };
  const bytes = (n, order) => { const b = new Uint8Array(n * n * 4); for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const t = [60 * (i & 3), 60 * (j & 3), 200, 255]; for (let k = 0; k < 4; k++) b[(j * n + i) * 4 + k] = t[order[k]]; } return b; };
  const raw = (n, format) => new VideoFrame(bytes(n, format[0] === "R" ? [0, 1, 2, 3] : [2, 1, 0, 3]), { format, codedWidth: n, codedHeight: n, timestamp: 0 });
  const i420 = (n) => { const b = new Uint8Array(n * n * 3 / 2).fill(128); for (let i = 0; i < n * n; i++) b[i] = 60 + 10 * (i & 3); return new VideoFrame(b, { format: "I420", codedWidth: n, codedHeight: n, timestamp: 0 }); };
  const kinds = { "soft canvas 4": () => new VideoFrame(canvas(4, false, false, true), { timestamp: 0 }), "canvas 4": () => new VideoFrame(canvas(4), { timestamp: 0 }), "canvas 64": () => new VideoFrame(canvas(64), { timestamp: 0 }), "canvas 64 in the page": () => new VideoFrame(canvas(64, true), { timestamp: 0 }), "offscreen 64": () => new VideoFrame(canvas(64, false, true), { timestamp: 0 }), "bitmap 4": async () => new VideoFrame(await createImageBitmap(canvas(4)), { timestamp: 0 }), "RGBA 4": () => raw(4, "RGBA"), "RGBX 4": () => raw(4, "RGBX"), "BGRA 4": () => raw(4, "BGRA"), "BGRX 4": () => raw(4, "BGRX"), "RGBA 64": () => raw(64, "RGBA"), "BGRA 64": () => raw(64, "BGRA"), "I420 16": () => i420(16) };
  const m = d.createShaderModule({ code: "@group(0) @binding(0) var p: texture_external; @group(0) @binding(1) var<storage, read_write> o: array<u32>; @compute @workgroup_size(4, 4) fn main(@builtin(global_invocation_id) i: vec3u) { o[i.y * 4u + i.x] = pack4x8unorm(textureLoad(p, i.xy)); }" });
  const pipe = d.createComputePipeline({ layout: "auto", compute: { module: m } });
  const read = async (fill, size) => { const b = d.createBuffer({ size, usage: 9 }); const e = d.createCommandEncoder(); fill(e, b); d.queue.submit([e.finish()]); await b.mapAsync(1); return [...new Uint32Array(b.getMappedRange())]; };
  const hex = (l) => l.map((v) => v.toString(16)).join(" ");
  const pixels = (n) => new ImageData(new Uint8ClampedArray(bytes(n, [0, 1, 2, 3])), n, n);
  const sources = { "canvas": () => canvas(4), "soft canvas": () => canvas(4, false, false, true), "canvas in the page": () => canvas(4, true), "ImageData": () => pixels(4), "ImageBitmap of ImageData": () => createImageBitmap(pixels(4)) };
  for (const [name, make] of Object.entries(sources)) {
    d.pushErrorScope("validation");
    let said; try { const c = await make(); const t = d.createTexture({ size: [4, 4], format: "rgba8unorm", usage: 0x13 }); d.queue.copyExternalImageToTexture({ source: c }, { texture: t }, [4, 4]); const l = await read((e, b) => e.copyTextureToBuffer({ texture: t }, { buffer: b, bytesPerRow: 256 }, [4, 4]), 1024); said = hex([0, 1, 2, 3].flatMap((y) => l.slice(y * 64, y * 64 + 4))); } catch (e) { said = "THREW " + e.name + ": " + e.message; }
    const err = await d.popErrorScope();
    out.push("from " + name + ": " + said + (err ? " ERROR " + err.message : ""));
  }
  for (const [name, make] of Object.entries(kinds)) {
    let f; try { f = await make(); } catch (e) { out.push(name + ": NOT MADE: " + e.name + ": " + e.message); continue; }
    out.push(name + ": made, format " + f.format + " " + f.codedWidth + "x" + f.codedHeight + " " + JSON.stringify(f.colorSpace?.toJSON?.() ?? null));
    for (const [what, go] of Object.entries({
      imported: async () => { const o = d.createBuffer({ size: 64, usage: 0x84 }); const x = d.importExternalTexture({ source: f }); const g = d.createBindGroup({ layout: pipe.getBindGroupLayout(0), entries: [{ binding: 0, resource: x }, { binding: 1, resource: { buffer: o } }] }); return read((e, b) => { const c = e.beginComputePass(); c.setPipeline(pipe); c.setBindGroup(0, g); c.dispatchWorkgroups(1); c.end(); e.copyBufferToBuffer(o, 0, b, 0, 64); }, 64); },
      copied: async () => { const t = d.createTexture({ size: [4, 4], format: "rgba8unorm", usage: 0x13 }); d.queue.copyExternalImageToTexture({ source: f }, { texture: t }, [4, 4]); const l = await read((e, b) => e.copyTextureToBuffer({ texture: t }, { buffer: b, bytesPerRow: 256 }, [4, 4]), 1024); return [0, 1, 2, 3].flatMap((y) => l.slice(y * 64, y * 64 + 4)); } })) {
      d.pushErrorScope("validation");
      let said; try { said = hex(await go()); } catch (e) { said = "THREW " + e.name + ": " + e.message; }
      const err = await d.popErrorScope();
      out.push("    " + what + ": " + said + (err ? " ERROR " + err.message : ""));
    }
    f.close();
  }
  return out.join("\\n");
})().then(done, (e) => done("stopped: " + e.name + ": " + e.message + " " + e.stack));`;
try { console.log(await cmd("POST", at + "/execute/async", { script, args: [] })); } catch (e) { console.log("driver: " + e.message); }
await cmd("DELETE", at).catch(() => {});
p.kill(); server.close(); process.exit(0);
