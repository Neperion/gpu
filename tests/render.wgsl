struct Out {
    @builtin(position) pos: vec4f,
    @location(0) uv: vec2f,
};

@group(0) @binding(0) var picture: texture_2d<f32>;
@group(0) @binding(1) var nearest: sampler;

@vertex
fn quad(@location(0) p: vec2f, @location(1) uv: vec2f) -> Out {
    var o: Out;
    o.pos = vec4f(p, 0.5, 1.0);
    o.uv = uv;
    return o;
}

@fragment
fn textured(i: Out) -> @location(0) vec4f {
    return textureSample(picture, nearest, i.uv);
}

// a small triangle in front, in the middle
@vertex
fn triangle(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
    var p = array<vec2f, 3>(vec2f(-0.25, -0.25), vec2f(0.25, -0.25), vec2f(0.0, 0.25));
    return vec4f(p[i], 0.2, 1.0);
}

@fragment
fn red() -> @location(0) vec4f {
    return vec4f(1.0, 0.0, 0.0, 0.5);
}
