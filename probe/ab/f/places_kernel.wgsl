//== places_kernel
// kernel 'places_kernel' (tests/zz_show.nox:278), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

struct Held {
    @size(16) at: vec3<i32>,
    pairs: array<vec2<u32>, 2>,
    @size(16) seen: array<u32, 3>,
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

fn nox_mul_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a * b;
    if any((b != u32()) & (a > u32(4294967295u) / b)) { nox_fail(n); }
    return r;
}

fn nox_slice(lo: u32, hi: u32, len: u32, n: u32) -> u32 {
    if lo <= hi && hi <= len { return hi - lo; }
    nox_fail(n);
    return 0u;
}

fn nox_i32_from_u32(x: u32, n: u32) -> i32 {
    if any(x > u32(2147483647u)) { nox_fail(n); }
    return i32(x);
}

fn nox_index(i: u32, len: u32, n: u32) -> u32 {
    if i < len { return i; }
    nox_fail(n);
    return 0u;
}

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_sub_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a - b;
    if any(((a ^ b) & (a ^ r)) < i32()) { nox_fail(n); }
    return r;
}

fn nox_left_i32(a: i32, b: i32) -> i32 {
    return a - a / b * b;
}

fn nox_size_i32(x: i32) -> u32 {
    return select(u32(x), u32() - u32(x), x < i32());
}

fn nox_mul_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a * b;
    if any((b != i32()) & (nox_size_i32(a) > select(u32(2147483647u), u32(2147483648u), (a < i32()) != (b < i32())) / nox_size_i32(b))) { nox_fail(n); }
    return r;
}

fn nox_add_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a + b;
    if any(((a ^ r) & (b ^ r)) < i32()) { nox_fail(n); }
    return r;
}

fn nox_size_vec3i32(x: vec3<i32>) -> vec3<u32> {
    return select(vec3<u32>(x), vec3<u32>() - vec3<u32>(x), x < vec3<i32>());
}

fn nox_mul_vec3i32(a: vec3<i32>, b: vec3<i32>, n: u32) -> vec3<i32> {
    let r = a * b;
    if any((b != vec3<i32>()) & (nox_size_vec3i32(a) > select(vec3<u32>(2147483647u), vec3<u32>(2147483648u), (a < vec3<i32>()) != (b < vec3<i32>())) / nox_size_vec3i32(b))) { nox_fail(n); }
    return r;
}

fn nox_sub_vec3i32(a: vec3<i32>, b: vec3<i32>, n: u32) -> vec3<i32> {
    let r = a - b;
    if any(((a ^ b) & (a ^ r)) < vec3<i32>()) { nox_fail(n); }
    return r;
}

fn nox_rem_vec3i32(a: vec3<i32>, b: vec3<i32>, n: u32) -> vec3<i32> {
    if any(b == vec3<i32>()) { nox_fail(n); }
    return a - a / b * b;
}

// keep (tests/zz_show.nox:245)
fn keep(h: ptr<function, Held>, k: u32, x: u32) {
    var nox_6 = (*h).seen;
    nox_6[(k % 3u)] = nox_add_u32((*h).seen[(k % 3u)], x, 9u);
    (*h).seen = nox_6;
    (*h).at = select((*h).at, vec3<i32>(nox_sub_i32((*h).at[(k % 3u)], i32((x % 100u)), 10u)), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
}

// places (tests/zz_show.nox:250)
fn places(i: u32) {
    let nox_1 = nox_mul_u32(i, 8u, 1u);
    let nox_2 = nox_slice(nox_1, arrayLength(&out), arrayLength(&out), 2u);
    let nox_3 = nox_slice(0u, 8u, nox_2, 3u);
    var held = Held(vec3<i32>(-1i, 50i, nox_i32_from_u32(i, 4u)), array<vec2<u32>, 2>(vec2<u32>(4u, 5u), vec2<u32>(6u, i)), array<u32, 3>(1u, 2u, 3u));
    var many = array<Held, 2>(held, held);
    var v = vec4<u32>(7u, 8u, 9u, i);
    var rows = array<vec3<u32>, 3>(vec3<u32>(1u, 2u, 3u), vec3<u32>(4u, 5u, 6u), vec3<u32>(7u, 8u, i));
    let nox_4 = data[nox_index(i, arrayLength(&data), 5u)] % 9u;
    for (var k = 0u; k < nox_4 && nox_failed == 0u; k++) {
        let x = data[nox_index(nox_add_u32(i, k, 6u), arrayLength(&data), 7u)] % 1000u;
        keep(&held, nox_add_u32(i, k, 8u), x);
        var nox_7 = held.pairs;
        nox_7[(nox_add_u32(i, k, 11u) % 2u)] = select(held.pairs[(nox_add_u32(i, k, 11u) % 2u)], vec2<u32>(x), vec2<u32>(0u, 1u) == vec2<u32>((k % 2u)));
        held.pairs = nox_7;
        many[(k % 2u)].seen[(nox_add_u32(i, k, 12u) % 3u)] = x;
        let nox_8 = nox_add_u32(i, k, 13u) % 2u;
        many[nox_8].at = select(many[nox_8].at, vec3<i32>(nox_sub_i32(many[nox_8].at[(k % 3u)], i32(x), 14u)), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
        let nox_9 = nox_add_u32(i, k, 15u) % 2u;
        many[nox_9].at = select(many[nox_9].at, vec3<i32>(nox_left_i32(many[nox_9].at[(k % 3u)], 77i)), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
        let nox_10 = nox_mul_u32(k, i, 16u) % 4u;
        v = select(v, vec4<u32>(nox_add_u32(v[nox_10], x, 17u)), vec4<u32>(0u, 1u, 2u, 3u) == vec4<u32>(nox_10));
        rows[(nox_add_u32(i, k, 18u) % 3u)] = select(rows[(nox_add_u32(i, k, 18u) % 3u)], vec3<u32>(x), vec3<u32>(0u, 1u, 2u) == vec3<u32>((k % 3u)));
    }
    let nox_11 = nox_index(0u, nox_3, 19u);
    let nox_12 = nox_add_u32(nox_add_u32(nox_mul_u32(held.seen[0u], 3u, 20u), nox_mul_u32(held.seen[1u], 5u, 21u), 22u), nox_mul_u32(held.seen[2u], 7u, 23u), 24u);
    if nox_failed == 0u { out[nox_1 + nox_11] = nox_12; }
    let nox_13 = nox_index(1u, nox_3, 25u);
    let nox_14 = bitcast<u32>(nox_add_i32(nox_add_i32(nox_mul_i32(held.at.x, 3i, 26u), nox_mul_i32(held.at.y, 5i, 27u), 28u), nox_mul_i32(held.at.z, 7i, 29u), 30u));
    if nox_failed == 0u { out[nox_1 + nox_13] = nox_14; }
    let nox_15 = nox_index(2u, nox_3, 31u);
    let nox_16 = nox_add_u32(nox_add_u32(nox_add_u32(nox_mul_u32(held.pairs[0u].x, 3u, 32u), nox_mul_u32(held.pairs[0u].y, 5u, 33u), 34u), nox_mul_u32(held.pairs[1u].x, 7u, 35u), 36u), nox_mul_u32(held.pairs[1u].y, 11u, 37u), 38u);
    if nox_failed == 0u { out[nox_1 + nox_15] = nox_16; }
    let nox_17 = nox_index(3u, nox_3, 39u);
    let nox_18 = nox_add_u32(nox_add_u32(nox_add_u32(nox_add_u32(nox_add_u32(many[0u].seen[0u], nox_mul_u32(many[0u].seen[1u], 3u, 40u), 41u), nox_mul_u32(many[0u].seen[2u], 5u, 42u), 43u), nox_mul_u32(many[1u].seen[0u], 7u, 44u), 45u), nox_mul_u32(many[1u].seen[1u], 11u, 46u), 47u), nox_mul_u32(many[1u].seen[2u], 13u, 48u), 49u);
    if nox_failed == 0u { out[nox_1 + nox_17] = nox_18; }
    let parts = vec3<i32>(13i, -7i, nox_add_i32(nox_i32_from_u32(i, 50u), 1i, 51u));
    let left = nox_rem_vec3i32(nox_sub_vec3i32(nox_mul_vec3i32(many[0u].at, vec3<i32>(9i), 52u), many[1u].at, 53u), parts, 54u);
    let nox_19 = nox_index(4u, nox_3, 55u);
    let nox_20 = bitcast<u32>(nox_add_i32(nox_add_i32(nox_mul_i32(left.x, 3i, 56u), nox_mul_i32(left.y, 5i, 57u), 58u), nox_mul_i32(left.z, 7i, 59u), 60u));
    if nox_failed == 0u { out[nox_1 + nox_19] = nox_20; }
    let nox_21 = nox_index(5u, nox_3, 61u);
    let nox_22 = nox_add_u32(nox_add_u32(nox_add_u32(v.x, nox_mul_u32(v.y, 3u, 62u), 63u), nox_mul_u32(v.z, 5u, 64u), 65u), nox_mul_u32(v.w, 7u, 66u), 67u);
    if nox_failed == 0u { out[nox_1 + nox_21] = nox_22; }
    let nox_23 = nox_index(6u, nox_3, 68u);
    let nox_24 = nox_add_u32(nox_add_u32(nox_add_u32(nox_add_u32(rows[0u].x, nox_mul_u32(rows[0u].y, 3u, 69u), 70u), nox_mul_u32(rows[0u].z, 5u, 71u), 72u), nox_mul_u32(rows[1u].x, 7u, 73u), 74u), nox_mul_u32(rows[1u].y, 11u, 75u), 76u);
    if nox_failed == 0u { out[nox_1 + nox_23] = nox_24; }
    let nox_25 = nox_index(7u, nox_3, 77u);
    let nox_26 = nox_add_u32(nox_add_u32(nox_add_u32(rows[1u].z, nox_mul_u32(rows[2u].x, 3u, 78u), 79u), nox_mul_u32(rows[2u].y, 5u, 80u), 81u), nox_mul_u32(rows[2u].z, 7u, 82u), 83u);
    if nox_failed == 0u { out[nox_1 + nox_25] = nox_26; }
}

fn nox_body(nox_global: vec3<u32>) {
    places(nox_global.x);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
