//== floats_kernel
// kernel 'floats_kernel' (tests/zz_show.nox:869), written by the Nox compiler

struct Body {
    @size(16) at: vec3<f32>,
    spin: vec2<f32>,
    mass: f32,
    heat: f32,
}
@group(0) @binding(0) var<storage, read> bodies: array<Body>;
@group(0) @binding(1) var<storage, read_write> out: array<f32>;

struct Mat4_f32 {
    cols: array<vec4<f32>, 4>,
}

struct nox_optional_Mat4_f32 {
    has: bool,
    value: Mat4_f32,
}

// Set by a failed check (compiler/wgsl.nox).
@group(0) @binding(2) var<storage, read_write> nox_fault: NoxFault;
// The fault record: how many invocations failed a check, and of the
// first to say so its kernel, the check's number and its global id.
struct NoxFault {
    count: atomic<u32>,
    kernel: u32,
    check: u32,
    x: u32,
    y: u32,
    z: u32,
}
override nox_kernel: u32 = 0u;
var<private> nox_failed: u32;

// This invocation failed check `n`: it writes nothing more.
fn nox_fail(n: u32) {
    if nox_failed == 0u { nox_failed = n; }
}

fn nox_report(id: vec3<u32>) {
    if atomicAdd(&nox_fault.count, 1u) == 0u {
        nox_fault.kernel = nox_kernel;
        nox_fault.check = nox_failed;
        nox_fault.x = id.x;
        nox_fault.y = id.y;
        nox_fault.z = id.z;
    }
}

fn nox_index(i: u32, len: u32, n: u32) -> u32 {
    if i < len { return i; }
    nox_fail(n);
    return 0u;
}

fn nox_mul_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a * b;
    if any((b != u32()) & (a > u32(4294967295u) / b)) { nox_fail(n); }
    return r;
}

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_round(x: f32) -> f32 {
    let t = trunc(x);
    return select(t, t + sign(x), abs(x - t) >= 0.5f);
}

fn nox_cbrt(x: f32) -> f32 {
    return sign(x) * pow(abs(x), 0.3333333333f);
}

fn nox_i32_from_f32(x: f32, n: u32) -> i32 {
    if any(!((f32(x) >= f32(-2147483648.0f)) & (f32(x) < f32(2147483648.0f)))) { nox_fail(n); }
    return i32(x);
}

fn nox_u32_from_f32(x: f32, n: u32) -> u32 {
    if any(!((f32(x) > f32(-1.0f)) & (f32(x) < f32(4294967296.0f)))) { nox_fail(n); }
    return u32(x);
}

// normalize (std/math/vec.nox:67)
fn normalize(v: vec3<f32>) -> vec3<f32> {
    let n = length(v);
    if n == 0.0f {
        return v;
    }
    return v / vec3<f32>(n);
}

// lerp (std/math/vec.nox:76)
fn lerp(a: vec3<f32>, b: vec3<f32>, t: f32) -> vec3<f32> {
    return a + ((b - a) * vec3<f32>(t));
}

// Vec(3, f32).sum (builtin.nox:772)
fn Vec_3_f32_sum(v: vec3<f32>) -> f32 {
    var total = 0.0f;
    for (var i = 0u; i < 3u && nox_failed == 0u; i++) {
        total = total + v[i];
    }
    return total;
}

// Vec(3, f32).min (builtin.nox:781)
fn Vec_3_f32_min(v: vec3<f32>) -> f32 {
    var m = v.x;
    for (var i = 1u; i < 3u && nox_failed == 0u; i++) {
        if v[i] < m {
            m = v[i];
        }
    }
    return m;
}

// Vec(3, f32).max (builtin.nox:792)
fn Vec_3_f32_max(v: vec3<f32>) -> f32 {
    var m = v.x;
    for (var i = 1u; i < 3u && nox_failed == 0u; i++) {
        if v[i] > m {
            m = v[i];
        }
    }
    return m;
}

// Mat4(f32).look_at (std/math/vec.nox:241)
fn Mat4_f32_look_at(eye: vec3<f32>, target_: vec3<f32>, up: vec3<f32>) -> Mat4_f32 {
    let f = normalize((target_ - eye));
    let s = normalize(cross(f, up));
    let u = cross(s, f);
    return Mat4_f32(array<vec4<f32>, 4>(vec4<f32>(s.x, u.x, -f.x, 0.0f), vec4<f32>(s.y, u.y, -f.y, 0.0f), vec4<f32>(s.z, u.z, -f.z, 0.0f), vec4<f32>(-dot(s, eye), -dot(u, eye), dot(f, eye), 1.0f)));
}

// Mat4(f32).perspective (std/math/vec.nox:255)
fn Mat4_f32_perspective(fov_y: f32, aspect: f32, near: f32, far: f32) -> Mat4_f32 {
    let f = 1.0f / tan((fov_y / 2.0f));
    var m = Mat4_f32(array<vec4<f32>, 4>(vec4<f32>(0.0f), vec4<f32>(0.0f), vec4<f32>(0.0f), vec4<f32>(0.0f)));
    m.cols[0u].x = f / aspect;
    m.cols[1u].y = f;
    m.cols[2u].z = far / (near - far);
    m.cols[2u].w = -1.0f;
    m.cols[3u].z = (near * far) / (near - far);
    return m;
}

// Mat4(f32).transform (std/math/vec.nox:190)
fn Mat4_f32_transform(this_: Mat4_f32, v: vec4<f32>) -> vec4<f32> {
    var c = this_.cols;
    return (((c[0u] * vec4<f32>(v.x)) + (c[1u] * vec4<f32>(v.y))) + (c[2u] * vec4<f32>(v.z))) + (c[3u] * vec4<f32>(v.w));
}

// Mat4(f32).mul (std/math/vec.nox:207)
fn Mat4_f32_mul(this_: Mat4_f32, other: Mat4_f32) -> Mat4_f32 {
    var m: Mat4_f32;
    for (var c = 0u; c < 4u && nox_failed == 0u; c++) {
        var nox_16 = m.cols;
        nox_16[c] = Mat4_f32_transform(this_, other.cols[c]);
        m.cols = nox_16;
    }
    return m;
}

// cofactors (std/math/vec.nox:305)
fn cofactors(m: Mat4_f32) -> Mat4_f32 {
    var a = m.cols;
    var adj: Mat4_f32;
    adj.cols[0u].x = ((((((a[1u].y * a[2u].z) * a[3u].w) - ((a[1u].y * a[2u].w) * a[3u].z)) - ((a[2u].y * a[1u].z) * a[3u].w)) + ((a[2u].y * a[1u].w) * a[3u].z)) + ((a[3u].y * a[1u].z) * a[2u].w)) - ((a[3u].y * a[1u].w) * a[2u].z);
    adj.cols[1u].x = ((((((-a[1u].x * a[2u].z) * a[3u].w) + ((a[1u].x * a[2u].w) * a[3u].z)) + ((a[2u].x * a[1u].z) * a[3u].w)) - ((a[2u].x * a[1u].w) * a[3u].z)) - ((a[3u].x * a[1u].z) * a[2u].w)) + ((a[3u].x * a[1u].w) * a[2u].z);
    adj.cols[2u].x = ((((((a[1u].x * a[2u].y) * a[3u].w) - ((a[1u].x * a[2u].w) * a[3u].y)) - ((a[2u].x * a[1u].y) * a[3u].w)) + ((a[2u].x * a[1u].w) * a[3u].y)) + ((a[3u].x * a[1u].y) * a[2u].w)) - ((a[3u].x * a[1u].w) * a[2u].y);
    adj.cols[3u].x = ((((((-a[1u].x * a[2u].y) * a[3u].z) + ((a[1u].x * a[2u].z) * a[3u].y)) + ((a[2u].x * a[1u].y) * a[3u].z)) - ((a[2u].x * a[1u].z) * a[3u].y)) - ((a[3u].x * a[1u].y) * a[2u].z)) + ((a[3u].x * a[1u].z) * a[2u].y);
    adj.cols[0u].y = ((((((-a[0u].y * a[2u].z) * a[3u].w) + ((a[0u].y * a[2u].w) * a[3u].z)) + ((a[2u].y * a[0u].z) * a[3u].w)) - ((a[2u].y * a[0u].w) * a[3u].z)) - ((a[3u].y * a[0u].z) * a[2u].w)) + ((a[3u].y * a[0u].w) * a[2u].z);
    adj.cols[1u].y = ((((((a[0u].x * a[2u].z) * a[3u].w) - ((a[0u].x * a[2u].w) * a[3u].z)) - ((a[2u].x * a[0u].z) * a[3u].w)) + ((a[2u].x * a[0u].w) * a[3u].z)) + ((a[3u].x * a[0u].z) * a[2u].w)) - ((a[3u].x * a[0u].w) * a[2u].z);
    adj.cols[2u].y = ((((((-a[0u].x * a[2u].y) * a[3u].w) + ((a[0u].x * a[2u].w) * a[3u].y)) + ((a[2u].x * a[0u].y) * a[3u].w)) - ((a[2u].x * a[0u].w) * a[3u].y)) - ((a[3u].x * a[0u].y) * a[2u].w)) + ((a[3u].x * a[0u].w) * a[2u].y);
    adj.cols[3u].y = ((((((a[0u].x * a[2u].y) * a[3u].z) - ((a[0u].x * a[2u].z) * a[3u].y)) - ((a[2u].x * a[0u].y) * a[3u].z)) + ((a[2u].x * a[0u].z) * a[3u].y)) + ((a[3u].x * a[0u].y) * a[2u].z)) - ((a[3u].x * a[0u].z) * a[2u].y);
    adj.cols[0u].z = ((((((a[0u].y * a[1u].z) * a[3u].w) - ((a[0u].y * a[1u].w) * a[3u].z)) - ((a[1u].y * a[0u].z) * a[3u].w)) + ((a[1u].y * a[0u].w) * a[3u].z)) + ((a[3u].y * a[0u].z) * a[1u].w)) - ((a[3u].y * a[0u].w) * a[1u].z);
    adj.cols[1u].z = ((((((-a[0u].x * a[1u].z) * a[3u].w) + ((a[0u].x * a[1u].w) * a[3u].z)) + ((a[1u].x * a[0u].z) * a[3u].w)) - ((a[1u].x * a[0u].w) * a[3u].z)) - ((a[3u].x * a[0u].z) * a[1u].w)) + ((a[3u].x * a[0u].w) * a[1u].z);
    adj.cols[2u].z = ((((((a[0u].x * a[1u].y) * a[3u].w) - ((a[0u].x * a[1u].w) * a[3u].y)) - ((a[1u].x * a[0u].y) * a[3u].w)) + ((a[1u].x * a[0u].w) * a[3u].y)) + ((a[3u].x * a[0u].y) * a[1u].w)) - ((a[3u].x * a[0u].w) * a[1u].y);
    adj.cols[3u].z = ((((((-a[0u].x * a[1u].y) * a[3u].z) + ((a[0u].x * a[1u].z) * a[3u].y)) + ((a[1u].x * a[0u].y) * a[3u].z)) - ((a[1u].x * a[0u].z) * a[3u].y)) - ((a[3u].x * a[0u].y) * a[1u].z)) + ((a[3u].x * a[0u].z) * a[1u].y);
    adj.cols[0u].w = ((((((-a[0u].y * a[1u].z) * a[2u].w) + ((a[0u].y * a[1u].w) * a[2u].z)) + ((a[1u].y * a[0u].z) * a[2u].w)) - ((a[1u].y * a[0u].w) * a[2u].z)) - ((a[2u].y * a[0u].z) * a[1u].w)) + ((a[2u].y * a[0u].w) * a[1u].z);
    adj.cols[1u].w = ((((((a[0u].x * a[1u].z) * a[2u].w) - ((a[0u].x * a[1u].w) * a[2u].z)) - ((a[1u].x * a[0u].z) * a[2u].w)) + ((a[1u].x * a[0u].w) * a[2u].z)) + ((a[2u].x * a[0u].z) * a[1u].w)) - ((a[2u].x * a[0u].w) * a[1u].z);
    adj.cols[2u].w = ((((((-a[0u].x * a[1u].y) * a[2u].w) + ((a[0u].x * a[1u].w) * a[2u].y)) + ((a[1u].x * a[0u].y) * a[2u].w)) - ((a[1u].x * a[0u].w) * a[2u].y)) - ((a[2u].x * a[0u].y) * a[1u].w)) + ((a[2u].x * a[0u].w) * a[1u].y);
    adj.cols[3u].w = ((((((a[0u].x * a[1u].y) * a[2u].z) - ((a[0u].x * a[1u].z) * a[2u].y)) - ((a[1u].x * a[0u].y) * a[2u].z)) + ((a[1u].x * a[0u].z) * a[2u].y)) + ((a[2u].x * a[0u].y) * a[1u].z)) - ((a[2u].x * a[0u].z) * a[1u].y);
    return adj;
}

// Mat4(f32).row (std/math/vec.nox:185)
fn Mat4_f32_row(this_: Mat4_f32, r: u32) -> vec4<f32> {
    return vec4<f32>(this_.cols[0u][nox_index(r, 4u, 16u)], this_.cols[1u][nox_index(r, 4u, 17u)], this_.cols[2u][nox_index(r, 4u, 18u)], this_.cols[3u][nox_index(r, 4u, 19u)]);
}

// Mat4(f32).determinant (std/math/vec.nox:285)
fn Mat4_f32_determinant(this_: Mat4_f32) -> f32 {
    let inv = cofactors(this_);
    return dot(this_.cols[0u], Mat4_f32_row(inv, 0u));
}

// Mat4(f32).inverse (std/math/vec.nox:291)
fn Mat4_f32_inverse(this_: Mat4_f32) -> nox_optional_Mat4_f32 {
    var adj = cofactors(this_);
    let det = dot(this_.cols[0u], Mat4_f32_row(adj, 0u));
    if det == 0.0f {
        return nox_optional_Mat4_f32();
    }
    let k = vec4<f32>((1.0f / det));
    for (var c = 0u; c < 4u && nox_failed == 0u; c++) {
        var nox_21 = adj.cols;
        nox_21[c] = adj.cols[c] * k;
        adj.cols = nox_21;
    }
    return nox_optional_Mat4_f32(true, adj);
}

// Mat4(f32).at (std/math/vec.nox:181)
fn Mat4_f32_at(this_: Mat4_f32, row: u32, col: u32) -> f32 {
    return this_.cols[nox_index(col, 4u, 20u)][nox_index(row, 4u, 21u)];
}

// floats (tests/zz_show.nox:846)
fn floats(i: u32) {
    var nox_10: f32;
    var nox_23: Mat4_f32;
    let b = bodies[nox_index(i, arrayLength(&bodies), 1u)];
    let n = nox_mul_u32(i, 8u, 2u);
    let nox_1 = nox_index(n, arrayLength(&out), 3u);
    let nox_2 = (((sqrt(b.mass) + (sin(b.heat) * cos(b.heat))) + exp(-b.mass)) + log((b.mass + 1.0f))) + pow(b.mass, 1.5f);
    if nox_failed == 0u { out[nox_1] = nox_2; }
    let nox_3 = nox_index(nox_add_u32(n, 1u, 4u), arrayLength(&out), 5u);
    let nox_4 = (((((floor(b.heat) + (ceil(b.heat) * 2.0f)) + (nox_round(b.heat) * 3.0f)) + (round(b.heat) * 4.0f)) + abs(b.heat)) + min(b.heat, b.mass)) - max(b.heat, 0.25f);
    if nox_failed == 0u { out[nox_3] = nox_4; }
    let nox_5 = nox_index(nox_add_u32(n, 2u, 6u), arrayLength(&out), 7u);
    let nox_6 = (((atan2(b.heat, b.mass) + length(vec2<f32>(b.heat, b.mass))) + nox_cbrt(b.heat)) + tanh(b.heat)) + (log((b.mass + 1.0f)) * 0.4342944819f);
    if nox_failed == 0u { out[nox_5] = nox_6; }
    let d = normalize(b.at);
    let e = cross(d, vec3<f32>(0.5f));
    let nox_7 = nox_index(nox_add_u32(n, 3u, 8u), arrayLength(&out), 9u);
    let nox_8 = (((dot(d, e) + length(b.at)) + e.x) + reflect(b.at, d).y) + lerp(b.at, e, 0.25f).z;
    if nox_failed == 0u { out[nox_7] = nox_8; }
    let mask = b.at > d;
    var v = (b.at.zxy * vec3<f32>(2.0f)) - clamp(b.at, vec3<f32>(-1.0f), vec3<f32>(1.0f));
    v.y = 4.0f;
    v = select(v, vec3<f32>(v[(i % 3u)] + 0.5f), vec3<u32>(0u, 1u, 2u) == vec3<u32>((i % 3u)));
    let nox_9 = nox_index(nox_add_u32(n, 4u, 10u), arrayLength(&out), 11u);
    if any(mask) {
        nox_10 = Vec_3_f32_sum(v);
    } else {
        nox_10 = Vec_3_f32_min(v);
    }
    let nox_14 = ((nox_10 + Vec_3_f32_max(v)) + select(0.0f, 1.0f, all(mask))) + (b.spin.x * b.spin.y);
    if nox_failed == 0u { out[nox_9] = nox_14; }
    let m = Mat4_f32_look_at((b.at + vec3<f32>(3.0f)), vec3<f32>(0.0f), vec3<f32>(0.0f, 1.0f, 0.0f));
    let p = Mat4_f32_perspective(1.0f, 1.5f, 0.1f, 100.0f);
    let q = Mat4_f32_mul(p, m);
    let w = Mat4_f32_transform(q, vec4<f32>(b.at.x, b.at.y, b.at.z, 1.0f));
    let nox_17 = nox_index(nox_add_u32(n, 5u, 12u), arrayLength(&out), 13u);
    let nox_18 = ((w.x + w.y) + w.z) + w.w;
    if nox_failed == 0u { out[nox_17] = nox_18; }
    let nox_19 = nox_index(nox_add_u32(n, 6u, 14u), arrayLength(&out), 15u);
    let nox_25 = Mat4_f32_determinant(m);
    let nox_22 = Mat4_f32_inverse(m);
    if nox_22.has {
        nox_23 = nox_22.value;
    } else {
        nox_23 = m;
    }
    let nox_24 = nox_23;
    let nox_26 = nox_25 + Mat4_f32_at(nox_24, 1u, 3u);
    if nox_failed == 0u { out[nox_19] = nox_26; }
    let nox_27 = nox_index(nox_add_u32(n, 7u, 22u), arrayLength(&out), 23u);
    let nox_28 = (f32(nox_i32_from_f32((b.heat * 3.0f), 24u)) + f32(nox_u32_from_f32(b.mass, 25u))) + f32((b.mass < b.heat));
    if nox_failed == 0u { out[nox_27] = nox_28; }
}

fn nox_body(nox_global: vec3<u32>) {
    floats(nox_global.x);
}

@compute @workgroup_size(8)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
