# Everyday tasks with the graphics card

What programs do with a GPU, each as a whole program to copy: build it with
`nox run`, once `nox fetch --save gpu` has put gpu into your `build.nox`
([Getting started](../README.md#getting-started)). The tests build and run
every one of them. Those with a window need
[media](https://github.com/Neperion/media) too, those with picture files
[codec](https://github.com/Neperion/codec), fetched the same way.

Four things come back in all of them:

- **What runs where.** A `proc.kernel`, `proc.vertex` or `proc.fragment`
  runs on the GPU, many times at once; its `id` or `ids` says which time it
  is. All else is an ordinary program. What both need goes through buffers
  and textures.
- **Sizes.** `proc.kernel(64)` works in groups of 64, so the last group may
  go past the end: `list[id.global.x] orelse return` stops there.
- **Mistakes.** A debug or safe build checks indexes and overflow on the GPU
  too, and says the first check that failed, with its line, when the program
  reads something back or shows frames. The picture is wrong or empty? Read
  what the program printed.
- **`Vec(2, f32).splat(x)`** is a vector whose items are all `x`: `*` and
  `+` take two of the same type.

## Numbers

### The same formula for many numbers

A million places, and how far each is from here. `here` is what a kernel is
told besides its list: a struct in a buffer of its own.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
math := std.math;

COUNT := 1_000_000;

Place := struct { at: Vec(2, f32), distance: f32 = 0 };
Here := struct { at: Vec(2, f32), scale: f32 };

// Runs on the GPU, once for each place.
measure := proc.kernel(64)(places: *mut []Place, here: *Here, id: gpu.Ids) {
    p := places[id.global.x] orelse return;             // (past the last one)
    away := (p*.at - here*.at) * Vec(2, f32).splat(here*.scale);
    p*.distance = math.sqrt(away.x * away.x + away.y * away.y);
};

Wrong := union { gpu: gpu.Error, memory: std.mem.AllocError };

main := proc() -> Result(Wrong) {
    a := std.heap.allocator;
    places := try a.alloc(Place, COUNT);
    defer a.free(places);
    numbers := std.random.Xoshiro256.new(1);
    random := numbers mut&.random();
    for p: in places { p* = .{ .at = [random.float(f32), random.float(f32)] } }

    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    defer device.drop();
    list := device.buffer_with("places"&, .{ .storage = true, .copy_src = true }, places);
    defer list.drop();
    here := device.buffer_with("here"&, .{ .storage = true }, [Here{ .at = [0.5, 0.5], .scale = 100 }]&);
    defer here.drop();
    measurer := device.kernel(measure);
    defer measurer.drop();

    measurer.run((list, here), COUNT);
    try device.read(s, list, 0, places);                // waits for it
    nearest := places[0];
    for p: in places {
        if p*.distance < nearest*.distance { nearest = p }
    }
    println(f"the nearest is {nearest*.distance#.3} km away, at {nearest*.at.x#.3}, {nearest*.at.y#.3}");
    return .ok;
};
```

Sending the numbers there and back takes time too, so it pays for many items,
or for much to work out for each.

### The sum, the smallest, the largest

A kernel can't add everything into one variable, since its invocations run
at the same time. Each makes one part of 64 instead, and the parts are
folded again until one is left.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
math := std.math;

COUNT := 1_000_000;

// What is known of some of the numbers.
Part := struct { low: f32, high: f32, sum: f32 };

// Each invocation makes one part of 64.
fold := proc.kernel(64)(parts: *[]Part, out: *mut []Part, id: gpu.Ids) {
    first := id.global.x * 64;
    part := (parts[first] orelse return)*;              // (past the last one)
    for i: u32 in first + 1..math.min(first + 64, u32.from(parts.len)) {
        p := parts[i];
        part.low = math.min(part.low, p*.low);
        part.high = math.max(part.high, p*.high);
        part.sum += p*.sum;
    }
    out[id.global.x]* = part;
};

Wrong := union { gpu: gpu.Error, memory: std.mem.AllocError };

main := proc() -> Result(Wrong) {
    a := std.heap.allocator;
    start := try a.alloc(Part, COUNT);
    defer a.free(start);
    for p: in start, i: usize in 0.. {
        x := math.sin(f32.from(i) * 0.001);
        p* = .{ .low = x, .high = x, .sum = x };
    }

    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    defer device.drop();
    from := device.buffer_with("parts"&, .{ .storage = true, .copy_src = true }, start);
    defer from.drop();
    to := device.buffer(Part, .{ .len = COUNT / 64 + 1 });
    defer to.drop();
    folder := device.kernel(fold);
    defer folder.drop();

    // a million, 15,625, 245, 4, 1
    left: usize = COUNT;
    parts := from;
    out := to;
    while left > 1 {
        next := (left + 63) / 64;
        folder.run((parts.range(0, left), out), next);
        (parts, out) = (out, parts);
        left = next;
    }
    all: [1]Part = undefined;
    try device.read(s, parts, 0, all mut&);
    println(f"from {all[0].low#.3} to {all[0].high#.3}, {all[0].sum / COUNT#.6} on average");
    return .ok;
};
```

Keep what the GPU works out on the GPU: here the million numbers go there
once, and only the last part comes back.

### A simulation, step by step

Conway's Game of Life: each step reads one buffer and writes the other, so
that no cell sees a neighbour that is already a step ahead. All steps go to
the GPU at once.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");

WIDTH := 72;
HEIGHT := 24;
STEPS := 200;

// The next generation: a cell lives with three neighbours, or with two if
// it lived before. The world's edges meet.
live := proc.kernel(8, 8)(world: *[]u32, next: *mut []u32, id: gpu.Ids) {
    x := id.global.x;
    y := id.global.y;
    if x >= WIDTH or y >= HEIGHT { return }
    around: u32 = 0;
    for down: u32 in [HEIGHT - 1, 0, 1] {
        for right: u32 in [WIDTH - 1, 0, 1] {
            around += world[(x + right) % WIDTH + (y + down) % HEIGHT * WIDTH]*;
        }
    }
    cell := world[x + y * WIDTH]*;                      // (it counted itself)
    next[x + y * WIDTH]* = 1 if around == 3 or (around == 4 and cell == 1) else 0;
};

main := proc() -> Result(gpu.Error) {
    start: [WIDTH * HEIGHT]u32 = undefined;
    numbers := std.random.Xoshiro256.new(5);
    random := numbers mut&.random();
    for cell: in start mut& { cell* = 1 if random.float(f32) < 0.3 else 0 }

    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    defer device.drop();
    even := device.buffer_with("even"&, .{ .storage = true, .copy_src = true }, start&);
    defer even.drop();
    odd := device.buffer(u32, .{ .len = start.len });
    defer odd.drop();
    liver := device.kernel(live);
    defer liver.drop();
    there := liver.bind((even, odd));
    defer there.drop();
    back := liver.bind((odd, even));
    defer back.drop();

    // all steps in one go: each sees what the one before wrote
    encoder := device.encoder();
    pass := encoder.compute_pass();
    for step: usize in 0..STEPS {
        pass.run(liver, there if step % 2 == 0 else back, liver.groups(WIDTH), HEIGHT / 8);
    }
    pass.end();
    device.queue.submit([encoder.finish()]&);

    world: [WIDTH * HEIGHT]u32 = undefined;
    try device.read(s, even if STEPS % 2 == 0 else odd, 0, world mut&);
    for y: usize in 0..HEIGHT {
        for x: usize in 0..WIDTH { print("#"& if world[x + y * WIDTH] == 1 else "."&) }
        println("");
    }
    return .ok;
};
```

### Without a graphics card

A kernel calls ordinary procedures, and the program can call the same ones:
where there is no GPU, a loop does the work.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
math := std.math;

COUNT := 100_000;

// How much of a loan is left after `months`, by paying back `rate` a month:
// an ordinary procedure, which the kernel calls too.
left := proc(loan: f32, rate: f32, months: u32) -> f32 {
    rest := loan;
    for _ in 0..months { rest = math.max(rest * 1.003 - rate, 0) }
    return rest;
};

work := proc.kernel(64)(loans: *[]f32, out: *mut []f32, id: gpu.Ids) {
    loan := loans[id.global.x] orelse return;
    out[id.global.x]* = left(loan*, 900, 240);
};

on_gpu := proc(loans: *[]f32, out: *mut []f32) -> Result(gpu.Error) {
    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    defer device.drop();
    from := device.buffer_with("loans"&, .{ .storage = true }, loans);
    defer from.drop();
    to := device.buffer(f32, .{ .len = loans.len });
    defer to.drop();
    worker := device.kernel(work);
    defer worker.drop();
    worker.run((from, to), loans.len);
    return device.read(s, to, 0, out);
};

main := proc() {
    static loans: [COUNT]f32 = undefined;
    static out: [COUNT]f32 = undefined;
    for loan: in loans mut&, i: usize in 0.. { loan* = f32.from(i) * 5 }

    switch on_gpu(loans&, out mut&) {
        .ok do { println("on the graphics card") }
        .err => why: do {
            println(f"on the processor: {why.describe()}");
            for loan: in loans&, rest: in out mut& { rest* = left(loan*, 900, 240) }
        }
    }
    println(f"of 200,000, {out[40_000]#.0} are left after 20 years");
};
```

### Test a kernel

`nox test` runs it. A machine without a GPU skips it; on Linux, Mesa's
lavapipe (`mesa-vulkan-drivers`) is one made of software, good enough for
tests.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
testing := std.testing;

double := proc.kernel(64)(numbers: *mut []u32, id: gpu.Ids) {
    n := numbers[id.global.x] orelse return;
    n* *= 2;
};

test_double := proc() -> Result(Error) {
    s := std.Stream.blocking();
    device := gpu.Device.open(s).ok orelse return testing.skip("no graphics card"&);
    defer device.drop();
    numbers := device.buffer_with("numbers"&, .{ .storage = true, .copy_src = true }, [u32.from(3), 5, 7]&);
    defer numbers.drop();
    doubler := device.kernel(double);
    defer doubler.drop();
    doubler.run((numbers,), 3);

    got: [3]u32 = undefined;
    try testing.expect(device.read(s, numbers, 0, got mut&) == .ok);
    try testing.expect(got == [6, 10, 14]);
    // a debug or safe build checks indexes and overflow on the GPU too
    try testing.expect(device.kernel_fault(s).ok == null);
    return testing.expect(device.errors() == 0);
};
```

### Which card it is, and how long it takes

The card's own clock, which counts neither the way there nor the way back.
To ask the card something before opening it, take the three steps of
`Device.open` one by one.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");

COUNT := 1 << 20;

mix := proc.kernel(64)(numbers: *mut []u32, id: gpu.Ids) {
    n := numbers[id.global.x] orelse return;
    for _ in 0..100 { n* = u32.wrapping.mul(n* ^ (n* >> 13), 0x5bd1e995) }
};

main := proc() -> Result(gpu.Error) {
    s := std.Stream.blocking();
    instance := gpu.Instance.new();
    defer instance.drop();
    adapter := try instance.adapter(s, .{ .power = .high_performance });
    defer adapter.drop();
    names: [256]u8 = undefined;
    card := adapter.info(names mut&);
    most := adapter.limits();
    println(f"{card.device} ({card.kind.tag_name()}, through {card.backend.tag_name()})");
    println(f"buffers up to {most.max_buffer_size >> 20} MiB, pictures up to {most.max_texture_dimension_2d} pixels wide");
    if !adapter.has(.timestamp_query) {
        println("it has no clock");
        return .ok;
    }

    device := try adapter.device(s, .{ });     // with all that the card can do
    defer device.drop();
    timer := gpu.Timer.new(device)? orelse return .no_device;
    defer timer mut&.drop();
    numbers := device.buffer(u32, .{ .len = COUNT });
    defer numbers.drop();
    mixer := device.kernel(mix);
    defer mixer.drop();
    group := mixer.bind((numbers,));
    defer group.drop();
    for _ in 0..10 {
        encoder := device.encoder();
        pass := encoder.compute_pass(.{ .timestamps = timer mut&.span("mix"&) });
        pass.run(mixer, group, mixer.groups(COUNT));
        pass.end();
        timer mut&.resolve(encoder);
        device.queue.submit([encoder.finish()]&);
        try timer mut&.flush(s);
    }
    if timer&.mean("mix"&)? => ms: { println(f"a million numbers, 100 times each: {ms#.2} ms") }
    return .ok;
};
```

## Pictures

### Change every pixel of a photo

From file to file, without a window. A kernel over a picture runs in groups
of 8 by 8 pixels.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
image := import("codec/image.nox");
math := std.math;

// Once for each pixel, on the GPU: grey as the eye sees it, with more
// contrast.
grey := proc.kernel(8, 8)(photo: *gpu.Texture2d(f32), out: *mut gpu.StorageTexture2d(.rgba8unorm), id: gpu.Ids) {
    at: Vec(2, u32) = [id.global.x, id.global.y];
    c := photo.load(at)? orelse return;                 // (past the edge)
    light := c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722;
    light = math.clamp((light - 0.5) * 1.4 + 0.5, 0, 1);
    out.store(at, [light, light, light, c.w]);
};

Wrong := union { file: std.Error, picture: image.ImageError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    a := std.heap.allocator;
    s := std.Stream.blocking();
    bytes := try std.fs.read_file(s, a, "photo.jpg"&);
    defer a.free(bytes);
    photo := try image.decode(a, bytes);
    defer photo mut&.drop(a);

    device := try gpu.Device.open(s);
    defer device.drop();
    size := gpu.Extent3D{ .width = photo.width, .height = photo.height };
    from := device.texture_with(.{ .size = size, .format = .rgba8unorm, .usage = .{ .texture_binding = true } }, std.mem.bytes_of(photo.pixels));
    defer from.drop();
    to := device.texture(.{ .size = size, .format = .rgba8unorm, .usage = .{ .storage_binding = true, .copy_src = true } });
    defer to.drop();
    device.kernel(grey).run((from.view(), to.view()), photo.width, photo.height);
    try device.read_texture(s, to, photo.pixels);

    png := try image.png.encode(a, photo&);
    defer a.free(png);
    try std.fs.write_file(s, "grey.png"&, png);
    println(f"grey.png: {photo.width} x {photo.height}");
    return .ok;
};
```

[examples/photo.nox](../examples/photo.nox) looks at the pixels around each
one too, and makes a drawing of the photo.

### Draw a picture into a file

Triangles, colored from corner to corner: a star with smooth edges on a
clear background, as a PNG.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
image := import("codec/image.nox");
math := std.math;

SIZE := 256;
POINTS := 5;

Corner := struct { place: gpu.Position, color: Vec(3, f32) };

// Runs for each corner of each triangle. A star is ten of them, each from
// the middle to a tip and the notch beside it.
place := proc.vertex(ids: gpu.VertexIds) -> Corner {
    corner := ids.vertex % 3;                           // 0: the middle
    n := ids.vertex / 3 + corner / 2;                   // which tip (even) or notch (odd)
    far: f32 = 0 if corner == 0 else 0.9 if n % 2 == 0 else 0.4;
    angle := f32.from(n) * math.pi / POINTS;
    return .{
        .place = .{ .x = far * math.sin(angle), .y = far * math.cos(angle) },
        .color = [1, 0.55 + far * 0.4, 0.1],
    };
};

// Runs for each pixel inside them.
shade := proc.fragment(corner: Corner) -> Vec(4, f32) {
    return [corner.color.x, corner.color.y, corner.color.z, 1];
};

Wrong := union { file: std.Error, picture: image.ImageError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    s := std.Stream.blocking();
    device := try gpu.Device.open(s);
    defer device.drop();
    size := gpu.Extent3D{ .width = SIZE, .height = SIZE };
    picture := device.texture(.{ .size = size, .format = .rgba8unorm, .usage = .{ .render_attachment = true, .copy_src = true } });
    defer picture.drop();
    // four samples a pixel, for smooth edges
    samples := device.texture(.{ .size = size, .format = .rgba8unorm, .samples = 4, .usage = .{ .render_attachment = true } });
    defer samples.drop();
    star := device.drawing(place, shade, .{
        .targets = [gpu.ColorTarget{ .format = .rgba8unorm }]&,
        .multisample = .{ .count = 4 },
    });
    defer star.drop();

    encoder := device.encoder();
    pass := encoder.render_pass(.{ .colors = [gpu.ColorAttachment{ .view = samples.view(), .resolve = picture.view(), .load = .clear, .clear = .{ .a = 0 } }]& });
    pass.use(star, star.bind((), ()), ());
    pass.draw(POINTS * 2 * 3);
    pass.end();
    device.queue.submit([encoder.finish()]&);

    a := std.heap.allocator;
    out := try image.Image.new(a, SIZE, SIZE);
    defer out mut&.drop(a);
    try device.read_texture(s, picture, out.pixels);
    png := try image.png.encode(a, out&);
    defer a.free(png);
    try std.fs.write_file(s, "star.png"&, png);
    return .ok;
};
```

## Windows

`gpu.Screen` is a window's side of the GPU: it follows the window's size,
and gives null for a frame while the window is hidden. The smallest program
with one is [examples/window.nox](../examples/window.nox), which works in a
page too; these have a plain loop, for the desktop.

### Show a photo

As large as fits in the window, smooth at every size.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
media := import("media");
image := import("codec/image.nox");
math := std.math;

// The two triangles that fill a square.
SQUARE: [6]Vec(2, f32) = [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]];

Corner := struct { place: gpu.Position, uv: Vec(2, f32) };

place := proc.vertex(half: *Vec(2, f32), at: Vec(2, f32)) -> Corner {
    out := at * half*;
    return .{ .place = .{ .x = out.x, .y = out.y }, .uv = [at.x * 0.5 + 0.5, 0.5 - at.y * 0.5] };
};

shade := proc.fragment(photo: *gpu.Texture2d(f32), smooth: *gpu.Sampler, corner: Corner) -> Vec(4, f32) {
    return photo.sample(smooth, corner.uv);
};

Wrong := union { file: std.Error, picture: image.ImageError, window: media.MediaError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    a := std.heap.allocator;
    s := std.Stream.blocking();
    bytes := try std.fs.read_file(s, a, "photo.jpg"&);
    defer a.free(bytes);
    photo := try image.decode(a, bytes);
    defer photo mut&.drop(a);

    win := try media.Window.open(.{ .title = "Photo"&, .size = [800, 500], .scaled = true });
    defer win mut&.close();
    screen := try gpu.Screen.open(s, win&.handle(), win&.size());
    defer screen mut&.drop();
    device := screen.device;

    // the photo with smaller copies of itself, for when the window is small
    texture := device.texture_with(.{
        .size = .{ .width = photo.width, .height = photo.height },
        .format = .rgba8unorm,
        .mip_levels = gpu.mip_levels(photo.width, photo.height),
        .usage = .{ .texture_binding = true, .render_attachment = true },
    }, std.mem.bytes_of(photo.pixels));
    defer texture.drop();
    mipmaps := gpu.Mipmaps.new(device);
    defer mipmaps mut&.drop();
    mipmaps mut&.make(texture);
    smooth := device.sampler(.{ .mag = .linear, .min = .linear, .mipmap = .linear });
    defer smooth.drop();
    half := device.buffer(Vec(2, f32), .{ .len = 1 });
    defer half.drop();
    square := device.buffer_with("square"&, .{ .vertex = true }, SQUARE&);
    defer square.drop();
    picture := screen&.drawing(place, shade);
    defer picture.drop();
    groups := picture.bind((half,), (texture.view(), smooth));
    defer groups.drop();

    events: [64]media.Event = undefined;
    while true {
        for e: in win mut&.wait(events mut&[..]) { // (sleeps: nothing here moves by itself)
            if e* == .quit { return .ok }
        }
        if (try screen mut&.frame(win&.size()))? => frame: {
            // as large as fits, in the photo's shape
            window := f32.from(frame.size[0]) / f32.from(frame.size[1]);
            shape := f32.from(photo.width) / f32.from(photo.height);
            device.queue.write(half, 0, [Vec(2, f32).from([math.min(shape / window, 1), math.min(window / shape, 1)])]&);
            pass := frame.render_pass(.{ .r = 0.1, .g = 0.1, .b = 0.1 });
            pass.use(picture, groups, (square,));
            pass.draw(6);
            pass.end();
            frame.show();
        }
    }
};
```

### Thousands of things that move

A kernel moves 20,000 balls, and one call draws them all from the buffer it
wrote. For sprites, sample a texture in `shade`, as "Show a photo" does.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
media := import("media");
vec := std.math.vec;

COUNT := 20_000;
SQUARE: [6]Vec(2, f32) = [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]];

// One ball: where it is, in pixels, and how fast, in pixels a second.
Ball := struct { at: Vec(2, f32), speed: Vec(2, f32), radius: f32, color: Vec(3, f32) };
World := struct { size: Vec(2, f32), seconds: f32 };

// Moves them, once for each ball.
move := proc.kernel(64)(balls: *mut []Ball, world: *World, id: gpu.Ids) {
    ball := balls[id.global.x] orelse return;
    ball*.at += ball*.speed * Vec(2, f32).splat(world*.seconds);
    for k: u32 in 0..2 { // back from the edges
        if ball*.at[k] < 0 { ball*.speed[k] = abs(ball*.speed[k]) }
        if ball*.at[k] > world*.size[k] { ball*.speed[k] = -abs(ball*.speed[k]) }
    }
};

abs := proc(x: f32) -> f32 {
    return x if x > 0 else -x;
};

Spot := struct { place: gpu.Position, from_middle: Vec(2, f32), color: Vec(3, f32) };

// `corner` is another at each corner, `ball` another at each instance.
place := proc.vertex(world: *World, corner: Vec(2, f32), ball: Ball) -> Spot {
    at := (ball.at + corner * Vec(2, f32).splat(ball.radius)) / world*.size;
    return .{ .place = .{ .x = at.x * 2 - 1, .y = 1 - at.y * 2 }, .from_middle = corner, .color = ball.color };
};

// Round, with a soft edge.
shade := proc.fragment(spot: Spot) -> Vec(4, f32) {
    inside := std.math.clamp((1 - vec.length(spot.from_middle)) * 4, 0, 1);
    return [spot.color.x, spot.color.y, spot.color.z, inside];
};

Wrong := union { window: media.MediaError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    win := try media.Window.open(.{ .title = "Balls"&, .size = [960, 600], .scaled = true });
    defer win mut&.close();
    size := win&.size();
    screen := try gpu.Screen.open(std.Stream.blocking(), win&.handle(), size);
    defer screen mut&.drop();
    device := screen.device;

    static start: [COUNT]Ball = undefined;
    numbers := std.random.Xoshiro256.new(3);
    random := numbers mut&.random();
    for ball: in start mut& {
        ball* = .{
            .at = [random.float(f32) * f32.from(size[0]), random.float(f32) * f32.from(size[1])],
            .speed = [random.float(f32) * 200 - 100, random.float(f32) * 200 - 100],
            .radius = 2 + random.float(f32) * 4,
            .color = [random.float(f32), 0.6, 1 - random.float(f32) * 0.5],
        };
    }
    balls := device.buffer_with("balls"&, .{ .storage = true, .vertex = true }, start&);
    defer balls.drop();
    world := device.buffer(World, .{ .len = 1 });
    defer world.drop();
    square := device.buffer_with("square"&, .{ .vertex = true }, SQUARE&);
    defer square.drop();
    mover := device.kernel(move);
    defer mover.drop();
    all := mover.bind((balls, world));
    defer all.drop();
    round := screen&.drawing(place, shade, .{
        .targets = [gpu.ColorTarget{ .format = screen.output.format, .blend = gpu.BlendState.alpha_blending() }]&,
        .steps = [gpu.VertexStepMode{ .vertex }, .instance]&,
    });
    defer round.drop();
    groups := round.bind((world,), ());
    defer groups.drop();

    last := media.seconds();
    events: [64]media.Event = undefined;
    while true {
        for e: in win mut&.poll(events mut&[..]) {
            if e* == .quit { return .ok }
        }
        if (try screen mut&.frame(win&.size()))? => frame: {
            now := media.seconds();
            device.queue.write(world, 0, [World{ .size = [f32.from(frame.size[0]), f32.from(frame.size[1])], .seconds = f32.from(now - last) }]&);
            last = now;
            moving := frame.encoder.compute_pass();
            moving.run(mover, all, mover.groups(COUNT));
            moving.end();
            pass := frame.render_pass(.{ .b = 0.05 });
            pass.use(round, groups, (square, balls));
            pass.draw(6, COUNT);
            pass.end();
            frame.show();
        }
    }
};
```

### Something in space

A cube to look around by dragging: a camera, depth, light.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
media := import("media");
math := std.math;
vec := std.math.vec;

// A cube's six sides: where each looks, and its color.
Side := struct { away: Vec(3, f32), across: Vec(3, f32), color: Vec(3, f32) };
SIDES := [
    Side{ .away = [1, 0, 0], .across = [0, 1, 0], .color = [0.9, 0.3, 0.2] },
    Side{ .away = [-1, 0, 0], .across = [0, 0, 1], .color = [0.9, 0.6, 0.2] },
    Side{ .away = [0, 1, 0], .across = [0, 0, 1], .color = [0.3, 0.8, 0.3] },
    Side{ .away = [0, -1, 0], .across = [1, 0, 0], .color = [0.2, 0.7, 0.7] },
    Side{ .away = [0, 0, 1], .across = [1, 0, 0], .color = [0.3, 0.4, 0.9] },
    Side{ .away = [0, 0, -1], .across = [0, 1, 0], .color = [0.7, 0.3, 0.8] },
];
SQUARE: [6]Vec(2, f32) = [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]];

View := struct { camera: vec.Mat4(f32), sun: Vec(3, f32) };
Lit := struct { place: gpu.Position, color: Vec(3, f32) };

place := proc.vertex(view: *View, square: Vec(2, f32), side: Side) -> Lit {
    up := vec.cross(side.away, side.across);
    at := side.away + side.across * Vec(3, f32).splat(square.x) + up * Vec(3, f32).splat(square.y);
    p := view*.camera&.transform([at.x, at.y, at.z, 1]);
    light := 0.35 + 0.65 * math.max(vec.dot(side.away, view*.sun), 0);
    return .{ .place = .{ .x = p.x, .y = p.y, .z = p.z, .w = p.w }, .color = side.color * Vec(3, f32).splat(light) };
};

shade := proc.fragment(lit: Lit) -> Vec(4, f32) {
    return [lit.color.x, lit.color.y, lit.color.z, 1];
};

Wrong := union { window: media.MediaError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    win := try media.Window.open(.{ .title = "Cube: drag to look around it"&, .size = [640, 480], .scaled = true });
    defer win mut&.close();
    // `depth`: what is nearer hides what is farther; four `samples`: smooth edges
    screen := try gpu.Screen.open(std.Stream.blocking(), win&.handle(), win&.size(), .{ .depth = .depth24plus, .samples = 4 });
    defer screen mut&.drop();
    device := screen.device;
    view := device.buffer(View, .{ .len = 1 });
    defer view.drop();
    square := device.buffer_with("square"&, .{ .vertex = true }, SQUARE&);
    defer square.drop();
    sides := device.buffer_with("sides"&, .{ .vertex = true }, SIDES&);
    defer sides.drop();
    cube := screen&.drawing(place, shade, .{ .steps = [gpu.VertexStepMode{ .vertex }, .instance]& });
    defer cube.drop();
    groups := cube.bind((view,), ());
    defer groups.drop();

    turn: f32 = 0.6;
    lift: f32 = 0.5;
    dragging := false;
    events: [64]media.Event = undefined;
    while true {
        for e: in win mut&.wait(events mut&[..]) { // (sleeps until something happens)
            switch e* {
                .quit do { return .ok }
                .button => b: do {
                    if b.button == .left { dragging = b.down }
                }
                .motion => m: do {
                    if dragging {
                        turn -= f32.from(m.dx) * 0.01;
                        lift = math.clamp(lift + f32.from(m.dy) * 0.01, -1.5, 1.5);
                    }
                }
                else { }
            }
        }
        if (try screen mut&.frame(win&.size()))? => frame: {
            eye := Vec(3, f32).from([math.sin(turn) * math.cos(lift), math.sin(lift), math.cos(turn) * math.cos(lift)]) * Vec(3, f32).splat(5);
            shape := f32.from(frame.size[0]) / f32.from(frame.size[1]);
            lens := vec.Mat4(f32).perspective(0.9, shape, 0.1, 100);
            looking := vec.Mat4(f32).look_at(eye, [0, 0, 0], [0, 1, 0]);
            device.queue.write(view, 0, [View{ .camera = lens&.mul(looking&), .sun = vec.normalize(Vec(3, f32).from([0.5, 0.8, 0.6])) }]&);
            pass := frame.render_pass(.{ .r = 0.1, .g = 0.12, .b = 0.16 });
            pass.use(cube, groups, (square, sides));
            pass.draw(6, SIDES.len);
            pass.end();
            frame.show();
        }
    }
};
```

[examples/scene.nox](../examples/scene.nox) has 145 boxes, a floor and a
camera that goes round.

### A line that changes all the time

What moves is worked out by the program and written into a buffer for each
frame; the vertex shader makes a line with a thickness of it.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
media := import("media");
math := std.math;

COUNT := 2000;

Look := struct { size: Vec(2, f32), thick: f32 };

// A line `thick` pixels thick through all values, from the left to the
// right: two corners for each value, above and below it.
place := proc.vertex(look: *Look, values: *[]f32, ids: gpu.VertexIds) -> gpu.Position {
    last := u32.from(values.len) - 1;
    n := ids.vertex / 2;
    x := f32.from(n) / f32.from(last) * 2 - 1;
    before := values[n - 1 if n > 0 else 0]*;
    after := values[n + 1 if n < last else last]*;
    // away from the line, a pixel long
    slope := Vec(2, f32).from([look*.size.x * 2 / f32.from(last), (after - before) * look*.size.y / 2]);
    away := Vec(2, f32).from([-slope.y, slope.x]) / Vec(2, f32).splat(math.sqrt(slope.x * slope.x + slope.y * slope.y));
    side := look*.thick if ids.vertex % 2 == 0 else -look*.thick;
    return .{ .x = x + away.x * side / look*.size.x, .y = values[n]* + away.y * side / look*.size.y };
};

shade := proc.fragment() -> Vec(4, f32) {
    return [0.3, 0.9, 0.6, 1];
};

Wrong := union { window: media.MediaError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    win := try media.Window.open(.{ .title = "Signal"&, .size = [900, 300], .scaled = true });
    defer win mut&.close();
    screen := try gpu.Screen.open(std.Stream.blocking(), win&.handle(), win&.size(), .{ .samples = 4 });
    defer screen mut&.drop();
    device := screen.device;
    look := device.buffer(Look, .{ .len = 1 });
    defer look.drop();
    list := device.buffer(f32, .{ .len = COUNT });
    defer list.drop();
    line := screen&.drawing(place, shade, .{ .primitive = .{ .topology = .triangle_strip } });
    defer line.drop();
    groups := line.bind((look, list), ());
    defer groups.drop();

    values: [COUNT]f32 = undefined;
    events: [64]media.Event = undefined;
    while true {
        for e: in win mut&.poll(events mut&[..]) {
            if e* == .quit { return .ok }
        }
        if (try screen mut&.frame(win&.size()))? => frame: {
            now := f32.from(media.seconds() % 1000);
            for v: in values mut&, i: usize in 0.. {
                x := f32.from(i) * 0.01;
                v* = 0.5 * math.sin(x + now * 2) + 0.3 * math.sin(x * 3.7 - now) * math.sin(now * 0.7);
            }
            device.queue.write(list, 0, values&);
            device.queue.write(look, 0, [Look{ .size = [f32.from(frame.size[0]), f32.from(frame.size[1])], .thick = 3 * win&.scale() }]&);
            pass := frame.render_pass(.{ .r = 0.08, .g = 0.09, .b = 0.1 });
            pass.use(line, groups, ());
            pass.draw(COUNT * 2);
            pass.end();
            frame.show();
        }
    }
};
```

### Brighter than white

A sun with its glow, as bright as the screen goes. On an HDR screen it
outshines a white page beside it, on any other it is a white sun, and the
program is the same. `display*.color(light)` turns amounts of light, 1 being
white, into the numbers that this window takes.

```nox
std := import("std.nox");
using std.prelude;
gpu := import("gpu");
media := import("media");
vec := std.math.vec;

// One triangle, which covers the window.
place := proc.vertex(ids: gpu.VertexIds) -> gpu.Position {
    return .{ .x = 3 if ids.vertex == 1 else -1, .y = 3 if ids.vertex == 2 else -1 };
};

shade := proc.fragment(display: *gpu.Display, size: *Vec(2, f32), at: gpu.Position) -> Vec(4, f32) {
    away := Vec(2, f32).from([at.x, at.y]) - size* * 0.5;
    distance := vec.length(away) / size*.y;
    glow: Vec(3, f32) = [0.02, 0.012, 0.005];
    light := glow / (0.02 + distance * distance);
    if distance < 0.1 {
        light = Vec(3, f32).splat(display*.headroom);    // (1 without HDR)
    }
    return display*.color(vec.min(light, Vec(3, f32).splat(display*.headroom)));
};

Wrong := union { window: media.MediaError, gpu: gpu.Error };

main := proc() -> Result(Wrong) {
    win := try media.Window.open(.{ .title = "Sun"&, .size = [640, 480], .scaled = true });
    defer win mut&.close();
    screen := try gpu.Screen.open(std.Stream.blocking(), win&.handle(), win&.size(), .{ .output = .{ .hdr = true } });
    defer screen mut&.drop();
    println(f"HDR: {screen.output.hdr}, {screen.output.display.headroom#.1} times as bright as white");
    size := screen.device.buffer(Vec(2, f32), .{ .len = 1 });
    defer size.drop();
    sun := screen&.drawing(place, shade);
    defer sun.drop();
    groups := sun.bind((), (screen.display, size));      // (`screen.display` follows the window to other screens)
    defer groups.drop();

    events: [64]media.Event = undefined;
    while true {
        for e: in win mut&.wait(events mut&[..]) {
            if e* == .quit { return .ok }
        }
        if (try screen mut&.frame(win&.size()))? => frame: {
            screen.device.queue.write(size, 0, [Vec(2, f32).from([f32.from(frame.size[0]), f32.from(frame.size[1])])]&);
            pass := frame.render_pass();
            pass.use(sun, groups, ());
            pass.draw(3);
            pass.end();
            frame.show();
        }
    }
};
```
