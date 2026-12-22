//== integers_kernel
// kernel 'integers_kernel' (tests/zz_show.nox:124), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;
const PRIMES = array<u32, 6>(2u, 3u, 5u, 7u, 11u, 13u);

struct nox_optional_u32 {
    has: bool,
    value: u32,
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

fn nox_sub_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a - b;
    if any(((a ^ b) & (a ^ r)) < i32()) { nox_fail(n); }
    return r;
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

fn nox_size_i32(x: i32) -> u32 {
    return select(u32(x), u32() - u32(x), x < i32());
}

fn nox_mul_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a * b;
    if any((b != i32()) & (nox_size_i32(a) > select(u32(2147483647u), u32(2147483648u), (a < i32()) != (b < i32())) / nox_size_i32(b))) { nox_fail(n); }
    return r;
}

fn nox_left_i32(a: i32, b: i32) -> i32 {
    return a - a / b * b;
}

fn nox_shl_u32(a: u32, b: u32, n: u32) -> u32 {
    if any(b >= u32(32u)) { nox_fail(n); }
    return a << b;
}

fn nox_add_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a + b;
    if any(((a ^ r) & (b ^ r)) < i32()) { nox_fail(n); }
    return r;
}

fn nox_through_i32(lo: i32, hi: i32) -> u32 {
    if lo <= hi { return u32(hi - lo) + 1u; }
    return 0u;
}

fn nox_every(n: u32, by: u32) -> u32 {
    if n == 0u { return 0u; }
    return (n - 1u) / by + 1u;
}

fn nox_between_i32(lo: i32, hi: i32) -> u32 {
    if lo < hi { return u32(hi - lo); }
    return 0u;
}

fn nox_div_i32(a: i32, b: i32, n: u32, m: u32) -> i32 {
    if any(b == i32()) { nox_fail(n); }
    if any((b == i32(-1i)) & (a == i32(-2147483647i - 1i))) { nox_fail(m); }
    return a / b;
}

fn nox_rem_i32(a: i32, b: i32, n: u32) -> i32 {
    if any(b == i32()) { nox_fail(n); }
    return a - a / b * b;
}

fn nox_neg_i32(a: i32, n: u32) -> i32 {
    if any(a == i32(-2147483647i - 1i)) { nox_fail(n); }
    return -a;
}

fn nox_saturating_mul_i32(a: i32, b: i32) -> i32 {
    let r = a * b;
    if any((b != i32()) & (nox_size_i32(a) > select(u32(2147483647u), u32(2147483648u), (a < i32()) != (b < i32())) / nox_size_i32(b))) { return select(-2147483647i - 1i, 2147483647i, (a < 0i) == (b < 0i)); }
    return r;
}

fn nox_saturating_sub_u32(a: u32, b: u32) -> u32 {
    let r = a - b;
    if any(a < b) { return 0u; }
    return r;
}

fn nox_checked_add_u32(a: u32, b: u32) -> nox_optional_u32 {
    let r = a + b;
    if any(b > ~a) { return nox_optional_u32(); }
    return nox_optional_u32(true, r);
}

// collatz (tests/zz_show.nox:40)
fn collatz(start: u32) -> u32 {
    var nox_2: u32;
    var n = start;
    var steps = 0u;
    while nox_failed == 0u && ((n != 1u) && (steps < 200u)) {
        if (n % 2u) == 0u {
            nox_2 = n / 2u;
        } else {
            nox_2 = (n * 3u) + 1u;
        }
        n = nox_2;
        steps = nox_add_u32(steps, 1u, 5u);
    }
    return steps;
}

// kind_of (tests/zz_show.nox:19)
fn kind_of(x: u32) -> u32 {
    var nox_3: u32;
    if x < 8u {
        return 0u;
    }
    if (x % 4u) == 0u {
        nox_3 = 1u;
    } else {
        nox_3 = select(3u, 2u, ((x % 2u) == 1u));
    }
    return nox_3;
}

// cost (tests/zz_show.nox:26)
fn cost(k: u32) -> u32 {
    switch k {
        case 0u: {
            return 1u;
        }
        case 1u, 2u: {
            return 20u;
        }
        case 3u, default: {
            return 300u;
        }
    }
}

// div_floor (std/math.nox:280)
fn div_floor(a: i32, b: i32) -> i32 {
    let q = nox_div_i32(a, b, 40u, 41u);
    if (true && (nox_rem_i32(a, b, 42u) != 0i)) && ((a < 0i) != (b < 0i)) {
        return nox_sub_i32(q, 1i, 43u);
    }
    return q;
}

// modulo (std/math.nox:307)
fn modulo(a: i32, b: i32) -> i32 {
    let r = nox_rem_i32(a, b, 45u);
    if (true && (r != 0i)) && ((r < 0i) != (b < 0i)) {
        return nox_add_i32(r, b, 46u);
    }
    return r;
}

// abs (std/math.nox:178)
fn abs_(x: i32) -> i32 {
    var nox_30: i32;
    if x < 0i {
        nox_30 = nox_neg_i32(x, 50u);
    } else {
        nox_30 = x;
    }
    return nox_30;
}

// integers (tests/zz_show.nox:52)
fn integers(i: u32) {
    var nox_22: bool;
    let x = (data[nox_index(i, arrayLength(&data), 1u)] % 1000u) + 1u;
    let s = nox_sub_i32(i32(x), 500i, 2u);
    let at = nox_mul_u32(i, 8u, 3u);
    let nox_1 = nox_index(at, arrayLength(&out), 4u);
    let nox_4 = nox_add_u32(collatz(x), cost(kind_of(i)), 6u);
    if nox_failed == 0u { out[nox_1] = nox_4; }
    let nox_5 = nox_index(nox_add_u32(at, 1u, 7u), arrayLength(&out), 8u);
    let nox_6 = (bitcast<u32>(nox_sub_i32(nox_mul_i32((s / 7i), 3i, 9u), nox_left_i32(s, 11i), 10u)) ^ nox_shl_u32(x, (i % 32u), 11u)) | ((~x >> 3u) & 3855u);
    if nox_failed == 0u { out[nox_5] = nox_6; }
    var n = 0i;
    let nox_7 = i32((x % 20u));
    for (var k = 0i; k < nox_7 && nox_failed == 0u; k++) {
        if k == 3i {
            continue;
        }
        if k > 12i {
            break;
        }
        n = nox_add_i32(n, nox_mul_i32(k, s, 12u), 13u);
    }
    let nox_9 = nox_add_i32(s, 9i, 14u);
    let nox_11 = nox_every(nox_through_i32(s, nox_9), 3u);
    for (var nox_10 = 0u; nox_10 < nox_11 && nox_failed == 0u; nox_10++) {
        let k_2 = s + i32(nox_10) * 3i;
        n = nox_sub_i32(n, k_2, 15u);
    }
    let nox_13 = nox_every(nox_between_i32(-4i, 5i), 2u);
    for (var nox_12 = 0u; nox_12 < nox_13 && nox_failed == 0u; nox_12++) {
        let k_3 = (5i - 1i) - i32(nox_12) * 2i;
        n = nox_add_i32(nox_mul_i32(n, 2i, 16u), k_3, 17u);
    }
    let nox_15 = nox_through_i32(0i, 3i);
    for (var nox_14 = 0u; nox_14 < nox_15 && nox_failed == 0u; nox_14++) {
        let k_4 = 3i - i32(nox_14);
        n = n ^ k_4;
    }
    var low = 3i;
    while nox_failed == 0u && (low < 1000) {
        low = nox_sub_i32(nox_mul_i32(low, 7, 18u), 5, 19u);
        if nox_left_i32(low, 11) == 4 {
            n = nox_add_i32(n, 1i, 20u);
        }
    }
    let nox_16 = nox_index(nox_add_u32(at, 2u, 21u), arrayLength(&out), 22u);
    let nox_17 = bitcast<u32>(n);
    if nox_failed == 0u { out[nox_16] = nox_17; }
    var t = 0u;
    for (var k_5 = 0u; k_5 < 6u && nox_failed == 0u; k_5++) {
        let p = PRIMES[k_5];
        if (p % 5u) == 0u {
            continue;
        } else if ((p % 5u) >= 1u && (p % 5u) <= 2u) {
            t = nox_add_u32(t, nox_mul_u32(p, k_5, 23u), 24u);
        } else {
            if k_5 > (i % 6u) {
                break;
            }
            t = nox_add_u32(t, 1000u, 25u);
        }
    }
    let nox_18 = x;
    let nox_20 = nox_every(6u, 2u);
    for (var nox_19 = 0u; nox_19 < nox_20 && nox_failed == 0u; nox_19++) {
        let nox_21 = nox_19 * 2u;
        let k_6 = nox_add_u32(nox_18, nox_19, 26u);
        nox_22 = false;
        switch PRIMES[nox_21] | 0u {
            case 2u: {
                t = nox_add_u32(t, k_6, 27u);
            }
            case 5u, 7u: {
                continue;
            }
            default: {
                nox_22 = true;
                break;
            }
        }
        if nox_22 {
            break;
        }
    }
    let nox_23 = nox_index(nox_add_u32(at, 3u, 28u), arrayLength(&out), 29u);
    let nox_24 = t;
    if nox_failed == 0u { out[nox_23] = nox_24; }
    let nox_25 = nox_index(nox_add_u32(at, 4u, 30u), arrayLength(&out), 31u);
    let nox_26 = nox_add_u32(nox_add_u32(countOneBits(x), nox_mul_u32(countLeadingZeros(x), 100u, 32u), 33u), nox_mul_u32(countTrailingZeros(x), 10000u, 34u), 35u);
    if nox_failed == 0u { out[nox_25] = nox_26; }
    let nox_27 = nox_index(nox_add_u32(at, 5u, 36u), arrayLength(&out), 37u);
    let nox_28 = reverseBits(x) ^ u32(pack4xU8(unpack4xU8(u32(x)).wzyx));
    if nox_failed == 0u { out[nox_27] = nox_28; }
    let nox_29 = nox_index(nox_add_u32(at, 6u, 38u), arrayLength(&out), 39u);
    let nox_31 = bitcast<u32>(nox_add_i32(nox_add_i32(nox_add_i32(nox_mul_i32(div_floor(s, 7i), 1000i, 44u), nox_mul_i32(modulo(s, 7i), 10i, 47u), 48u), clamp(s, -5i, 5i), 49u), abs_(s), 51u));
    if nox_failed == 0u { out[nox_29] = nox_31; }
    let nox_32 = nox_index(nox_add_u32(at, 7u, 52u), arrayLength(&out), 53u);
    let nox_34 = bitcast<u32>(nox_saturating_mul_i32(s, 9000000i)) ^ nox_saturating_sub_u32(x, 300u);
    let nox_33 = nox_checked_add_u32(x, 4294967040u);
    let nox_35 = (nox_34 ^ select(77u, nox_33.value, nox_33.has)) ^ (0u - x);
    if nox_failed == 0u { out[nox_32] = nox_35; }
}

fn nox_body(nox_global: vec3<u32>) {
    integers(nox_global.x);
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
