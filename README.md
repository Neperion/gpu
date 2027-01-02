# gpu

The GPU for Nox programs, shaped like [WebGPU](https://www.w3.org/TR/webgpu/):
one API on the desktop and in a page, with timers for passes. Shaders
(compute, vertex and fragment) are written in Nox or in WGSL.

| Where | Through | State |
|---|---|---|
| Linux | [wgpu-native](https://github.com/gfx-rs/wgpu-native) v29 (Vulkan) | works (tested on an NVIDIA GTX 1060, an Intel HD 4600, and Mesa's lavapipe on x86-64 and AArch64; windows on Wayland and X11) |
| Windows | wgpu-native (Direct3D 12 or Vulkan) | works (tested on an NVIDIA GPU, and on GitHub's machines, which have no graphics card) |
| macOS | wgpu-native (Metal) | works (tested on a Mac with an A18 Pro, and on GitHub's virtual Macs, there as an Intel program too) |
| Page (`--target wasm32-freestanding`) | the browser's WebGPU (`js/gpu.js`) | works (tested in Chrome, Firefox, Safari 27 on macOS 26, and Deno) |

## Getting started

You need [Nox](https://github.com/Neperion/nox) (its README says how to
install it or build it from source) and a C compiler. In your program's
folder:

```sh
nox fetch --save gpu https://github.com/Neperion/gpu/archive/COMMIT.tar.gz
```

COMMIT is the newest one of [gpu's page](https://github.com/Neperion/gpu/commits/main).
This downloads gpu and writes it into the program's `build.nox`. Then, in
`double.nox`:

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");

START: [4]u32 = [1, 2, 3, 4];

// Runs on the GPU, once for each number.
double := proc.kernel(64)(numbers: *mut []u32, id: gpu.Ids) {
    n := numbers[id.global.x] orelse return;            // (past the last one)
    n* *= 2;
};

main := proc() -> Result(gpu.Error) {
    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    numbers := device.buffer_with("numbers"&, .{ .storage = true, .copy_src = true }, START&);
    device.kernel(double).run((numbers,), START.len);

    out: [START.len]u32 = undefined;
    try device.read(s, numbers, 0, out mut&);
    println(f"{out}");
    return .ok;
};
```

`nox run double.nox` prints `[2, 4, 6, 8]`. The first build downloads
[wgpu-native](https://github.com/gfx-rs/wgpu-native) too, once, and links
it (see Building).

[Everyday tasks](https://github.com/Neperion/gpu/blob/main/docs/everyday.md)
has a whole program for each common job: a formula for a million numbers,
their sum, a simulation, a photo changed or shown, a picture drawn into a
file, thousands of things that move, and what to do without a graphics card.

### Examples

In a clone of this repository, `nox run examples/window.nox` and so on:

| Example | What |
|---|---|
| `examples/window.nox` | the smallest program that draws in a window: a turning triangle (`examples/web/` has it in a page) |
| `examples/scene.nox` | a lit scene: 145 boxes drawn with one call, a camera, depth, smooth edges |
| `examples/particles.nox` | 100,000 particles that a kernel moves toward the mouse, drawn from the buffer it writes |
| `examples/photo.nox` | a filter over a photo, from file to file, without a window: `-- photo.jpg drawing.png` |

[media](https://github.com/Neperion/media) opens their windows (on Linux
it needs `libwayland-dev libxcb1-dev libasound2-dev`), and
[codec](https://github.com/Neperion/codec) reads and writes the photo.

![A frame of examples/scene.nox: rows of boxes in many colors and heights on a grey floor, lit from one side](examples/scene.png)

## Use

### Buffers

A buffer holds items of one type, and says so in its own:

```nox
particles := device.buffer(Particle, .{ .len = COUNT });                  // a gpu.Buffer(Particle), all zeros
device.queue.write(particles, 0, start[..]);                              // `start: *[]Particle`
corners := device.buffer_with("corners"&, .{ .vertex = true }, CORNERS&);  // made with its items in it
```

- **Every place and count is in items, never bytes**: `queue.write(particles,
  10, some)` starts at the eleventh particle, `particles.range(100, 50)` is
  fifty of them from the hundred-and-first on. Copies, maps, vertex and
  index buffers and indirect draws count the same way.
- The compiler checks what goes where. Items of another type than the
  buffer's, the buffers of a kernel in the wrong order, a vertex buffer of
  another struct than the shader reads, indices that are neither `u16` nor
  `u32`: none of them compiles. (`tests/refused/` has one of each.)
- `try device.read(s, particles, 0, out)` copies items back and waits for
  them: right for tests, tools and results needed at once. A frame that
  must not wait copies into a buffer of its own and maps it (see "Waiting
  for the GPU").
- What changes every frame, or for every draw, needs no buffer of its own:
  `encoder.upload(places)` (see "Data for one frame").
- Without a `usage` a buffer is for kernels, shaders and copies both ways.
  Any other use is named: `.usage = .{ .vertex = true, .copy_dst = true }`.
- `numbers.as(gpu.DrawArgs)` sees the same memory as another type,
  `buffer.any()` is what a descriptor takes that asks for bytes (a
  texture's copy), and bytes without a type of their own are a
  `gpu.Buffer(u8)`.

### Kernels: compute shaders in Nox

A kernel is a procedure the GPU runs, once for each item of a grid. The
compiler writes it as WGSL, so it runs wherever gpu does, with nothing to
load and no struct layout to keep in step:

```nox
Particle := struct { at: Vec(2, f32), speed: Vec(2, f32) };

// 64 invocations to a workgroup
move := proc.kernel(64)(particles: *mut []Particle, time: *f32, id: gpu.Ids) {
    p := particles[id.global.x] orelse return;     // (past the last one)
    p*.at += p*.speed * Vec(2, f32).splat(time*);
};
```

```nox
mover := device.kernel(move);
defer mover.drop();
mover.run((particles, time), COUNT);               // its buffers, in the order of its parameters
```

`run` counts in items (`run((photo, out), width, height)` for a kernel over
a picture), sends the work off and doesn't wait: `device.read` and
`device.read_texture`, which bring results back, do. What a frame runs
again and again keeps its group, and shares one pass with the other
kernels:

```nox
group := mover.bind((particles, time));
defer group.drop();

encoder := device.encoder();
pass := encoder.compute_pass();
pass.run(mover, group, mover.groups(COUNT));       // workgroups enough for COUNT items
pass.end();
device.queue.submit([encoder.finish()]&);
```

- `*[]T` and `*T` are read-only storage buffers, `*mut []T` and `*mut T`
  ones the kernel writes. `*gpu.Uniform(T)` is a uniform buffer (made with
  `.uniform = true`), quicker to read on many cards. Each takes a
  `gpu.Buffer(T)`, or a part of one: `bind((particles.range(0, 100), time))`.
- `static.group tile: [64]f32;` at the top level is workgroup memory,
  `gpu.barrier()` and `gpu.storage_barrier()` make the workgroup wait, and
  `std.atomic.Value(u32)` in a buffer works from many invocations.
  `gpu.group_load(p)` waits and gives all of them the same value.
  `static.thread depth: u32 = 0;` is a variable of each invocation's own.
- WGSL of your own goes into a kernel the way assembly goes into a
  program: `gpu.wgsl("%[sum] = %[a] + %[b];", .{ .a = a, .b = b }, struct {
  sum: u32 }).sum` in a procedure, and `gpu.wgsl(builtin.read_file(
  "noise.wgsl"));` at the top level for a file of functions, which
  `extern simplex: proc(p: Vec(3, f32)) -> f32;` declares.
- A kernel calls other procedures, `std.math` and `std.math.vec` among
  them, and they can be the CPU's too. What a GPU can't do (text, `u64`,
  recursion) is a compile error. The language reference's "GPU kernels"
  has the whole list.

A kernel also takes textures and samplers, behind a pointer. `load` gives
null outside the texture (all of it: `tests/kernel_textures.nox`):

```nox
// each pixel, the average of itself and the 4 to its right
smear := proc.kernel(8, 8)(
    photo: *gpu.Texture2d(f32),
    out: *mut gpu.StorageTexture2d(.rgba8unorm),
    id: gpu.Ids,
) {
    at: Vec(2, u32) = [id.global.x, id.global.y];
    if !(at < photo.size()).all() {
        return;
    }
    sum := Vec(4, f32).splat(0);
    count: f32 = 0;
    for dx: u32 in 0..5 {
        sum += photo.load(at + [dx, 0])? orelse break;    // past the edge
        count += 1;
    }
    out.store(at, sum / Vec(4, f32).splat(count));
};
```

```nox
smearer := device.kernel(smear);
group := smearer.bind((photo.view(), smeared.view()));     // a view for a texture
...
pass.run(smearer, group, (width + 7) / 8, (height + 7) / 8);
```

- `bind` takes a tuple with an item for each parameter: a `TextureView`, a
  `Sampler`, a buffer or a range of one; or `[a, b]&` when they are all
  buffers of one type.
- `photo.sample(smooth, at, 0)` blends as the sampler `smooth:
  *gpu.Sampler` says. All of WGSL's texture types are there (arrays, cubes,
  3D, depth, multisampled). `*gpu.ExternalTexture` is a frame of a page's
  video, and `bind` takes one for it (see "A page's video and pictures").
- What the kernel does with each texture and sampler decides its binding's
  layout. An `f32` texture it only loads can be of any float format; one it
  samples has to be filterable (`r32float` needs a feature for that).

The invocations of a kernel that the GPU runs in step, a subgroup, can add
up, compare and swap what each has without memory in between
(`gpu.subgroup_add(x)`, `gpu.subgroup_shuffle(x, n)`, `gpu.quad_swap_x(x)`,
...; the language reference's "GPU kernels" has them all, and
`tests/subgroups.nox` uses each). Not every GPU has them, so name a plain
kernel for the others:

```nox
sums := device.kernel(sums_by_subgroups, sums_plain);
```

"What only some GPUs have" below says more. wgpu-native has subgroups on
Vulkan and Metal, and on Direct3D 12 only with Microsoft's
`dxcompiler.dll`.

In debug and safe builds a kernel keeps Nox's checks. An invocation whose
index is out of bounds, or whose integers overflow, writes nothing more,
and the program says so, as soon as it reads something back
(`device.read`, `device.read_texture`) or shows a few frames more
(`gpu.Screen`):

```
gpu: src/sim.nox:12:9: index out of bounds in kernel 'move' (invocation 1000, 0, 0; 23 more failed)
```

It says the first one, once. `device.kernel_fault(s)` gives it to the
program, for a test or a message of its own, and starts afresh:

```nox
if (try device.kernel_fault(s))? => fault: {
    println(f"{fault&.fmt()}");
}
```

Asking waits for the GPU, so do it now and then, not after every pass.
The checks use one storage buffer more (binding N, after the kernel's own;
some GPUs allow a shader only 8). `-O fast` has neither.

`builtin.gpu.kernel(move).wgsl` is the shader's text, to read or to use
with `device.shader` yourself.

### Vertex and fragment shaders in Nox

A vertex shader says where each corner of a triangle lands, a fragment
shader the color of each pixel in it:

```nox
Camera := struct { size: Vec(2, f32), away: Vec(2, f32) };
Quad := struct { at: Vec(2, f32), uv: Vec(2, f32) };
Corner := struct { place: gpu.Position, uv: Vec(2, f32) };

place := proc.vertex(camera: *Camera, quad: Quad, moved: Vec(2, f32)) -> Corner {
    at := (quad.at + moved - camera*.away) / camera*.size;
    return .{ .place = .{ .x = at.x * 2 - 1, .y = 1 - at.y * 2 }, .uv = quad.uv };
};

shade := proc.fragment(photo: *gpu.Texture2d(f32), smooth: *gpu.Sampler, corner: Corner) -> Vec(4, f32) {
    return photo.sample(smooth, corner.uv);
};
```

```nox
quads := device.drawing(place, shade, .{
    .targets = [gpu.ColorTarget{ .format = .bgra8unorm, .blend = gpu.BlendState.alpha_blending() }]&,
    .steps = [gpu.VertexStepMode{ .vertex }, .instance]&,
});
groups := quads.bind((camera_buffer,), (photo_view, sampler));
...
pass.use(quads, groups, (corners, moves));     // two vertex buffers: a `Quad` a corner, a `moved` an instance
pass.draw(4, moves_count);
```

- A pointer is a binding, as in a kernel, and each shader has its own list
  of them; `()` for one that has none. A value of the vertex shader is
  read from a vertex buffer: `use` takes one for each, a `gpu.Buffer(Quad)`
  for a `Quad`. `steps` says which of them go by instance (without it, none).
- The fragment shader takes what the vertex shader returns: a struct with a
  field of type `gpu.Position`, or that alone. It returns a color, a struct
  of a color for each target (a `gpu.Depth` among them is the pixel's
  depth), or nothing. For a pass that only writes depth, that is
  `proc.fragment() { }`.
- `use` sets the pipeline, both groups and the vertex buffers, in a pass or
  a render bundle. Then draw as ever: `draw`, `draw_indexed`,
  `draw_indirect`. The options are a render pipeline's (`primitive`,
  `depth_stencil`, `multisample`).
- Without a level, `sample` lets the GPU pick the mipmap (in a fragment
  shader). `gpu.VertexIds`, `gpu.PixelIds`, `gpu.discard()` and `gpu.dpdx`
  are in the language reference's "Vertex and fragment shaders".

The checks and `device.kernel_fault` are a kernel's. A pixel that fails one
stays as it was; a triangle with a corner that does isn't drawn:

```
src/quads.nox:9:18: index out of bounds in vertex shader 'place' (vertex 2, instance 1)
```

A page's vertex shaders can't write to a buffer, so there such a triangle
is missing without a word. On the desktop it is told where the GPU has
`Feature.vertex_writable_storage`.

### What only some GPUs have

A device has every feature and the highest limits of its GPU: there is
nothing to ask for. `device.has(.shader_f16)` and `device.limits()` say what
it got.

```nox
// 16-bit floats where the GPU has them, a workgroup of 1,024 where it can:
// the first kernel. The second one everywhere else
blur := device.kernel(blur_by_halves, blur_plain);
group := blur.bind((photo_view, out));             // the same, whichever it is
```

- The two take the same buffers, textures and samplers in the same order;
  the compiler refuses others. Their ids, workgroup sizes and code are
  their own.
- `kernel_start` takes a second kernel too, and `drawing` and
  `drawing_start` a second fragment shader, after the options.
- `device.can_run(kernel)` and `device.can_draw(shader)` say it as an
  answer, for a program that would rather do something else.
- Without a second one, a kernel that the device can't run is an error of
  the GPU's, and a line says why: ``gpu: kernel 'sums' needs `.subgroups`,
  which this device doesn't have``.
- **Your GPU probably has more than your users' have.** `.plain = true` in
  the device's options gives one with WebGPU's own limits and no features,
  to try the program as it runs there.
- What the program can't do without goes in the options too: `.features =
  [gpu.Feature{ .texture_compression_bc }]&`, `.limits`. Where the GPU
  lacks it there is no device (`.no_device`), and a line names what is
  missing.

### Compute shaders in WGSL

The same with a shader in WGSL, doubling numbers (all of it:
`tests/compute.nox`):

```nox
s := std.Stream.blocking();
instance := gpu.Instance.new();
defer instance.drop();
adapter := try instance.adapter(s, .{ });
defer adapter.drop();
device := try adapter.device(s, .{ });
defer device.drop();

data := device.buffer(u32, .{ .len = 1000 });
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
try device.read(s, data, 0, values mut&[..]);
```

- Names are WebGPU's, written the Nox way: `createBuffer` is
  `device.buffer`, `beginRenderPass` is `encoder.render_pass`,
  `"rgba8unorm-srgb"` is `.rgba8unorm_srgb`, `"2d"` is `.d2`. Usage flags
  are structs of bools: `.{ .storage = true, .copy_dst = true }`.
- Descriptors are structs with WebGPU's defaults, so only what differs is
  written: `device.texture(.{ .size = .{ .width = 64, .height = 64 }, .format = .rgba8unorm, .usage = .{ .render_attachment = true } })`.
- Objects are handles: copying one copies the handle. `drop()` lets go of
  one; `destroy()` frees a buffer's, texture's or query set's memory at once.
- `device.errors()` counts the GPU's errors that no error scope caught
  (each is printed as it comes; see Errors).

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

### Pipelines made in the background

Making a pipeline translates and compiles its shader, which for big
shaders is the slow part of starting a program. `device.compute_pipeline_start(d)`
and `device.render_pipeline_start(d)` make one without waiting (WebGPU's
`create...PipelineAsync`): in a page by the browser, on the desktop by a
few threads, so several are made at once. They give a
`gpu.PendingCompute` or `gpu.PendingRender`, with `is_done`, `await`,
`poll` and `abandon` as for `Pending`. What the descriptor names and points
to is the program's again at once.

```nox
light_coming := device.compute_pipeline_start(.{ .module = world, .entry = "light"& });
sky_coming := device.compute_pipeline_start(.{ .module = world, .entry = "sky"& });
light := try light_coming.await(s);         // both are being made meanwhile
sky := try sky_coming.await(s);
```

Kernels and drawings written in Nox come the same way, WGSL and all:
`device.kernel_start(move)` gives a `gpu.PendingKernel`, and
`device.drawing_start(place, shade, .{ ... })` a `gpu.PendingDrawing`.

The threads are two less than the processor has, and eight at most: a
shader compiler can take hundreds of megabytes, and dozens at once would
be too many for a small computer. They make the pipelines in the order
they were asked for, so asking for the longest first saves time.

A page answers `.pipeline_failed` for a pipeline that can't be made. On the
desktop such a pipeline still comes, and its errors are printed and counted
in `device.errors()`, as for `compute_pipeline`.

`tools/shader_time.nox` times a program's WGSL: how long each module takes
to parse and each pipeline to be made, one after another or
(`--parallel`) all at once:

```sh
nox run tools/shader_time.nox -- shaders/common.wgsl+shaders/lighting.wgsl shaders/gen.wgsl
nox run tools/shader_time.nox -- --parallel --backend dx12 shaders/gen.wgsl
nox run tools/shader_time.nox -- --fresh --only trace_pass a.wgsl b.wgsl
```

The driver keeps what it compiled, so only the first run after a shader
changes shows the real cost. `--fresh` gives every entry point a new name,
so each run is a first one; `--only` makes just the pipelines whose names
start with the given ones (comma-separated). With several modules, each
line names its module, which makes it easy to time versions of one shader
side by side.

### Threads

On the desktop one device can be used from several threads at once: pass
the `gpu.Device` (with its `queue`) to each, and each makes buffers,
textures and bind groups, records commands with its own encoder, submits
them, maps buffers and makes pipelines, with no lock of its own.
Pipelines, layouts, bind groups, buffers, textures, samplers and shader
modules made on one thread can be used on any other.

What one thread changes as it goes stays with one thread at a time: an
encoder and its passes, a buffer while it is mapped, a `Pending`, a
`Timer`, a `ShaderWatch`. Error scopes belong to the thread that pushed
them (as in wgpu's Rust API): a scope catches only the errors of its own
thread's calls on that device, so threads that try things in scopes don't
catch each other's errors. A pipeline made in the background
(`compute_pipeline_start`) is made on a thread of the library's, outside
the caller's scopes. A page has one thread.

### Backends

`gpu.Instance.new(.{ .backend = .dx12 })` asks for one backend of the
desktop's: `.vulkan`, `.dx12`, `.metal` or `.gl` (the default, null, is
wgpu's own choice: Vulkan, Metal or Direct3D 12, then OpenGL).
`adapter.backend()` says which one an adapter runs on (`.webgpu` in a page).
On Direct3D 12 shaders are compiled by DXC when dxcompiler.dll is beside the
program or on the PATH, and otherwise by the older, much slower FXC.

**Direct3D 12 compiles every shader again at every start.** gpu keeps no
pipeline cache: wgpu-native's C API has none, and wgpu's own cache works
on Vulkan only (on Direct3D 12 it holds nothing). On Vulkan the driver
keeps its own cache, so only the first start after a shader or driver
change pays. On Direct3D 12 there is no such cache, and every start pays
the full time. For Roamstead's 21 pipelines on an RTX 4070 SUPER, a warm
start takes about 0.1 s on Vulkan and 14 s on Direct3D 12 one after
another (making them at once helps). So prefer Vulkan, the default on
Windows, and keep Direct3D 12 as a fallback for machines without a working
Vulkan driver.
What a cache would take, and what it gave when built and measured, is in
[docs/pipeline-cache/](docs/pipeline-cache/README.md).

**On Linux, count on Vulkan.** wgpu passes over cards whose Vulkan driver
says of itself that it isn't finished, such as Mesa's for Intel graphics of
2012 and 2013. `gpu.Instance.new(.{ .unfinished_drivers = true })` takes them
too (or `WGPU_ALLOW_UNDERLYING_NONCOMPLIANT_ADAPTER=1` in the environment):
on an Intel HD 4600 (Haswell) all of gpu's tests pass that way.

An X11 window can fail when the X server runs on another card than the one
that draws: with the desktop on a GTX 1060 (driver 580), the X server refuses
the pictures of the same laptop's Intel HD 4600, and `surface.configure` stops
the program with "Invalid surface". Vulkan's own demo, vkcube, fails there
too. A Wayland window works (media opens one on a Wayland desktop), and so
does an X11 window with `MESA_VK_WSI_DEBUG=sw` in the environment, which has
Mesa copy each picture with the processor.

Without a Vulkan card wgpu falls back to OpenGL, and not everything works
there. On Mesa's OpenGL, buffers, kernels, drawing, 2D textures and windows
do (those need the instance's `.window`); wgpu gets 1D, multisampled and
cube textures and some layers of texture arrays wrong, and doesn't copy
depth textures. On NVIDIA's driver (580, a GTX 1060) wgpu gives no OpenGL
device at all ("Parent device is lost"): it gets OpenGL 3.3 there and then
wants compute shaders of it.

What wgpu writes to its log goes to stderr, after `gpu: wgpu:`: errors, and
with `.debug = true` warnings too.

WGSL's `textureNumLayers` is wrong on Direct3D 12: wgpu 29 answers with the
number of mip levels, and a storage texture's shader doesn't compile
(fixed in wgpu 30). In WGSL of your own, pass the number in a uniform;
kernels written in Nox are told by the library. A texture that one group
binds both as a read-only storage texture and as an ordinary one loses the
Direct3D 12 device (wgpu 31 still does it): bind it one way.

Without a graphics card, Direct3D 12 runs shaders on the processor (WARP,
"Microsoft Basic Render Driver"). Good for a test, but it has mistakes of its
own: `tanh` goes on rising past 1 (1.1 for 8.75), and with DXC the kernel
`unions` of [tests/kernels.nox](tests/kernels.nox) never ends in a `-O fast`
build. Microsoft's newer WARP (1.0.23 on NuGet) ends it but gives wrong
numbers in another, `corners`. With FXC all of them are right.

### Windows

`gpu.Screen` is a window to draw in, with the device that does it. It takes
a `std.WindowHandle` (xcb, Xlib, Wayland, Win32, a Metal layer, or a page's
canvas): what media's `win&.handle()` gives, so neither library imports the
other.

```nox
screen := try gpu.Screen.open(s, win&.handle(), win&.size(), .{ .depth = .depth24plus, .samples = 4 });
boxes := screen&.drawing(place, shade);                  // a drawing that fits the window's format, depth and samples
buffer := screen.device.buffer(Box, .{ .len = 100 });    // the device, for all else
...
// each frame
if (try screen mut&.frame(win&.size()))? => frame: {
    pass := frame.render_pass(.{ .r = 0.5, .g = 0.65, .b = 0.8 });    // the window, filled with a color
    pass.use(boxes, groups, (corners, list));
    pass.draw(36, 100);
    pass.end();
    frame.show();
}
```

- Give `frame` the window's size each time: when it changed, the surface,
  the depth texture and the samples are made again at that size.
- It gives null when there is nothing to draw in now: the window is
  minimized or hidden (it waits a hundredth of a second then, since nothing
  else does), or the card is still busy with earlier frames. Handle the
  window's events and ask again.
- `.lost` says that the device is gone: open another screen and make
  everything again, or draw another way.
- `frame.encoder` takes copies and compute passes, `frame.view` is the
  window's picture for passes of your own, and `frame.render_pass(null)`
  goes on with what earlier passes of the frame drew.
- `.instance`, `.adapter` and `.device` among the options are what
  `Instance.new`, `instance.adapter` and `adapter.device` take: `.device =
  .{ .features = ... }`.

**Colours brighter than white**, on an HDR screen: open the window with
`.output = .{ .hdr = true }`, and let the shader write its colours through
`screen.display`. The same program draws in an ordinary window too:

```nox
screen := try gpu.Screen.open(s, win&.handle(), win&.size(), .{ .output = .{ .hdr = true } });
sun := screen&.drawing(place, shade);
groups := sun.bind((), (screen.display, glow));

shade := proc.fragment(display: *gpu.Display, glow: *Vec(3, f32)) -> Vec(4, f32) {
    // amounts of light, 1 as bright as white; `headroom` is how far above that the screen goes
    light := vec.min(glow*, Vec(3, f32).splat(display*.headroom));
    return display*.color(light);
};
```

- Each system takes such colours in its own way: a desktop window of 16-bit
  floats wants amounts of light, a page's canvas sRGB's numbers going on
  above 1, and on Windows white is not 1 but what the user has set
  ("SDR content brightness"). `Display.color` knows them all; without HDR it
  is the usual sRGB. In WGSL, `white`, `headroom` and `encoded` are three
  numbers to do it with.
- `screen.output.hdr` is true where the window can and its screen is
  switched to HDR: on Windows (Direct3D 12 and Vulkan), macOS and in Chrome.
  On Linux it is true wherever the desktop takes HDR windows (Vulkan on
  Wayland), as nobody says how the screen is set, and the desktop then cuts
  off what the screen hasn't got. Firefox and Safari don't show HDR canvases
  yet.
- The window's format is chosen once, so that pipelines go on fitting it.
  `screen.display` follows the window to other screens: colours stay right on
  an ordinary one, with a `headroom` of 1. A window that opened on an ordinary
  screen stays an ordinary one until its `Screen` is opened again.
- Linux and pages don't say how bright the screen goes: `.headroom` in
  `.output` is what is taken there (4).
- `render_pass`'s colour is in sRGB's numbers in every window.
- Without HDR, `.format = .rgb10a2unorm` has finer shades than 8 bits at the
  same cost. It is a wish, as `.present` is: `screen.output.format` says what
  the window has.

What it does can be written out too, for several windows on one device or
a frame unlike this one:

```nox
surface := try instance.surface(win&.handle());
adapter := try instance.adapter(s, .{ .surface = surface });
...
format := surface.output(device).format;
surface.configure(device, .{ .format = format, .width = size[0], .height = size[1] });
// each frame:
texture := surface.current_texture().ok orelse ...;    // .outdated: configure again
view := texture.view();
... a render pass into `view` ...
surface.present();
view.drop();
texture.drop();
```

macOS gives no texture for a window that can't be seen (covered,
minimized, or not on the screen yet just after it opened): that is
`.occluded`. Skip the frame and sleep a few milliseconds, since nothing
waits for the screen then.

`.timeout` says that the card is busy with earlier work (a second of it,
say, after a first frame with much to upload) and that no picture is free
yet: skip the frame, handle the window's events, and ask again. It comes
after a second at most.

**When a frame is shown** is the configuration's `present`: `.fifo`, one frame
every time the screen draws, or `.immediate` for the least delay, `.mailbox`
for the newest whole frame without waiting, `.fifo_relaxed`. Every system has
a different few of them, so it is a wish: the window does the nearest it can.
`surface.present_mode(device, .immediate)` says what that is, for a line in
the settings. `.alpha = .premultiplied`, a window one can see through, works
the same way (`surface.alpha_mode`).

```nox
surface.configure(device, .{ .format = format, .width = size[0], .height = size[1], .present = .immediate });
```

Without a `Screen`, `surface.output(device, .{ .hdr = true })` gives the
format for colours brighter than white, and the `gpu.Display` for the
shaders:

```nox
out := surface.output(device, .{ .hdr = true });       // 16-bit floats where the screen is HDR, else the ordinary format
display := device.buffer_with("display"&, .{ .storage = true, .copy_dst = true }, [out.display]&);
surface.configure(device, .{ .format = out.format, .width = size[0], .height = size[1] });
// each frame:
if surface.screen() != on { // another screen, or another brightness: `display` takes up to a few milliseconds
    on = surface.screen();
    device.queue.write(display, 0, [surface.display(device, out.format)]&);
}
```

What a window can't do at all (another format, a size beyond the device's) is
an error like others: printed, counted in `device.errors()`, and
`current_texture` gives `.failed`. A window of no size, such as a minimized
one on Windows, gives `.occluded` until it is configured with one.

On Linux, `gpu.Instance.new(.{ .window = win&.handle() })` lets the program
draw in its windows with OpenGL too (`Screen` does it), on computers without a Vulkan card
(see [Backends](#backends)): OpenGL has to know the display from the start.

### Errors

A shader's error is printed as a compiler's, with the line and marks
under what it is about, and counted in `device.errors()`:

```
gpu: shaders/lighting.wgsl:120:18: error: expected `;`, found "u"
        let y = 1 + 2.0u;
                     ^
```

WGSL has no imports, so programs glue files together. `device.shader_parts`
takes the files with their names, and its messages name the file and the
line in it instead of a line of the glued text:

```nox
module := device.shader_parts("world"&, [
    gpu.ShaderPart{ .name = "shaders/common.wgsl"&, .wgsl = COMMON& },
    gpu.ShaderPart{ .name = "shaders/lighting.wgsl"&, .wgsl = LIGHTING& },
]&);
messages := try module.messages(s, a);       // WebGPU's getCompilationInfo
defer messages mut&.drop(a);
for m: in messages.items {
    println(f"{m*.file}:{m*.line}:{m*.column}: {m*.kind.tag_name()}: {m*.text}");
}
```

(On the desktop wgpu stops at a module's first error and has no warnings;
a page has all the browser's messages.)

Error scopes catch the errors of the calls between `push_error_scope` and
`pop_error_scope`, so a program can try something and react:

```nox
device.push_error_scope(.out_of_memory);
big := device.buffer(f32, .{ .len = 1 << 30 });
text: [512]u8 = undefined;
if try device.pop_error_scope(s, text mut&[..]) => e: {
    ... e.kind, e.message: try a smaller one ...
}
```

`device.lost(message)` is null while the device works, and says why once
it is lost (`.unknown`: the driver reset the GPU, the system slept, ...;
`.destroyed`: the program called `device.destroy()`). A lost device does
nothing: ask for an adapter and a device again, and make everything again.

What gpu keeps in the program's memory (what `upload` wrote, shaders'
names, the parts of a pipeline made in the background) comes from
`DeviceOptions.allocator`. When that has no more, gpu takes the system's
memory, and the device has an `.out_of_memory` error like those of the GPU's
memory: a scope catches it, `errors()` counts it, and the frame goes on. Calls
that give a `Result` return `.out_of_memory`.

For graphics debuggers (RenderDoc, PIX, Xcode, a browser's tools),
encoders and passes have `push_debug_group(label)`, `pop_debug_group()`
and `insert_debug_marker(label)`, and `device.start_capture()` /
`stop_capture()` record a frame when the program runs under one.
`gpu.Instance.new(.{ .debug = true })` turns on the system API's own
checks (Vulkan's validation layers, Direct3D 12's debug layer), slow and
off by default. `instance.report()` counts the objects wgpu holds, to find
leaks, and `adapter.info(buffer)` gives the adapter's vendor, architecture,
name, driver, PCI ids, kind and subgroup sizes.

### Look work: reloading shaders, checked struct layouts

`gpu.ShaderWatch` watches a module's files and gives a new module once
one changed and the WGSL compiles, so a change shows in a moment instead
of after a restart (the desktop's; a page has no files). A change is
found by the files' text, not their times, so two saves within a second
both count (Windows keeps file times in whole seconds):

```nox
watch := gpu.ShaderWatch.new("world"&, ["shaders/common.wgsl"&, "shaders/lighting.wgsl"&]&);
world := watch mut&.load(s, a, device)? orelse return .no_shader;
// each frame (it looks at the files every quarter of a second):
if watch mut&.reload(s, a, device)? => fresh: {
    lighting_coming = device.compute_pipeline_start(.{ .module = fresh, .entry = "light"& });
    ...                                    // swap when it comes, then drop the old ones
}
```

A broken change is printed (by file and line) and gives nothing: the
program keeps drawing with what it has.

`gpu.check_layout(T, WGSL, "Name")` checks, while the program compiles,
that the Nox struct `T` has each member of the WGSL struct `Name` at the
same byte and of the same size (WGSL's layout rules: a `vec3f` aligned to
16, arrays strided by their element's alignment, `@align` and `@size`),
and stops the build at the first that differs:

```nox
SHADER := builtin.read_file("shaders/frame.wgsl");
Frame := struct.ordered { view: [4][4]f32, sun: [3]f32, time: f32, lights: [2]Light };
gpu.check_layout(Frame, SHADER, "Frame");     // at the top level: runs while compiling
```

```
error: gpu.check_layout: Light.color: 16 bytes in WGSL but 12 in Nox
```

Fields are matched by name; a field named `_...` is padding; a struct
field or an array of structs is checked against its member's struct; a
runtime-sized array at the end needs no field. `gpu.layout_difference`
is the same check as a value, for a shader read at run time.

### Newer WebGPU

What WebGPU gained in 2025 and 2026, where the engine has it:

```nox
adapter := try instance.adapter(s, .{ .feature_level = .compatibility });   // older GPUs too
if instance.has_wgsl("pointer_composite_access"&) { ... }                   // WGSL's `requires` names

// immediates: a few bytes a shader reads as `var<immediate> push: Push;`,
// set per dispatch or draw, without a buffer (`device.has(.immediates)`,
// `device.limits().max_immediate_size` bytes of them)
layout := device.pipeline_layout("push"&, groups&, 8);                     // 8 bytes of immediates
pass.set_immediates(0, std.mem.as_bytes(numbers&));

// a one-channel texture seen as grey (`.texture_component_swizzle`)
view := texture.view(.{ .swizzle = gpu.Swizzle.of("rrr1"&) });

// a depth buffer that never leaves the pass (kept on chip on tile GPUs)
depth := device.texture(.{ ..., .usage = .{ .render_attachment = true, .transient_attachment = true } });
```

New features: `.core_features_and_limits`, `.texture_formats_tier1`,
`.texture_formats_tier2`, `.texture_component_swizzle`,
`.subgroup_size_control`, `.immediates`, and
`.texture_compression_unaligned`, which allows compressed textures of any
size, not only whole blocks: a 5x5 BC1 picture without padding it to 8x8.
`device.texture_with` writes such a texture up to its blocks' edge. A page
has immediates wherever WGSL has `immediate_address_space`, and the same
shader works there and on the desktop without `requires`. wgpu-native has no swizzles, no
subgroup size control, no unaligned compressed textures, and makes
transient textures ordinary ones;
`has_wgsl` there answers from the list naga takes.

### Uploads

```nox
corners := device.buffer_with("corners"&, .{ .vertex = true }, CORNERS&);

// a picture from media.image (rows packed; any format but depth/stencil)
picture := device.texture_with(.{
    .size = .{ .width = image.width, .height = image.height },
    .format = .rgba8unorm_srgb,
    .mip_levels = gpu.mip_levels(image.width, image.height),
    .usage = .{ .texture_binding = true, .render_attachment = true },
}, std.mem.bytes_of(image.pixels));

mipmaps := gpu.Mipmaps.new(device);     // keeps a pipeline per format
defer mipmaps mut&.drop();
mipmaps mut&.make(picture);             // or .record(encoder, picture)
```

`texture_with` writes every layer of level 0 and adds `copy_dst`;
`TextureFormat.block()` gives the bytes per texel (per block when
compressed).

`read_texture` is the way back, for screenshots, tests and results: it
waits for the GPU, and packs the rows, which copies want at multiples of
256 bytes:

```nox
texels := try a.alloc(u8, usize.from(width * height) * 4);
try device.read_texture(s, picture, texels);       // `picture` made with `.copy_src = true`
```

### Data for one frame

A camera, the places of a thousand things, vertices made anew: what a
frame's commands read once goes up with them, without a buffer to make, to
keep large enough and to drop.

```nox
encoder := device.encoder();
camera := encoder.upload([Camera{ .size = size, .away = away }]&);      // a range of a buffer: a gpu.BufferRange(Camera)
groups := quads.bind((camera,), (photo_view, sampler));
defer groups.drop();
pass := encoder.render_pass(...);
pass.use(quads, groups, (corners, encoder.upload(moves)));              // `moves: *[]Vec(2, f32)`, made this frame
pass.draw(4, u32.from(moves.len));
pass.end();
device.queue.submit([encoder.finish()]&);
```

- Each `upload` has a place of its own. Two `queue.write`s to one buffer
  are both done before the next `submit`, so every draw in it sees the
  second; what two draws are given by `upload` stays apart.
- The range goes wherever a buffer does, to be read: a kernel's or
  shader's `bind`, `use`, `set_vertex_buffer`, `set_index_buffer`,
  `draw_indirect`. `range.range(10, 5)` is a part of it.
- It is good until its encoder is submitted. Then the memory is for the
  next encoder: a frame settles on one buffer and one write, however many
  uploads it has. In debug and safe builds a late use is an error that
  says so (Safari's says "Invalid CommandEncoder").
- `(vertices:, room:) = encoder.upload_room(Vertex, 4 * count);` gives
  room to write the items in place, instead of making a list first.
- `encoder.write(particles, 10, some)` changes a buffer that stays, in its
  turn among the encoder's commands: passes recorded before it see what
  was there. `queue.write` comes before all of them. `write_texture` is
  there for both too.

For many draws with some data each, make that data a value that the vertex
shader takes for each instance, upload it once for all of them, and tell
each draw which one is its own:

```nox
place := proc.vertex(at: Vec(2, f32), thing: Thing) -> Corner { ... };  // `.steps = [.vertex, .instance]`

pass.use(things, groups, (corners, encoder.upload(all)));
for thing: in all, i: u32 in 0.. {
    pass.draw(thing*.corners, 1, thing*.first, i);                      // `i`: its item of `all`
}
```

What 5,000 draws, each with 32 bytes of its own, take of the processor
(`tools/upload_time.nox`, `-O fast`, one core of a cloud machine):

| | Desktop (Vulkan) | Chrome |
|---|---|---|
| a new buffer and bind group for each draw | 41 ms | 54 ms |
| `encoder.upload` and a bind group for each draw | 32 ms | 14 ms |
| `queue.write` for each draw, a dynamic offset | 7.2 ms | 2.8 ms |
| `encoder.upload` for each draw, as a vertex buffer | 1.3 ms | 3.4 ms |
| one `upload_room`, `first_instance` | 0.3 ms | 0.4 ms |

### Render bundles, multi-draw, pipeline statistics

```nox
// recorded once, played each frame
recorder := device.bundle_encoder(.{ .colors = [gpu.TextureFormat{ .bgra8unorm }]&, .depth_stencil = .depth24plus });
recorder.set_pipeline(terrain);
recorder.set_bind_group(0, world);
recorder.set_vertex_buffer(0, chunks);
recorder.draw(vertices);
scene := recorder.finish("scene"&);
pass.execute_bundles([scene]&);

draws := device.buffer(gpu.DrawArgs, .{ .len = 64, .usage = .{ .indirect = true, .storage = true } });
pass.multi_draw_indirect(draws, 0, 64);                       // 64 draws
pass.multi_draw_indirect_count(draws, 0, counts, 0, 64);      // as many as a compute pass wrote

// how many invocations a pass ran (the desktop: `.pipeline_statistics`)
set := device.query_set(.{ .kind = .pipeline_statistics, .count = 1,
    .statistics = [gpu.PipelineStatistic{ .fragment_shader_invocations }]& });
pass.begin_statistics(set, 0); ... pass.end_statistics();
encoder.resolve_query_set(set, 0, 1, resolved, 0);           // a u64 per statistic
```

A kernel fills such a buffer as `draws: *mut []gpu.DrawArgs`; with
`gpu.DrawIndexedArgs` the draws are indexed. A page draws
`multi_draw_indirect`'s draws one by one; the count buffer and statistics
are wgpu-native's alone (`Device.has` says).

### A page's video and pictures

In a page (`gpu.has_external`), a picture the page has goes to the GPU
without the program decoding it. The page hands the program the
JavaScript object, through an `extern` of its own that returns a
`std.js.Object`:

```nox
extern "page" video: proc() -> std.js.Object;     // the page's <video>

// a frame of the video, read by a shader as `texture_external` (no copy)
frame := device.external_texture(.{ .source = video() });
group := device.bind_group(""&, pipeline.bind_group_layout(0), [gpu.BindGroupEntry.external(0, frame)]&);

// an image, canvas, ImageBitmap or video frame copied into a texture
device.queue.copy_external_image(.{ .source = picture, .flip_y = true }, .{ .texture = texture }, .{ .width = w, .height = h });
```

In WGSL, an external texture is `texture_external`, read with
`textureSampleBaseClampToEdge(t, sampler, uv)` or `textureLoad(t, xy)`;
a layout made by hand names it `.external_texture`. Import it again each
frame. From a video element, it holds only until the page's current task
ends, which is when the program waits or a frame is drawn. From a
VideoFrame, it holds until that frame is closed. Not every browser has
external textures (Firefox 162 doesn't): `device.has_external_texture()`
says, and `copy_external_image` puts a frame into a texture there (in
Firefox through a canvas, since it doesn't take a video as it is). It
needs a texture with `.copy_dst` and `.render_attachment`, in a format of
8, 16 or 32-bit unorm or float channels.

The desktop has neither, because it has no page. A desktop program
decodes its pictures itself (`media.image`) and uploads the texels
(`device.texture_with`).

### Binding arrays, f64 and 64-bit ints

On the desktop a binding can hold an array of textures, buffers or samplers
(`binding_array<texture_2d<f32>, 64>` in WGSL): give its `LayoutEntry` a
`.count`, and its `BindGroupEntry` the list (`BindGroupEntry.views`,
`.buffers`, `.samplers`; buffers are bound whole).

```nox
layout := device.bind_group_layout("materials"&, [
    gpu.LayoutEntry{ .binding = 0, .visibility = .{ .fragment = true }, .resource = .{ .texture = .{ } }, .count = 64 },
]&);
group := device.bind_group("materials"&, layout, [gpu.BindGroupEntry.views(0, views&[..])]&);
```

The GPU needs `.texture_binding_array` (or `.buffer_binding_array`;
`.storage_resource_binding_array` too for storage ones) and
`.sampled_texture_and_storage_buffer_array_non_uniform_indexing` to pick
a slot per pixel or invocation. `device.limits()` has how many slots a
shader can see (`max_binding_array_elements_per_shader_stage`). `.partially_bound_binding_array` lets a
group leave slots no shader reads unset.

`.shader_f64` and `.shader_int64` give WGSL `f64`, `i64` and `u64`
(arithmetic, not 64-bit atomics: wgpu-native v29 has no
`atomicMin/Max` on them). Pages have none of these: browsers' WebGPU has
no binding arrays or 64-bit types yet.

### Checking WGSL before running

```sh
nox run tools/wgsl_check.nox -- shaders/common.wgsl+shaders/lighting.wgsl shaders/gen.wgsl
```

Each argument is a module (`+` joins files, as `shader_parts`). Errors
name their file and line; the exit code is 1 when there are any, so a
build script or CI can stop on them.

### GPU timers

```nox
timer := gpu.Timer.new(device)? orelse ...;    // null where the GPU can't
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
`timer.flush(s)` waits for all of them, the last frame's too, for a tool or
a test that stops.

There is room for three frames under way and 32 passes in each, where a
frame is what one `resolve` and `collect` take. A program that sends its
frame in several submissions, each resolved and collected, needs more:
`gpu.Timer.new(device, .{ .frames = 8, .spans = 64 })`. A pass that finds
no room runs untimed (`span` gives null). `timer&.missed()` counts them
since `reset()`; when it isn't 0, the means don't add up to the whole
frame.

The times are in milliseconds on every card. A program that reads a query
set by itself multiplies by `device.queue.timestamp_period()`, the
nanoseconds of one step: 1 on a GeForce and in a page, 10 on a Radeon.

`gpu.Timer.new` gives null where the GPU can't time passes
(`device.has(.timestamp_query)`).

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

On Windows, Nox puts `wgpu_native.dll` beside the program it builds, where
the program finds it: give the two to others together.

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

## Speed

A kernel in Nox takes as long as the same one written in WGSL by hand, and
gives the same results (`tools/kernel_time.nox`, `-O fast`): between 0.99
and 1.07 times as long on an RTX 4070 SUPER, with Vulkan and Direct3D 12.
Without a graphics card (lavapipe, on four cores at 2.1 GHz):

| Kernel | WGSL by hand | Nox |
|---|---|---|
| `attract`: 16,384 bodies, each pulled by all | 175 ms | 175 ms |
| `blur`: 7 x 7 averages of 1,024 x 1,024 numbers | 7.4 ms | 7.4 ms |
| `soften`: the same of a texture | 54 ms | 54 ms |
| `scan`: running sums in workgroup memory | 45 ms | 29 ms |

(Lavapipe makes less of the loop of `scan` in WGSL; a real card does not
care.) A debug or safe build's checks cost most where a kernel does little
but index: 1.3 to 4 times as long.

On the desktop, gpu's calls cost what the C calls of wgpu-native cost that
they stand for (`tools/call_time.nox`, `-O fast`):

| Call | From C | gpu |
|---|---|---|
| a draw, with its bind groups | 81 ns | 79 ns |
| 16 bytes written to a buffer | 796 ns | 790 ns |
| a bind group made and dropped | 3.9 µs | 4.0 µs |
| a buffer of 256 bytes made and dropped | 605 ns | 610 ns |

## Tests

| Test | What |
|---|---|
| `tests/compute.nox` | a compute shader, a buffer read back |
| `tests/buffers.nox` | typed buffers: places and counts in items, ranges in a kernel, one buffer seen as another type, copies between two, items smaller than 4 bytes |
| `tests/readme.nox` | the program of Getting started, taken from this page, built and run as a program of yours (it runs `nox`) |
| `tests/open.nox` | a device in one call, and kernels run by themselves over a list, a box and a picture |
| `tests/told.nox` | checks that fail in a kernel and a vertex shader, told of without being asked about (desktop) |
| `tests/everyday.nox` | the programs of `docs/everyday.md`, built and run as a program of yours (it runs `nox`; without a screen those with a window are only built) |
| `tests/leaks.nox` | everything made and dropped over and over: wgpu holds as many objects after as before; the same with room for no block of the program's memory, for one, for two, until there is enough (desktop) |
| `tests/refused.nox` | programs that must not compile, one for each way to mix up what buffers hold (`tests/refused/`), and what the compiler says of them (it runs `nox`) |
| `tests/kernels.nox` | kernels in Nox that do on the GPU what the same procedures do on the CPU (integers, structs, unions, optionals, slices, floats, vectors, matrices, `try`, `defer`, labels), workgroup memory, atomics, and each kind of failed check reported |
| `tests/kernel_cases.nox` | what goes wrong easily between Nox and WGSL, each on the GPU and on the CPU (`tests/kernels/`): the order things are worked out in, std.math, memory of an invocation and of a workgroup, uniform buffers, pointers in structs, WGSL of the program's own |
| `tests/kernel_textures.nox` | each kind of texture read, sampled and written by kernels in Nox (mipmaps, arrays, cubes, 3D, depth, multisampled, storage formats), reads outside them, and the checks reported |
| `tests/subgroups.nox` | what a kernel's subgroups and a triangle's pixels share (sums, bits, votes, shuffles, quads), against the same worked out on the CPU |
| `tests/features.nox` | a device with all of its GPU's features and limits, and a plain one, running one program: each kernel and fragment shader, or the other in its place; what is said when something is missing; no memory left behind |
| `tests/shaders.nox` | vertex and fragment shaders in Nox: every kind of value from vertex buffers and on to the pixel, textures sampled without a level and in a vertex shader, two colors and a depth as results, discarded pixels, front and back, samples, a render bundle, and the checks of both reported |
| `tests/render.nox` | a textured quad and a blended triangle with a depth buffer, the picture read back and checked |
| `tests/timer.nox` | two timed compute passes over ten frames |
| `tests/screen.nox` | `gpu.Screen` in a hidden window or a page's canvas: depth, samples, two passes, 16-bit floats and HDR, other sizes, a minimized window, a lost device and another screen after it (skipped where no window can be made) |
| `tests/window.nox` | a hidden window or a page's canvas: frames in every present mode, alpha mode and format that it has, and in the nearest where it hasn't; HDR; what it can't do is an error; the colours of `Display` on the GPU against the processor's; `-- vulkan`, `-- gl` or another (skipped where no window can be made) |
| `tests/pipelines.nox` | pipelines made in the background: eight at once, one polled, one abandoned, sixty pipelines and kernels for a few threads, a render pipeline, one that fails; `-- --backend NAME` |
| `tests/layout.nox` | struct layouts checked against `tests/layout.wgsl`: at compile time where they agree, and each kind of difference found at run time |
| `tests/slow_frame.nox` | a frame that keeps the GPU busy for 1.5 s, drawn in a hidden window: the frames after it come too, at worst as `.timeout`; `-- --backend NAME` (skipped where no window can be made) |
| `tests/reload.nox` | a watched shader file changed, broken and fixed while the program runs |
| `tests/newer.nox` | a compatibility-mode adapter, WGSL extensions, immediates set per dispatch, a swizzled view, a 5x5 BC1 texture, a transient depth attachment (each where the engine has it) |
| `tests/upload.nox` | a buffer made with 6 bytes, a two-layer texture made with its texels, its mipmaps drawn and the smallest level checked, a texture of another width read back as it was, texel blocks |
| `tests/frame.nox` | what an encoder uploads: a kernel run five times with numbers of its own, 64 tiles drawn from an upload each, writes in their turn, two encoders at once, 600 frames in the same memory, a range used too late |
| `tests/bundles.nox` | a bundle played in a pass, two indirect draws in one call, a count read by the GPU, pipeline statistics of a dispatch (each where the engine has it) |
| `tests/arrays.nox` | four textures in one binding array, each read by another invocation; two storage buffers in one; i64 and f64 sums (each where the adapter has them) |
| `tests/external.nox` | a page's canvas (as it is and flipped) and a VideoFrame of it copied into a texture, and the frame read as an external texture by a shader in WGSL, a kernel in Nox and a fragment shader in Nox that draws it (a browser only: it needs the page's pictures from `tests/page/browser.mjs`) |
| `tests/threads.nox` | four threads on one device, each with its own buffers, commands and read-backs through a shared pipeline, and its own error scopes (one thread's errors never land in another's); devices made and dropped on two threads at once; `-- ROUNDS` |
| `tests/errors.nox` | a shader of two parts whose error names its part and line, error scopes (caught, nested, nothing), a device whose allocator has no more, debug groups, adapter info, the report, a device destroyed and reported lost |

Desktop: `nox run tests/X.nox` in gpu's folder. Without a GPU, Mesa's lavapipe
(`VK_ICD_FILENAMES=.../lvp_icd.json`) runs them on the processor.

Page: build each with its glue beside it,
`nox build --target wasm32-freestanding tests/X.nox -o tests/X.wasm --js tests/X.js`,
then

```sh
deno run --unstable-webgpu -A tests/page/run.mjs NOX/lib/js/nox.js tests/compute.wasm
node tests/page/browser.mjs chrome NOX/lib/js/nox.js tests/*.wasm     # or firefox, safari: through its WebDriver
node tests/page/example.mjs NOX/lib/js/nox.js MEDIA        # examples/web, after building window.wasm (Chrome, through Playwright); MEDIA: a clone of media
```

## Layout

- `gpu.nox`: the API.
- `backends/native.nox`: the desktop, through wgpu-native's C header (`webgpu/wgpu.h`).
- `backends/web.nox`: a page; descriptors go to `js/gpu.js` as WebGPU's own
  dictionaries (structs with its names, which the glue makes objects),
  commands one function each.
- `backends/screens.nox`: how bright a window's screen goes, as Windows and macOS say it.
- `js/gpu.js`: the page's half (the functions of the module `"gpu"`).
- `kernel.nox`: kernels written in Nox: their pipelines and bind groups, and what their checks report.
- `drawing.nox`: vertex and fragment shaders written in Nox: a pipeline of the two, their groups and vertex buffers.
- `build.nox`: wgpu-native, a release for each desktop system.
- `screen.nox`: a window with its device, depth and samples, frame by frame.
- `examples/`: see [Examples](#examples); their `build.nox` names gpu, media and codec as yours would.
- `docs/everyday.md`: a whole program for each common job.
- `docs/design.md`: what was chosen and why, and the tests that show it.
- `layout.nox`, `upload.nox`, `readback.nox`: struct layout checks; buffers and textures made with their data, the memory behind `encoder.upload`, mipmaps; textures read back.
- `memory.nox`: what gpu keeps in the program's memory, and what it does when there is no more.
- `tools/shader_time.nox`: how long shaders take to become pipelines.
- `tools/wgsl_check.nox`: WGSL checked ahead, errors at their file and line.
- `tools/kernel_time.nox`: four kernels in Nox timed beside the same in WGSL by hand.
- `tools/call_time.nox`: gpu's calls timed beside the C calls of wgpu-native that they stand for.
- `tools/upload_time.nox`: five ways to give 5,000 draws data of their own, timed.

## Limits

More than this at once stops the program with a message:

| What | At most |
|---|---|
| Devices | 32 |
| Answers of the GPU waited for (`map_start`, `done_start`, pipelines made in the background) | 256 |
| Error scopes open on one thread (desktop) | 64 |
| Bindings in a group, and in its layout (desktop) | 64 |
| Constants of a shader (desktop) | 32 |
| Vertex buffers, and values in each (desktop) | 8 and 16 |
| Colour targets, groups in a pipeline's layout, `view_formats` (desktop) | 8 |
| Files in a `ShaderWatch` | 32 |

WebGPU's own limits are in `device.limits()`. A mistake in a call (a
buffer without a usage it needs, a size too large) doesn't stop the
program: it is printed, counted in `device.errors()`, and can be caught
(`push_error_scope`). One does, on the desktop: submitting commands that
use a buffer or texture after its `destroy()`.

## Not yet

- How bright an HDR screen goes on Linux, and whether it is switched to HDR.
  Wayland's colour management protocol says both, and gpu doesn't ask it:
  `OutputOptions.headroom` is what is taken.
- A cache of compiled pipelines kept between runs. wgpu-native's C API
  has none, and wgpu's own is Vulkan only (empty on Direct3D 12). The
  driver's cache keeps them on Vulkan (a warm start of Roamstead's 21
  pipelines: about 0.1 s on an RTX 4070 SUPER); Direct3D 12 compiles
  again at every start. See docs/pipeline-cache/ for the route.
- Ray queries: wgpu-native v29 has the feature, but no calls to build the
  acceleration structures they search.
- 64-bit atomic min and max (not in wgpu-native v29).
- wgpu-native starts workgroup memory (`var<workgroup>` in WGSL) with
  whatever was there, where WebGPU says zeros and a page gives zeros.
  Clear it yourself in a WGSL shader; a kernel in Nox does.
- In WGSL on Vulkan, `a % b` of a negative `i32` is up to the driver
  (naga makes it `OpSRem`, which Vulkan leaves open there): NVIDIA's gives
  the remainder of the bits as a `u32`. Write `a - a / b * b`; a kernel in
  Nox does.
- Direct3D 12 without `dxcompiler.dll` compiles with FXC, which refuses
  some WGSL in loops: a write by a computed index to an item of a vector,
  or of an array in a struct (write the whole vector, or a copy of the
  array), and a `switch` on a variable that its cases set, as in a state
  machine (write `switch state | 0u`). A kernel in Nox does so.
- Chrome takes a constant `-0.0` in a shader for `0.0` (WGSL allows that).
