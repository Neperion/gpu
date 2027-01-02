# Changelog

gpu has no numbered versions yet: they start with Nox's first release.
Until then a program names a commit (`nox fetch --save gpu URL`), any of
which may break code. What does is marked **breaking** here.

## Unreleased

- **`gpu.Screen`**: a window to draw in with its device, depth texture and
  samples, which follows the window's size, passes over hidden windows and
  says when the device is lost. It takes the place of about 100 lines in
  every program with a window.
- **`gpu.Device.open(s)` and `kernel.run((buffers,), count)`**: a device in
  one call, and a kernel over `count` items in another (`width, height` for
  a picture). The first program of the README is half as long.
- **Mistakes in kernels and shaders are told of by themselves**: a check that
  fails in a debug or safe build is printed with its line at the next
  `device.read`, `read_texture` or frame of a `gpu.Screen`. Before, only a
  program that asked `device.kernel_fault` heard of it.
- [Everyday tasks](docs/everyday.md): thirteen programs to copy, built and run
  by the tests.
- **A computer without a graphics card, or without a driver for it, is an
  error**: on Linux, asking for a window's surface there ended the program.
  In a page without WebGPU, the canvas stays free, so that the program can
  draw in it another way.
- `timer.flush` alone is enough: without a `collect` before it, it gave no
  times.
- `device.read_texture(s, texture, out)` reads a texture back in one call.
- Three more examples: a lit scene, particles moved by a kernel, a filter
  over a photo. `examples/window.nox` has its shaders in Nox now.
- The README has timings: kernels in Nox against WGSL by hand, gpu's calls
  against those of wgpu-native from C.
- In a page, a shader's messages that never come, because the page closes,
  are no error of the page any more.
- **Typed buffers** (breaking): `gpu.Buffer(T)` knows what it holds, and
  every place and count is in items. `docs/design.md` says why, the
  README's "Buffers" how.
- **Data for one frame**: `encoder.upload(items)` gives the encoder's
  commands items to read, without a buffer to make or drop, and
  `encoder.write` and `encoder.write_texture` change a buffer or a texture
  in their turn among them. The README's "Data for one frame" has them.
- **A device has all of its GPU's features and limits**, without being
  asked. `DeviceOptions.features` and `.limits` say only what the program
  can't do without, and a line says what is missing when there is no
  device; `.plain = true` gives one with nothing extra.
- **A second kernel for the GPUs that can't run the first**:
  `device.kernel(sums_by_subgroups, sums_plain)`, the same for
  `kernel_start`, and a second fragment shader for `drawing` and
  `drawing_start`. `device.can_run` and `device.can_draw` say which. The
  README's "What only some GPUs have" tells more.
- **A window takes the nearest it can**: `configure` asked for a present mode
  or a transparency that the window hasn't got ended the program, as did a
  size of 0. Now the first two are wishes (`surface.present_mode` and
  `surface.alpha_mode` say what comes of them), a window of no size gives
  `.occluded`, and a format it can't show is an error like others.
  `surface.can_show` says which formats it can.
- **HDR windows**: `surface.output(device, .{ .hdr = true })` gives the format
  for colours brighter than white where the screen has them, and
  `gpu.Display`, with which one shader writes the right colours in every
  window. In a `gpu.Screen` it is the option `.output = .{ .hdr = true }`,
  and `screen.display` is the buffer to bind, which follows the window to
  other screens. The README's "Windows" has them.
- On a Mac, a window's colours are sRGB's. They were the screen's own, too
  strong on nearly every one.
- `DeviceOptions.allocator` is where gpu takes the memory that it keeps for
  a device: uploads, shaders' names and errors, a `Timer`'s times. When it
  has no more, the device has an `.out_of_memory` error and the frame goes
  on with the system's memory: the program stopped before. `gpu.Error` has
  `.out_of_memory` for the calls that give a `Result`.
- `set_vertex_buffer`, `set_index_buffer`, `draw_indirect` and
  `BindGroupEntry.buffer` take a range of a buffer too.
- `backends/` holds the desktop's and the page's halves (`native.nox` and
  `web.nox` before). Programs import `gpu`, or `gpu/upload.nox` and the
  other files beside `gpu.nox`, and none in a folder.
- `gpu.SurfaceError` has `describe`, as `gpu.Error` does.
- `queue.submit` takes any number of command buffers on the desktop (more
  than 16 stopped the program), and `pass.execute_bundles` any number of
  bundles (64).
- Every public name has a comment, so an editor can say what it is.
- The tests run on Windows for each change too (Direct3D 12), and one
  checks that nothing gpu makes is left behind.
- The README starts with a whole program, which the tests build and run,
  and lists gpu's limits.
- A name that people know from WebGPU, wgpu, OpenGL, Vulkan, Metal or CUDA is
  answered with how gpu does it: the error for `device.createBuffer(...)` says
  "it is `device.buffer(f32, .{ .len = 1000 })`" (`guesses.nox`, 450 words).
