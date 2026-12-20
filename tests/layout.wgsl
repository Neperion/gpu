// Structs for tests/layout.nox: their layouts as WGSL lays them out.
alias Color = vec4f;

struct Light {
    position: vec3f,     // 0, 12 bytes, align 16
    power: f32,          // 12
    color: Color,        // 16
}

/* a block comment, struct NotThis { x: f32 } */
struct Frame {
    view: mat4x4f,                 // 0, 64 bytes
    sun: vec3<f32>,                // 64
    time: f32,                     // 76
    lights: array<Light, 2>,       // 80, 2 x 32
    @align(16) tint: vec2f,        // 144
    count: atomic<u32>,            // 152
}                                  // 156, rounded to 160

struct Voxels {
    size: vec3u,
    data: array<u32>,
}
