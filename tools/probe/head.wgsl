struct Cell { at: vec3<i32>, mode: u32, last: array<u32, 3>, vs: array<vec3<u32>, 2> }
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;
fn put(c: ptr<function, Cell>, j: u32, k: u32) { (*c).last[j % 3u] = k; }
fn put_copy(c: ptr<function, Cell>, j: u32, k: u32) { var t = (*c).last; t[j % 3u] = k; (*c).last = t; }
fn put_mode(c: ptr<function, Cell>, j: u32, k: u32) { (*c).mode = k; (*c).last[1] = j; }
fn hash(h: u32, x: u32) -> u32 { return (h ^ x) * 16777619u; }
