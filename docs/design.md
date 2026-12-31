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

## What a frame uploads lives as long as its commands

`encoder.upload(items)` gives a range of a buffer that the encoder's
commands can read, and nothing else has to be done about it.

- **The mistakes elsewhere**: WebGPU does a queue's writes before the
  commands submitted next, whatever the order in the program. Two draws
  that each write their place into one buffer are both drawn at the
  second, and no error says so; this project's own `ui` had that bug. A
  buffer and a bind group for each draw is right, and slow: PlayCanvas
  went from 57 to 48 ms a frame by doing without. So engines write
  themselves a ring of buffers, with a part for each frame under way and a
  fence to wait for, and a frame that uploads more than the ring holds
  either stops or overwrites what is still read. wgpu's `StagingBelt` and
  `write_buffer_with` move the bytes well, but leave it to the program to
  find a place for each piece.
- **Here**: the encoder owns the memory. A piece is a few additions and a
  copy; all pieces of an encoder go up in one write as it finishes; after
  `submit` the next encoder has the memory. The queue keeps writes and
  submits in order, so there is no ring, no fence and no number of frames
  to choose. Encoders on several threads share nothing while they record.
- **A late use is told of**: debug and safe builds destroy the memory at
  `submit` instead of using it again, so that the GPU's checks find a
  range kept for the next frame. A fast build would read that frame's data.
- **What it costs**: 0.3 ms of the processor for 5,000 draws with data of
  their own, against 41 ms with a buffer and a bind group each
  (`tools/upload_time.nox`).
- **Shown by**: `tests/frame.nox`, and `tests/threads.nox` for several
  threads.

## What only some GPUs have is there to use

A device has every feature and the highest limits of its GPU, and
`device.kernel(fast, plain)` takes the kernel that it can run.

- **The mistakes elsewhere**: a WebGPU or wgpu device has only what the
  program lists when it opens it, so subgroups or a workgroup of 1,024
  take a list of features, a set of limits and a test of the adapter
  before the first line that uses them, and most programs do without. This
  library was the same, and a kernel that needed something unlisted failed
  with an error that didn't name it. In a page, a feature asked for in vain
  was left out without a word. three.js and Bevy ask for all the features
  by themselves (Bevy for all the limits too), and leave the second shader,
  and choosing between the two, to the program.
- **Here**: nothing to list. The compiler's text of a kernel, its bindings
  and its workgroup say what it needs, so the library picks the one that
  runs, and names what is missing when there is no other. The two take the
  same bindings, checked by the compiler, so the program goes on the same
  way after either.
- **What it costs**: nothing we could measure (5,000 draws a frame take as
  long on a device made `.plain`). WebGPU's text warns that high limits may
  be slow; wgpu 29 only compares with them, but for one number that sizes a
  table of Direct3D 12's, which gpu leaves at its default.
- **What it risks**: a program that runs only on its author's GPU. So
  `.plain = true` makes a device with nothing extra, to try the program
  on, and `.features` and `.limits` say what it can't do without.
- **Shown by**: `tests/features.nox`, which runs one program on a full
  device and on a plain one; `tests/refused/other_kernel.nox`.

## A window does the nearest it can

`surface.configure` takes wishes: a window without `.mailbox` or without
transparency gets the nearest it has, and `surface.output(device, .{ .hdr =
true })` gives the format and the numbers for colours brighter than white, or
the ordinary ones.

- **The mistakes elsewhere**: what a window can do differs with the card, the
  driver and the desktop. In wgpu and in Vulkan a program reads lists of
  modes, formats and transparencies and picks from them itself; asking for one
  that isn't there is an error, and with wgpu-native, on which this library
  stands, the end of the program. This library had no list to read either: on
  Direct3D 12 `.fifo_relaxed` ended the program, on X11 and Windows
  `.premultiplied` did, and a window of no size everywhere. wgpu added two modes
  that choose by themselves (`AutoVsync`, `AutoNoVsync`) and left the others
  as they were, and so programs have a setting that works on their author's
  computer.
- **HDR elsewhere** is a format, and then the system's own business: 1.0 is
  white on a Mac, 80 candelas on Windows, where white is what the user set (an
  HDR game whose menus are grey beside every other window has missed that);
  numbers are amounts of light on the desktop and sRGB's in a page; and that a
  window takes the format doesn't mean that its screen is an HDR one: Direct3D
  12 always lists it, and OpenGL does and cuts the colours off.
- **Here**: one question gives all of it, and the answer goes as it is into
  the shader, whose last line, `display.color(light)`, is the same for an HDR
  window and any other. What the system doesn't tell (how bright the screen
  goes, on Linux and in a page) is an option with a default, not a guess that
  one can't see.
- **A wish or a demand**: `present` and `alpha` are wishes, since the program
  goes on the same way with the nearest. `format` is a demand: the pipelines
  are made for it. Of the nearest ones, `.mailbox` gives `.fifo` and not
  `.immediate`: it promises whole pictures.
- **Also**: on a Mac the window's colours are said to be sRGB's. wgpu 29 says
  nothing, and then macOS takes them for the screen's own, which makes every
  strong colour too strong.
- **What it costs**: a question to the driver at each `configure`, 0.15 ms of
  its 0.6 on Mesa. Nothing for each frame.
- **Not tried**: a screen in HDR on Windows or a Mac. What the systems answer
  for one is worked out from made-up answers (`tests/window.nox`), and Chrome
  was told to take its screen for one.
- **Shown by**: `tests/window.nox`, which runs hidden on Vulkan, OpenGL,
  Direct3D 12 and Metal, and in a page.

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

## Running out of memory is an error like the others

`encoder.upload`, `device.shader` and `device.bind_group` keep something in
the program's memory, and none of them gives a `Result`.

- **The mistake elsewhere**: wgpu [stops the
  program](https://doc.rust-lang.org/std/alloc/fn.handle_alloc_error.html), as
  Rust does by default. gpu did too, with a message. A program that gives
  its renderer a budget wants to know, not to end.
- **Why not a `Result`**: WebGPU already has a place for errors of calls that
  only describe work: the device, whose scopes catch them. The GPU's own
  memory runs out that way. A second way for the program's would put a `try`
  before every draw.
- **Here**: the block comes from the system instead of the program's
  allocator, so what the call promised holds and the frame is right, and the
  device has an `.out_of_memory` error. Where there is a `Result` (opening a
  device, a shader's messages), it says so. When the system has no memory
  either, the program stops: wgpu and the browser do so by then.
- **What it costs**: a few short locks for each block. A frame that is like
  the one before takes none.
- **Shown by**: `tests/leaks.nox`, which makes and uses everything with room for
  no block, for one, for two, until there is enough: the same results each
  time, and nothing left behind.

## A window's frame is written once

`gpu.Screen` holds what a program with a window needs around its drawing:
surface, device, depth texture, samples, and what to do when there is no
picture this frame.

- **The mistake elsewhere**: WebGPU, wgpu and Vulkan leave it to each
  program, so each copies the same 100 lines from a tutorial, most often
  without the parts that only show on another computer: a depth texture
  that keeps the old size after a resize, a loop that spins while the
  window is minimized, a frame passed over on macOS because the window is
  covered, a lost device that nothing notices. The other way, a framework
  that owns the window and the main loop (sokol_app, macroquad), ties the
  drawing to its windows.
- **Here**: `Screen` takes any library's `std.WindowHandle` and the size
  the window has now, and the program keeps its own loop. A frame is null
  when there is nothing to draw in, and an error only when the device is
  gone. Nothing is hidden: `render_pass` and `show` are calls the program
  makes, and every part (`device`, `surface`, `encoder`, `view`) is there
  for a program that needs more.
- **The format stays** what it was when the window opened, though a window
  can be dragged from an HDR screen to an ordinary one: a format that changes
  makes every pipeline of the program unusable, and a program finds that out
  on somebody's desk with two screens. 16-bit floats show the right colours
  on both, so only the numbers in `screen.display` follow the window, and
  the program has nothing to do. The price: a window that opened on the
  ordinary screen has no colours brighter than white on the other one until
  its `Screen` is opened again.
- `render_pass` takes its colour in sRGB's numbers whatever the window
  takes, as every colour picker gives them.
- `screen&.drawing` fills in the window's format, samples and depth, since
  a pipeline that differs from its pass in one of them is WebGPU's most
  common error.
- **Shown by**: `tests/screen.nox`, which reads the pictures back, and the
  examples.
