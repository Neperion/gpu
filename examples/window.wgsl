// A triangle turning, its corners red, green and blue.
struct Time {
    seconds: f32,
};
@group(0) @binding(0) var<uniform> time: Time;

struct Out {
    @builtin(position) position: vec4f,
    @location(0) color: vec3f,
};

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> Out {
    let angle = time.seconds * 0.5 + f32(i) * 2.0943951;
    var out: Out;
    out.position = vec4f(0.7 * sin(angle), 0.7 * cos(angle), 0.0, 1.0);
    out.color = vec3f(f32(i == 0u), f32(i == 1u), f32(i == 2u));
    return out;
}

@fragment
fn fragment(in: Out) -> @location(0) vec4f {
    return vec4f(in.color, 1.0);
}
