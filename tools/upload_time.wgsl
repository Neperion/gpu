// tools/upload_time.nox's shader by hand: the place of a draw is a uniform
// whose offset is given with the bind group.
struct Place { at: vec2f, size: vec2f, color: vec4f }
@group(0) @binding(0) var<uniform> place: Place;
@vertex fn put(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
    return vec4f(place.at + vec2f(f32(i & 1u), f32(i >> 1u)) * place.size, 0.0, 1.0);
}
@fragment fn white() -> @location(0) vec4f { return vec4f(1.0); }
