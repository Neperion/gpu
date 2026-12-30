// Functions for own_wgsl.nox, and others that it never asks for.
const TAU = 6.28;
fn hash(p: vec3f) -> f32 { return fract(sin(dot(p, vec3f(12.9, 78.2, 37.7))) * 43758.5); }
/* two /* deep */ comments */
fn simplex(p: vec3<f32>) -> f32 {
    let i = floor(p);
    return hash(i) * TAU;
}
struct Hit { t: f32, normal: vec3f, hit: u32 };
fn trace(from: vec3f, h: Hit) -> Hit {
    var out = h;
    out.t += hash(from);
    return out;
}
fn bump(n: ptr<function, u32>) { *n += 1u; }
fn total(xs: ptr<storage, array<f32>, read_write>, n: u32) -> f32 {
    var s = 0.0;
    for (var i = 0u; i < n; i++) { s += (*xs)[i]; }
    return s;
}
fn blurred(photo: texture_2d<f32>, smooth_: sampler, at: vec2f) -> vec4f {
    return textureSampleLevel(photo, smooth_, at, 0.0);
}
@compute @workgroup_size(1) fn main() {}
struct Pair { a: u32, b: vec2u }
alias Row = vec4u;
var<private> calls: u32;
var<workgroup> shared_total: atomic<u32>;
fn swapped(p: Pair) -> Pair { calls++; return Pair(p.b.x + calls, vec2u(p.a, p.b.y)); }
fn count(hits: ptr<storage, array<atomic<u32>>, read_write>, i: u32) -> u32 { return atomicAdd(&(*hits)[i], 2u); }
// (Direct3D's older compiler takes no `(*rows)[i].x = t` in a loop)
fn row_sum(rows: ptr<function, array<Row, 3>>) -> u32 { var t = 0u; for (var i = 0; i < 3; i++) { t += dot((*rows)[i], vec4u(1u)); (*rows)[i] = vec4u(t, (*rows)[i].yzw); } return t; }
fn both() -> u32 { workgroupBarrier(); return calls; }
fn loop_(x: u32) -> u32 { return x * 7u; }
