@group(0) @binding(0) var<storage, read_write> out: array<f32>;
@vertex fn vs(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
    return vec4<f32>(f32(i % 2u) * 4.0 - 1.0, f32(i / 2u) * 4.0 - 1.0, 0.0, 1.0);
}
@fragment fn fs(@builtin(position) at: vec4<f32>) -> @location(0) vec4<f32> {
    let d = dpdx(at.x * 3.0);
    if u32(at.x) == 9u && u32(at.y) == 7u {
        out[0] = d;
    }
    return vec4<f32>(1.0);
}
