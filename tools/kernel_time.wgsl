// tools/kernel_time.nox's kernels, written in WGSL by hand.

struct Body {
    at: vec4<f32>,       // w: the mass
    speed: vec4<f32>,
}

@group(0) @binding(0) var<storage, read> bodies: array<Body>;
@group(0) @binding(1) var<storage, read_write> next: array<Body>;

@compute @workgroup_size(64)
fn attract(@builtin(global_invocation_id) id: vec3<u32>) {
    if id.x >= arrayLength(&bodies) {
        return;
    }
    let b = bodies[id.x];
    var pull = vec3<f32>();
    for (var j = 0u; j < arrayLength(&bodies); j++) {
        let d = bodies[j].at.xyz - b.at.xyz;
        let near = 1.0 / sqrt(dot(d, d) + 0.01);
        pull += d * (bodies[j].at.w * near * near * near);
    }
    let speed = b.speed.xyz + pull * 0.01;
    next[id.x] = Body(vec4(b.at.xyz + speed * 0.01, b.at.w), vec4(speed, 0.0));
}

const WIDTH = 1024u;

@group(0) @binding(0) var<storage, read> picture: array<f32>;
@group(0) @binding(1) var<storage, read_write> blurred: array<f32>;

@compute @workgroup_size(8, 8)
fn blur(@builtin(global_invocation_id) id: vec3<u32>) {
    let height = arrayLength(&picture) / WIDTH;
    if id.x >= WIDTH || id.y >= height {
        return;
    }
    var sum = 0.0;
    for (var dy = -3; dy <= 3; dy++) {
        for (var dx = -3; dx <= 3; dx++) {
            let x = u32(clamp(i32(id.x) + dx, 0, i32(WIDTH) - 1));
            let y = u32(clamp(i32(id.y) + dy, 0, i32(height) - 1));
            sum += picture[y * WIDTH + x];
        }
    }
    blurred[id.y * WIDTH + id.x] = sum / 49.0;
}

@group(0) @binding(0) var<storage, read> numbers: array<u32>;
@group(0) @binding(1) var<storage, read_write> sums: array<u32>;
var<workgroup> tile: array<u32, 256>;

// The running sums of each 256 numbers.
@compute @workgroup_size(256)
fn scan(@builtin(global_invocation_id) id: vec3<u32>, @builtin(local_invocation_index) k: u32) {
    tile[k] = numbers[id.x] % 256;
    workgroupBarrier();
    for (var half = 1u; half < 256; half *= 2) {
        if (k & half) != 0 {
            tile[k] += tile[(k & ~(half - 1)) - 1];
        }
        workgroupBarrier();
    }
    sums[id.x] = tile[k];
}

@group(0) @binding(0) var colors: texture_2d<f32>;
@group(0) @binding(1) var softer: texture_storage_2d<rgba8unorm, write>;

@compute @workgroup_size(8, 8)
fn soften(@builtin(global_invocation_id) id: vec3<u32>) {
    let size = vec2<i32>(textureDimensions(colors));
    let at = vec2<i32>(id.xy);
    if (any(at >= size)) {
        return;
    }
    var sum = vec4<f32>(0.0);
    for (var dy = -3; dy <= 3; dy++) {
        for (var dx = -3; dx <= 3; dx++) {
            sum += textureLoad(colors, clamp(at + vec2<i32>(dx, dy), vec2<i32>(0), size - 1), 0);
        }
    }
    textureStore(softer, at, sum / 49.0);
}
