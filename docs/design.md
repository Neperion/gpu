# Why gpu is the way it is

What was chosen, which mistakes of other libraries it avoids, and the test
that shows it. A change to one of these belongs in this page too.

## WebGPU's shape

The API is WebGPU's, written the Nox way. The other choices were Vulkan's
own (hundreds of lines for a triangle, and nothing in a page), OpenGL's (one
hidden state that any call may change, no compute on macOS) and one of our
own, which nobody would know. WebGPU is the one API that Direct3D 12,
Metal, Vulkan and browsers all run today, and it checks each call, so a
mistake is a message and not a black window.

## A buffer knows what it holds

`gpu.Buffer(Particle)`, with every place and count in items.

- **The mistake elsewhere**: in WebGPU, wgpu, Vulkan and Metal a buffer is
  bytes. A kernel's two buffers in the wrong order, an offset in items
  where bytes belong, a struct changed on one side only: each compiles,
  and most pass the API's checks too and give wrong numbers without a word. This
  library had it too until typed buffers: a kernel ran with its buffers
  swapped and `device.errors()` stayed 0.
- **Here**: `bind`, `use`, `write`, `read`, the copies, index buffers and
  indirect draws only take buffers of the right type, and the error says
  which argument is wrong. It costs nothing when the program runs: a
  buffer is still one handle.
- **The way out is written down**: `buffer.as(U)` sees the memory as
  another type, `buffer.any()` is the buffer without its type, for the few
  descriptors that count in bytes.
- **Shown by**: `tests/refused/`, one program for each mix-up, which must
  not compile; `tests/buffers.nox` for the arithmetic.

## Shaders in Nox, beside WGSL

`proc.kernel(64)(particles: *mut []Particle, time: *f32, id: gpu.Ids)`
runs on the GPU, and its parameters are its bindings.

- **The mistake elsewhere**: the layout of a struct is written twice, once
  in the program and once in the shader, with rules that differ
  (WGSL puts a `vec3f` at a multiple of 16 bytes), and binding numbers are kept in step
  by hand. Generated bindings (wgsl_to_wgpu, reflection at start-up) need
  a build step or find the mistake only when the program runs.
- **Here**: the kernel and the program share the struct, and `bind` takes
  the buffers in the order of the parameters, checked by the compiler. A
  shader in WGSL works as before, with `gpu.check_layout` to compare its
  structs while compiling.
- **Checks stay on** in debug and safe builds: an index out of bounds in a
  kernel is reported with its line. In WebGPU it quietly reads or writes
  something else inside the buffer, or nothing.
- **Shown by**: `tests/kernels.nox` and `tests/kernel_cases.nox` run the
  same procedures on the GPU and on the CPU and compare.

## Waiting is visible

What waits for the GPU takes a `std.Stream` (`adapter.device(s, ...)`,
`buffer.map(s, .read)`, `device.read(s, ...)`), and each has a form that
doesn't wait (`map_start`, `compute_pipeline_start`), polled by the frame.

- **The mistake elsewhere**: `glReadPixels` or a first use of a pipeline
  stops the frame for milliseconds, and nothing in the code says so.
- **Shown by**: `tests/slow_frame.nox` and `tests/pipelines.nox`.
