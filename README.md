# gpu

The GPU for Nox programs, shaped like [WebGPU](https://www.w3.org/TR/webgpu/):
one API on the desktop and in a page, with timers for passes. Shaders are
WGSL.

| Where | Through | State |
|---|---|---|
| Linux | [wgpu-native](https://github.com/gfx-rs/wgpu-native) v29 (Vulkan) | works (tested on Mesa's lavapipe) |
| Windows | wgpu-native (Direct3D 12 or Vulkan) | works (cross-built with MinGW, run on an NVIDIA GPU) |
| macOS | wgpu-native (Metal) | written, not yet run there |
| Page (`--target wasm32-freestanding`) | the browser's WebGPU (`js/gpu.js`) | works (Chrome, Deno) |

## Getting started

You need [Nox](https://github.com/Neperion/nox) (its README says how to
install it or build it from source with a C compiler) and a C compiler.
The libraries import each other by path, so clone them side by side in
one folder:

```sh
git clone https://github.com/Neperion/nox      # or install a release
git clone https://github.com/Neperion/gpu
git clone https://github.com/Neperion/media      # only for examples/window.nox
```

gpu downloads [wgpu-native](https://github.com/gfx-rs/wgpu-native) by
itself on the first desktop build (see Building). The windowed example
opens its window with [media](https://github.com/Neperion/media).

## Use

gpu is a package (the compiler's tooling.md, "Packages"): the
program's `build.nox` names it, and `import("gpu")` loads it.

```nox
// build.nox, beside the program (or in a folder above it)
deps := .{
    .gpu = .{ .path = "../gpu" },
};
```

```nox
gpu := import("gpu");
```

Its own `build.nox` names wgpu-native for the desktop, so a build
fetches it once and links it, with no flags (see Building).

A compute shader doubling numbers (all of it: `tests/compute.nox`):

```nox
s := std.Stream.blocking();
instance := gpu.Instance.new();
defer instance.drop();
adapter := try instance.adapter(s, .{ });
defer adapter.drop();
device := try adapter.device(s, .{ });
defer device.drop();

data := device.buffer(.{ .size = 4000, .usage = .{ .storage = true, .copy_src = true, .copy_dst = true } });
device.queue.write(data, 0, values[..]&);
module := device.shader("double"&, SHADER&);
pipeline := device.compute_pipeline(.{ .module = module });
group := device.bind_group(""&, pipeline.bind_group_layout(0), [gpu.BindGroupEntry.buffer(0, data)]&);

encoder := device.encoder();
pass := encoder.compute_pass();
pass.set_pipeline(pipeline);
pass.set_bind_group(0, group);
pass.dispatch(16);
pass.end();
device.queue.submit([encoder.finish()]&);
```

- Names are WebGPU's, written the Nox way: `createBuffer` is
  `device.buffer`, `beginRenderPass` is `encoder.render_pass`,
  `"rgba8unorm-srgb"` is `.rgba8unorm_srgb`, `"2d"` is `.d2`. Usage flags
  are structs of bools: `.{ .storage = true, .copy_dst = true }`.
- Descriptors are structs with WebGPU's defaults, so only what differs is
  written: `device.texture(.{ .size = .{ .width = 64, .height = 64 }, .format = .rgba8unorm, .usage = .{ .render_attachment = true } })`.
- Objects are handles: copying one copies the handle. `drop()` lets go of
  one; `destroy()` frees a buffer's, texture's or query set's memory at once.
- `device.errors()` counts the GPU's validation errors so far (each is
  printed as it comes).

### Waiting for the GPU

What the GPU answers later takes a `std.Stream`: `instance.adapter`,
`adapter.device`, `buffer.map`, `queue.done`, `timer.flush`. On the
desktop any Stream waits (a thread blocks, a fiber of `Evented` parks). In a
page the program suspends while the page goes on (JSPI: Chrome 137,
Firefox 153, Safari 27), so the page calls it through its glue's
`suspending`: `await program.runMain()`, `await program.suspending.frame()`.
A frame that only records and submits commands waits for nothing and can be
called plainly.

A frame that must not wait starts the answer and checks on it later:
`buffer.map_start(.read)` and `queue.done_start()` give a `gpu.Pending`;
`pending.poll()` gives the answer if it has come (`.ok` or `.map_failed`),
else null, without waiting; `pending.is_done()` only says whether it has
come, and `pending.await(s)` waits for it (std's `Future` has those two
names). The answer is taken once, by `await` or by a `poll` that gives it;
`pending.abandon()` gives up on it instead.

```nox
reading = buffer.map_start(.read);        // this frame
...
if reading.poll()? => answer: {           // a later frame: here by now?
    try answer;
    buffer.read(0, out);
    buffer.unmap();
}
```

### Windows

`instance.surface(window)` takes a `std.WindowHandle` (xcb, Xlib, Wayland,
Win32, a Metal layer, or a page's canvas): what media's `win&.handle()`
gives, so neither library imports the other.

```nox
surface := try instance.surface(win&.handle());
adapter := try instance.adapter(s, .{ .surface = surface });
...
format := surface.preferred_format(adapter);
surface.configure(device, .{ .format = format, .width = size[0], .height = size[1] });
// each frame:
texture := surface.current_texture().ok orelse ...;    // .outdated: configure again
view := texture.view();
... a render pass into `view` ...
surface.present();
view.drop();
texture.drop();
```

`examples/window.nox` is a whole program (media's window, a turning
triangle), and `examples/web/` the same program in a page.

![A frame of examples/window.nox: an X11 window with a triangle, red, green and blue at its corners](examples/window.png)

### GPU timers

```nox
timer := gpu.Timer.new(device)? orelse ...;    // null without .timestamp_query
// each frame:
pass := encoder.compute_pass(.{ .timestamps = timer mut&.span("light"&) });
...
timer mut&.resolve(encoder);
device.queue.submit([encoder.finish()]&);
timer mut&.collect();                          // takes the frames read back by now
ms := timer&.mean("light"&);                   // milliseconds, over the frames so far
```

`collect` never waits: a frame whose times aren't back yet is taken at a
later call (meanwhile the frames that would reuse its buffer go untimed).
`timer.flush(s)` waits for all of them, for a tool or a test that stops.

The device must be asked for it: `adapter.device(s, .{ .features = [gpu.Feature{ .timestamp_query }]& })`
(`adapter.has(.timestamp_query)` says whether it can).

## Building

### Desktop

wgpu-native comes from
[its releases](https://github.com/gfx-rs/wgpu-native/releases): gpu's
`build.nox` names v29 for x86_64 and aarch64 Linux, x86_64 Windows (the
MinGW build) and x86_64 and aarch64 macOS, each with its SHA-256. The
first build for a system downloads it into the compiler's cache; every
build then adds its header folder, its library and the run-time path by
itself:

```sh
nox run app.nox              # a program whose build.nox names gpu
nox run tests/compute.nox    # gpu's own tests and examples, in its folder
```

On Windows the program finds `wgpu_native.dll` beside it or on the PATH:
copy it from the package's `lib` folder in the compiler's cache.

A program that imports `gpu.nox` by its path rather than as a package
links an unpacked release itself (`$NOX_WGPU`):

```sh
nox run app.nox --cflag -I$NOX_WGPU/include -l wgpu_native \
    --cflag -L$NOX_WGPU/lib --cflag -Wl,-rpath,$NOX_WGPU/lib
```

### Page

```sh
nox build --target wasm32-freestanding app.nox -o app.wasm --js app.js
```

(wgpu-native isn't fetched for a page: `build.nox` has no download for
wasm32, and a page doesn't need one.) `--js app.js` writes the program's
glue (the compiler's, from its `extern` declarations): it loads the
program and hands this library's `js/gpu.js` JavaScript's own values,
WebGPU's objects and descriptors in WebGPU's shape. The page loads it
with `app.js`, the compiler's `lib/js/nox.js` beside it, and `js/gpu.js`:

```js
import { load } from "./app.js";
import { Gpu } from "./gpu.js";
const gpu = new Gpu();                       // with media: new Gpu({ canvas: (id) => media.windows[id]?.canvas })
const program = await load(fetch("app.wasm"), gpu.imports());
gpu.attach(program);
await program.runMain();                     // (through `suspending`: it waits for the GPU)
```

A canvas is named by a number: `std.WindowHandle{ .canvas = 1 }` is the
page's first canvas, unless `new Gpu({ canvas })` says otherwise. An
export can give the page a GPU object as it is: `extern device := proc()
-> std.js.Object { return app.device.raw; }` gives the `GPUDevice`.

## Tests

| Test | What |
|---|---|
| `tests/compute.nox` | a compute shader, a buffer read back |
| `tests/render.nox` | a textured quad and a blended triangle with a depth buffer, the picture read back and checked |
| `tests/timer.nox` | two timed compute passes over ten frames |
| `tests/surface.nox` | three frames in a page's canvas (skipped elsewhere) |

Desktop: `nox run tests/X.nox` in gpu's folder. Without a GPU, Mesa's lavapipe
(`VK_ICD_FILENAMES=.../lvp_icd.json`) runs them on the processor.

Page: build each with its glue beside it,
`nox build --target wasm32-freestanding tests/X.nox -o tests/X.wasm --js tests/X.js`,
then

```sh
deno run --unstable-webgpu -A tests/page/run.mjs NOX/lib/js/nox.js tests/compute.wasm
node tests/page/chrome.mjs NOX/lib/js/nox.js tests/*.wasm     # headless Chrome, through Playwright
node tests/page/example.mjs NOX/lib/js/nox.js ../media     # examples/web, after building window.wasm
```

## Layout

- `gpu.nox`: the API.
- `native.nox`: the desktop, through wgpu-native's C header (`webgpu/wgpu.h`).
- `web.nox`: a page; descriptors go to `js/gpu.js` as WebGPU's own
  dictionaries (structs with its names, which the glue makes objects),
  commands one function each.
- `js/gpu.js`: the page's half (the functions of the module `"gpu"`).
- `build.nox`: wgpu-native, a release for each desktop system.

## Not yet

- Render bundles, error scopes, pipelines made asynchronously, external
  (video) textures, a device-lost callback.
- GPU code written in Nox instead of WGSL.
