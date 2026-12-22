//== faulty
// kernel 'faulty' (tests/zz_show.nox:918), written by the Nox compiler

struct Fault {
    item: u32,
    how: u32,
    spare: u32,
    done: u32,
}
@group(0) @binding(0) var<storage, read_write> items: array<Fault>;

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

struct Line {
    from_: vec2<f32>,
    to: vec2<f32>,
}

struct Shape {
    tag_: u32,
    circle: f32,
    line: Line,
    count: u32,
    tag: i32,
}

// Set by a failed check (compiler/wgsl.nox).
@group(0) @binding(1) var<storage, read_write> nox_fault: NoxFault;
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

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_sub_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a - b;
    if any(a < b) { nox_fail(n); }
    return r;
}

fn nox_div_u32(a: u32, b: u32, n: u32) -> u32 {
    if any(b == u32()) { nox_fail(n); }
    return a / b;
}

fn nox_mul_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a * b;
    if any((b != u32()) & (a > u32(4294967295u) / b)) { nox_fail(n); }
    return r;
}

fn nox_shl_u32(a: u32, b: u32, n: u32) -> u32 {
    if any(b >= u32(32u)) { nox_fail(n); }
    return a << b;
}

fn nox_i32_from_u32(x: u32, n: u32) -> i32 {
    if any(x > u32(2147483647u)) { nox_fail(n); }
    return i32(x);
}

fn nox_size_i32(x: i32) -> u32 {
    return select(u32(x), u32() - u32(x), x < i32());
}

fn nox_mul_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a * b;
    if any((b != i32()) & (nox_size_i32(a) > select(u32(2147483647u), u32(2147483648u), (a < i32()) != (b < i32())) / nox_size_i32(b))) { nox_fail(n); }
    return r;
}

fn nox_sub_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a - b;
    if any(((a ^ b) & (a ^ r)) < i32()) { nox_fail(n); }
    return r;
}

fn nox_u32_from_i32(x: i32, n: u32) -> u32 {
    if any(x < i32()) { nox_fail(n); }
    return u32(x);
}

fn nox_unwrap_u32(x: nox_optional_u32, n: u32) -> u32 {
    if !x.has { nox_fail(n); }
    return x.value;
}

fn nox_neg_i32(a: i32, n: u32) -> i32 {
    if any(a == i32(-2147483647i - 1i)) { nox_fail(n); }
    return -a;
}

// shape_of (tests/zz_show.nox:287)
fn shape_of(x: u32) -> Shape {
    let n = x % 100u;
    switch x % 7u {
        case 0u: {
            return Shape(0u, f32(), Line(), u32(), i32());
        }
        case 1u: {
            return Shape(1u, f32(n), Line(), u32(), i32());
        }
        case 2u: {
            return Shape(2u, f32(n) * 0.5f, Line(), u32(), i32());
        }
        case 3u: {
            return Shape(3u, f32(), Line(vec2<f32>(f32(n), 1.0f), vec2<f32>(2.0f, f32(n))), u32(), i32());
        }
        case 4u, 5u: {
            return Shape(4u, f32(), Line(), n, i32());
        }
        default: {
            return Shape(5u, f32(), Line(), u32(), nox_neg_i32(i32(n), 22u));
        }
    }
}

fn nox_body(nox_global: vec3<u32>) {
    var nox_7: nox_optional_u32;
    var nox_17: bool;
    if nox_global.x >= arrayLength(&items) {
        return;
    }
    let nox_1 = nox_index(nox_global.x, arrayLength(&items), 1u);
    if nox_failed == 0u { items[nox_1].spare = 1u; }
    switch items[nox_1].how {
        case 1u: {
            let nox_2 = items[nox_index(nox_add_u32(items[nox_1].item, 1000u, 2u), arrayLength(&items), 3u)].item;
            if nox_failed == 0u { items[nox_1].spare = nox_2; }
        }
        case 2u: {
            let nox_3 = nox_add_u32(items[nox_1].item, 4294967280u, 4u);
            if nox_failed == 0u { items[nox_1].spare = nox_3; }
        }
        case 3u: {
            let nox_4 = nox_div_u32(5u, nox_sub_u32(items[nox_1].item, items[nox_1].item, 5u), 6u);
            if nox_failed == 0u { items[nox_1].spare = nox_4; }
        }
        case 4u: {
            let nox_5 = nox_shl_u32(1u, nox_mul_u32(items[nox_1].item, 40u, 7u), 8u);
            if nox_failed == 0u { items[nox_1].spare = nox_5; }
        }
        case 5u: {
            let nox_6 = nox_u32_from_i32(nox_sub_i32(3i, nox_mul_i32(nox_i32_from_u32(items[nox_1].item, 9u), 100i, 10u), 11u), 12u);
            if nox_failed == 0u { items[nox_1].spare = nox_6; }
        }
        case 6u: {
            if !(items[nox_1].item == 0u) { nox_fail(13u); }
        }
        case 7u: {
            nox_fail(14u);
        }
        case 8u: {
            if items[nox_1].item > 0u {
                nox_7 = nox_optional_u32();
            } else {
                nox_7 = nox_optional_u32(true, 1u);
            }
            let none = nox_7;
            let nox_8 = nox_unwrap_u32(none, 15u);
            if nox_failed == 0u { items[nox_1].spare = nox_8; }
        }
        case 9u: {
            while nox_failed == 0u {
                let nox_9 = items[nox_index(nox_add_u32(items[nox_1].item, 5000u, 16u), arrayLength(&items), 17u)].how;
                if nox_failed == 0u { items[nox_1].spare = nox_9; }
            }
        }
        case 10u: {
            let nox_10 = nox_add_u32((items[nox_1].item % 100u), 4294967280u, 18u);
            if nox_failed == 0u { items[nox_1].spare = nox_10; }
        }
        case 11u: {
            let nox_11 = nox_mul_u32((items[nox_1].item % 100u), 268435456u, 19u);
            if nox_failed == 0u { items[nox_1].spare = nox_11; }
        }
        case 12u: {
            let nox_12 = bitcast<u32>(nox_mul_i32(i32((items[nox_1].item % 100u)), -268435456i, 20u));
            if nox_failed == 0u { items[nox_1].spare = nox_12; }
        }
        case 13u: {
            let nox_13 = bitcast<u32>(nox_sub_i32(-2147483647i, i32((items[nox_1].item % 100u)), 21u));
            if nox_failed == 0u { items[nox_1].spare = nox_13; }
        }
        case 14u: {
            let nox_14 = shape_of(items[nox_1].item);
            if nox_14.tag_ != 4u { nox_fail(23u); }
            let nox_15 = nox_14.count;
            if nox_failed == 0u { items[nox_1].spare = nox_15; }
        }
        case 15u: {
            while nox_failed == 0u {
                nox_17 = false;
                for (var k = 0u; k < 100u && nox_failed == 0u; k++) {
                    if items[nox_index(nox_add_u32(nox_add_u32(items[nox_1].item, k, 24u), 5000u, 25u), arrayLength(&items), 26u)].how != 90u {
                        {
                            if nox_failed == 0u { items[nox_1].spare = 7u; }
                        }
                        nox_17 = true;
                        break;
                    }
                }
                if nox_17 {
                    continue;
                }
                {
                    if nox_failed == 0u { items[nox_1].spare = 7u; }
                }
            }
        }
        default: {
        }
    }
    if nox_failed == 0u { items[nox_1].done = 1u; }
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
