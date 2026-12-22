//== places_kernel
// kernel 'places_kernel' (tests/zz_show.nox:278), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

struct Held {
    @size(16) at: vec3<i32>,
    pairs: array<vec2<u32>, 2>,
    @size(16) seen: array<u32, 3>,
}

fn nox_left_i32(a: i32, b: i32) -> i32 {
    return a - a / b * b;
}

fn nox_left_vec3i32(a: vec3<i32>, b: vec3<i32>) -> vec3<i32> {
    return a - a / b * b;
}

// keep (tests/zz_show.nox:245)
fn keep(h: ptr<function, Held>, k: u32, x: u32) {
    var nox_5 = (*h).seen;
    nox_5[(k % 3u)] = (*h).seen[(k % 3u)] + x;
    (*h).seen = nox_5;
    (*h).at = select((*h).at, vec3<i32>((*h).at[(k % 3u)] - i32((x % 100u))), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
}

// places (tests/zz_show.nox:250)
fn places(i: u32) {
    let nox_1 = i * 8u;
    let nox_2 = arrayLength(&out) - nox_1;
    var held = Held(vec3<i32>(-1i, 50i, i32(i)), array<vec2<u32>, 2>(vec2<u32>(4u, 5u), vec2<u32>(6u, i)), array<u32, 3>(1u, 2u, 3u));
    var many = array<Held, 2>(held, held);
    var v = vec4<u32>(7u, 8u, 9u, i);
    var rows = array<vec3<u32>, 3>(vec3<u32>(1u, 2u, 3u), vec3<u32>(4u, 5u, 6u), vec3<u32>(7u, 8u, i));
    let nox_3 = data[i] % 9u;
    for (var k = 0u; k < nox_3; k++) {
        let x = data[(i + k)] % 1000u;
        keep(&held, (i + k), x);
        var nox_6 = held.pairs;
        nox_6[((i + k) % 2u)] = select(held.pairs[((i + k) % 2u)], vec2<u32>(x), vec2<u32>(0u, 1u) == vec2<u32>((k % 2u)));
        held.pairs = nox_6;
        many[(k % 2u)].seen[((i + k) % 3u)] = x;
        many[((i + k) % 2u)].at = select(many[((i + k) % 2u)].at, vec3<i32>(many[((i + k) % 2u)].at[(k % 3u)] - i32(x)), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
        many[((i + k) % 2u)].at = select(many[((i + k) % 2u)].at, vec3<i32>(nox_left_i32(many[((i + k) % 2u)].at[(k % 3u)], 77i)), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
        v = select(v, vec4<u32>(v[((k * i) % 4u)] + x), vec4<u32>(0u, 1u, 2u, 3u) == vec4<u32>(((k * i) % 4u)));
        rows[((i + k) % 3u)] = select(rows[((i + k) % 3u)], vec3<u32>(x), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
    }
    out[nox_1] = ((held.seen[0u] * 3u) + (held.seen[1u] * 5u)) + (held.seen[2u] * 7u);
    out[nox_1 + 1u] = bitcast<u32>((((held.at.x * 3i) + (held.at.y * 5i)) + (held.at.z * 7i)));
    out[nox_1 + 2u] = (((held.pairs[0u].x * 3u) + (held.pairs[0u].y * 5u)) + (held.pairs[1u].x * 7u)) + (held.pairs[1u].y * 11u);
    out[nox_1 + 3u] = ((((many[0u].seen[0u] + (many[0u].seen[1u] * 3u)) + (many[0u].seen[2u] * 5u)) + (many[1u].seen[0u] * 7u)) + (many[1u].seen[1u] * 11u)) + (many[1u].seen[2u] * 13u);
    let parts = vec3<i32>(13i, -7i, (i32(i) + 1i));
    let left = nox_left_vec3i32(((many[0u].at * vec3<i32>(9i)) - many[1u].at), parts);
    out[nox_1 + 4u] = bitcast<u32>((((left.x * 3i) + (left.y * 5i)) + (left.z * 7i)));
    out[nox_1 + 5u] = ((v.x + (v.y * 3u)) + (v.z * 5u)) + (v.w * 7u);
    out[nox_1 + 6u] = (((rows[0u].x + (rows[0u].y * 3u)) + (rows[0u].z * 5u)) + (rows[1u].x * 7u)) + (rows[1u].y * 11u);
    out[nox_1 + 7u] = ((rows[1u].z + (rows[2u].x * 3u)) + (rows[2u].y * 5u)) + (rows[2u].z * 7u);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    places(nox_global.x);
}
