// Runs a test program built for wasm32-freestanding the way a page would:
// its glue (`--js`) loads it with js/gpu.js's functions and runs `main`
// through `suspending` (JSPI), over the engine's WebGPU. Under Deno:
//
//   nox build --target wasm32-freestanding tests/compute.nox -o tests/compute.wasm --js tests/compute.js
//   deno run --unstable-webgpu -A tests/page/run.mjs NOX.JS tests/compute.wasm
//
// NOX.JS: the compiler's lib/js/nox.js, which the glue (PROGRAM.js, beside
// PROGRAM.wasm) imports. Exits with main's code (134: it stopped on a
// panic or a trap).
const [noxPath, wasmPath] = Deno.args;
// (the glue imports "./nox.js": both go in a folder of their own)
const dir = await Deno.makeTempDir();
await Deno.copyFile(noxPath, `${dir}/nox.js`);
await Deno.copyFile(wasmPath.replace(/\.wasm$/, ".js"), `${dir}/program.js`);
const { load } = await import(`file://${dir}/program.js`);
const { Gpu } = await import(new URL("../../js/gpu.js", import.meta.url).href);

const gpu = new Gpu();
const program = await load(await Deno.readFile(wasmPath), gpu.imports());
gpu.attach(program);
let code = 0;
try {
    code = await program.runMain();
} catch (e) {
    console.error(`error: the program stopped: ${e.message}`);
    code = 134;
}
await Deno.remove(dir, { recursive: true });
Deno.exit(code);
