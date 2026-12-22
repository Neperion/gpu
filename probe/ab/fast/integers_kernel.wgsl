//== integers_kernel
// kernel 'integers_kernel' (tests/zz_show.nox:124), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;
const PRIMES = array<u32, 6>(2u, 3u, 5u, 7u, 11u, 13u);

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

fn nox_left_i32(a: i32, b: i32) -> i32 {
    return a - a / b * b;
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

fn nox_size_i32(x: i32) -> u32 {
    return select(u32(x), u32() - u32(x), x < i32());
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
    var nox_1: u32;
    var n = start;
    var steps = 0u;
    while (n != 1u) && (steps < 200u) {
        if (n % 2u) == 0u {
            nox_1 = n / 2u;
        } else {
            nox_1 = (n * 3u) + 1u;
        }
        n = nox_1;
        steps = steps + 1u;
    }
    return steps;
}

// kind_of (tests/zz_show.nox:19)
fn kind_of(x: u32) -> u32 {
    var nox_2: u32;
    if x < 8u {
        return 0u;
    }
    if (x % 4u) == 0u {
        nox_2 = 1u;
    } else {
        nox_2 = select(3u, 2u, ((x % 2u) == 1u));
    }
    return nox_2;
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
    let q = a / b;
    if (true && (nox_left_i32(a, b) != 0i)) && ((a < 0i) != (b < 0i)) {
        return q - 1i;
    }
    return q;
}

// modulo (std/math.nox:307)
fn modulo(a: i32, b: i32) -> i32 {
    let r = nox_left_i32(a, b);
    if (true && (r != 0i)) && ((r < 0i) != (b < 0i)) {
        return r + b;
    }
    return r;
}

// abs (std/math.nox:178)
fn abs_(x: i32) -> i32 {
    return select(x, -x, (x < 0i));
}

// integers (tests/zz_show.nox:52)
fn integers(i: u32) {
    var nox_15: bool;
    let x = (data[i] % 1000u) + 1u;
    let s = i32(x) - 500i;
    let at = i * 8u;
    out[at] = collatz(x) + cost(kind_of(i));
    out[(at + 1u)] = (bitcast<u32>((((s / 7i) * 3i) - nox_left_i32(s, 11i))) ^ (x << (i % 32u))) | ((~x >> 3u) & 3855u);
    var n = 0i;
    let nox_3 = i32((x % 20u));
    for (var k = 0i; k < nox_3; k++) {
        if k == 3i {
            continue;
        }
        if k > 12i {
            break;
        }
        n = n + (k * s);
    }
    let nox_6 = nox_every(nox_through_i32(s, (s + 9i)), 3u);
    for (var nox_5 = 0u; nox_5 < nox_6; nox_5++) {
        let k_2 = s + i32(nox_5) * 3i;
        n = n - k_2;
    }
    let nox_8 = nox_every(nox_between_i32(-4i, 5i), 2u);
    for (var nox_7 = 0u; nox_7 < nox_8; nox_7++) {
        let k_3 = (5i - 1i) - i32(nox_7) * 2i;
        n = (n * 2i) + k_3;
    }
    let nox_10 = nox_through_i32(0i, 3i);
    for (var nox_9 = 0u; nox_9 < nox_10; nox_9++) {
        let k_4 = 3i - i32(nox_9);
        n = n ^ k_4;
    }
    var low = 3i;
    while low < 1000 {
        low = (low * 7) - 5;
        if nox_left_i32(low, 11) == 4 {
            n = n + 1i;
        }
    }
    out[(at + 2u)] = bitcast<u32>(n);
    var t = 0u;
    for (var k_5 = 0u; k_5 < 6u; k_5++) {
        let p = PRIMES[k_5];
        if (p % 5u) == 0u {
            continue;
        } else if ((p % 5u) >= 1u && (p % 5u) <= 2u) {
            t = t + (p * k_5);
        } else {
            if k_5 > (i % 6u) {
                break;
            }
            t = t + 1000u;
        }
    }
    let nox_11 = x;
    let nox_13 = nox_every(6u, 2u);
    for (var nox_12 = 0u; nox_12 < nox_13; nox_12++) {
        let nox_14 = nox_12 * 2u;
        let k_6 = nox_11 + nox_12;
        nox_15 = false;
        switch PRIMES[nox_14] | 0u {
            case 2u: {
                t = t + k_6;
            }
            case 5u, 7u: {
                continue;
            }
            default: {
                nox_15 = true;
                break;
            }
        }
        if nox_15 {
            break;
        }
    }
    out[(at + 3u)] = t;
    out[(at + 4u)] = (countOneBits(x) + (countLeadingZeros(x) * 100u)) + (countTrailingZeros(x) * 10000u);
    out[(at + 5u)] = reverseBits(x) ^ u32(pack4xU8(unpack4xU8(u32(x)).wzyx));
    out[(at + 6u)] = bitcast<u32>(((((div_floor(s, 7i) * 1000i) + (modulo(s, 7i) * 10i)) + clamp(s, -5i, 5i)) + abs_(s)));
    let nox_17 = bitcast<u32>(nox_saturating_mul_i32(s, 9000000i)) ^ nox_saturating_sub_u32(x, 300u);
    let nox_16 = nox_checked_add_u32(x, 4294967040u);
    out[(at + 7u)] = (nox_17 ^ select(77u, nox_16.value, nox_16.has)) ^ (0u - x);
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    integers(nox_global.x);
}
