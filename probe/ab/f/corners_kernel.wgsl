//== corners_kernel
// kernel 'corners_kernel' (tests/zz_show.nox:833), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

struct nox_tuple_u32_i32 {
    i0: u32,
    i1: i32,
}

struct Low {
    tag: u32,
    large: u32,
}

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

struct Step {
    tag: u32,
    turn: i32,
    both: nox_tuple_u32_i32,
    row: array<u32, 3>,
    inner: Low,
    maybe: nox_optional_u32,
}
var<workgroup> held_steps: array<Step, 16>;
const STEPS = array<Step, 8>(Step(0u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32()), Step(1u, -3i, nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32()), Step(2u, i32(), nox_tuple_u32_i32(7u, -8i), array<u32, 3>(), Low(), nox_optional_u32()), Step(3u, i32(), nox_tuple_u32_i32(), array<u32, 3>(1u, 2u, 3u), Low(), nox_optional_u32()), Step(4u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(1u, 6u), nox_optional_u32()), Step(5u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32(true, 9u)), Step(4u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(0u, u32()), nox_optional_u32()), Step(5u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32()));

struct Result_Low_u32 {
    tag: u32,
    ok: u32,
    err: Low,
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

fn nox_index(i: u32, len: u32, n: u32) -> u32 {
    if i < len { return i; }
    nox_fail(n);
    return 0u;
}

fn nox_size_i32(x: i32) -> u32 {
    return select(u32(x), u32() - u32(x), x < i32());
}

fn nox_mul_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a * b;
    if any((b != i32()) & (nox_size_i32(a) > select(u32(2147483647u), u32(2147483648u), (a < i32()) != (b < i32())) / nox_size_i32(b))) { nox_fail(n); }
    return r;
}

fn nox_i32_from_u32(x: u32, n: u32) -> i32 {
    if any(x > u32(2147483647u)) { nox_fail(n); }
    return i32(x);
}

fn nox_add_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a + b;
    if any(((a ^ r) & (b ^ r)) < i32()) { nox_fail(n); }
    return r;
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

fn nox_sub_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a - b;
    if any(((a ^ b) & (a ^ r)) < i32()) { nox_fail(n); }
    return r;
}

fn nox_left_i32(a: i32, b: i32) -> i32 {
    return a - a / b * b;
}

// worth (tests/zz_show.nox:641)
fn worth(s: Step) -> i32 {
    switch s.tag | 0u {
        case 0u: {
            return 1i;
        }
        case 1u: {
            let t = s.turn;
            return nox_mul_i32(t, 2i, 5u);
        }
        case 2u: {
            let b = s.both;
            let n = b.i0;
            let t_2 = b.i1;
            return nox_add_i32(nox_i32_from_u32(n, 6u), nox_mul_i32(t_2, 100i, 7u), 8u);
        }
        case 3u: {
            var r = s.row;
            var sum = 0u;
            for (var nox_6 = 0u; nox_6 < 3u; nox_6++) {
                let x = r[nox_6];
                sum = nox_add_u32(nox_mul_u32(sum, 10u, 9u), x, 10u);
            }
            return nox_i32_from_u32(sum, 11u);
        }
        case 4u: {
            let l = s.inner;
            return nox_i32_from_u32(select(50u, l.large, (l.tag == 1u)), 12u);
        }
        case 5u, default: {
            let m = s.maybe;
            return nox_i32_from_u32(select(60u, m.value, m.has), 13u);
        }
    }
}

// half (tests/zz_show.nox:356)
fn half(x: u32) -> Result_Low_u32 {
    if (x % 2u) == 1u {
        return Result_Low_u32(1u, u32(), Low(0u, u32()));
    }
    if x > 900u {
        return Result_Low_u32(1u, u32(), Low(1u, x));
    }
    return Result_Low_u32(0u, x / 2u, Low());
}

// counted (tests/zz_show.nox:677)
fn counted(x: u32, runs: ptr<function, u32>) -> Result_Low_u32 {
    (*runs) = nox_add_u32((*runs), 1u, 21u);
    let nox_13 = half(x);
    if nox_13.tag != 0u {
        return nox_13;
    }
    return Result_Low_u32(0u, nox_13.ok, Low());
}

// twice (tests/zz_show.nox:670)
fn twice(x: u32, runs: ptr<function, u32>) -> Result_Low_u32 {
    var nox_14: Result_Low_u32;
    var nox_16: Result_Low_u32;
    var nox_15 = (x > 10u);
    if nox_15 {
        nox_14 = counted(x, runs);
        if nox_14.tag != 0u {
            return nox_14;
        }
        nox_15 = ((nox_14.ok % 2u) == 0u);
    }
    var nox_17 = nox_15;
    if nox_17 {
        nox_16 = counted(nox_add_u32(x, 2u, 22u), runs);
        if nox_16.tag != 0u {
            return nox_16;
        }
        nox_17 = (nox_16.ok > 9u);
    }
    if nox_17 {
        return Result_Low_u32(0u, nox_add_u32(1000u, (*runs), 23u), Low());
    }
    return Result_Low_u32(0u, *runs, Low());
}

// wander (tests/zz_show.nox:684)
fn wander(x: u32) -> u32 {
    var nox_24: bool;
    var nox_25: bool;
    var n = 0u;
    var k = x;
    while k < nox_add_u32(x, 40u, 26u) {
        k = nox_add_u32(k, 1u, 27u);
        let nox_23 = data[nox_index(k, arrayLength(&data), 28u)] % 100u;
        if (nox_23 >= 0u && nox_23 < 5u) {
            {
                n = nox_add_u32(n, 1u, 29u);
            }
            break;
        } else if (nox_23 >= 5u && nox_23 <= 30u) {
            {
                n = nox_add_u32(n, 1u, 30u);
            }
            continue;
        } else if nox_23 == 31u || nox_23 == 33u || nox_23 == 35u {
            let odd = nox_23;
            n = nox_add_u32(n, odd, 31u);
        } else {
            {
                n = nox_add_u32(n, 1u, 32u);
            }
            break;
        }
        nox_24 = false;
        nox_25 = false;
        loop {
            if (data[nox_index(k, arrayLength(&data), 33u)] % 3u) == 0u {
                {
                    k = nox_add_u32(k, 1u, 34u);
                }
                {
                    n = nox_add_u32(n, 1u, 35u);
                }
                nox_24 = true;
                break;
            }
            n = nox_add_u32(n, 10u, 36u);
            if n > 300u {
                {
                    k = nox_add_u32(k, 1u, 37u);
                }
                {
                    n = nox_add_u32(n, 1u, 38u);
                }
                nox_25 = true;
                break;
            }
            {
                k = nox_add_u32(k, 1u, 39u);
            }
        }
        if nox_24 {
            continue;
        }
        if nox_25 {
            break;
        }
        {
            n = nox_add_u32(n, 1u, 40u);
        }
    }
    let left = x % 6u;
    var nox_26 = left;
    loop {
        if nox_26 == 0u {
        } else if nox_26 == 1u || nox_26 == 2u {
            let few = nox_26;
            n = nox_add_u32(n, nox_mul_u32(few, 1000u, 41u), 42u);
            let nox_27 = nox_sub_u32(few, 1u, 43u);
            nox_26 = nox_27;
            continue;
        } else if (nox_26 >= 3u && nox_26 < 100u) {
            let many = nox_26;
            n = nox_add_u32(n, 10000u, 44u);
            if (n % 2u) == 0u {
                break;
            }
            let nox_28 = nox_sub_u32(many, 2u, 45u);
            nox_26 = nox_28;
            continue;
        } else {
            n = 0u;
        }
        break;
    }
    var s = Step(1u, nox_i32_from_u32(x, 46u), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32());
    loop {
        switch s.tag | 0u {
            case 1u: {
                s.turn = nox_sub_i32(s.turn, 1i, 47u);
                if nox_left_i32(s.turn, 4i) != 0i {
                    let nox_29 = s;
                    s = nox_29;
                    continue;
                }
                n = nox_add_u32(n, bitcast<u32>(s.turn), 48u);
            }
            default: {
                n = nox_add_u32(n, 5u, 49u);
            }
        }
        break;
    }
    return n;
}

// advance (tests/zz_show.nox:754)
fn advance(state: ptr<function, u32>, n: ptr<function, u32>) {
    switch (*state) | 0u {
        case 0u: {
            (*n) = nox_add_u32(nox_mul_u32((*n), 3u, 56u), 1u, 57u);
            (*state) = select(2u, 1u, ((*n) > 5000u));
        }
        case 1u: {
            (*n) = (*n) / 2u;
            if (*n) < 10u {
                (*state) = 3u;
            }
        }
        case 2u: {
            (*state) = select(1u, 0u, (((*n) % 2u) == 1u));
        }
        case 3u, default: {
        }
    }
}

// machines (tests/zz_show.nox:773)
fn machines(x: u32) -> u32 {
    var state = 2u;
    var n = nox_add_u32(x, 20u, 52u);
    var rounds = 0u;
    while (state != 3u) && (rounds < 60u) {
        rounds = nox_add_u32(rounds, 1u, 53u);
        switch state | 0u {
            case 0u: {
                n = nox_add_u32(n, 7u, 54u);
                state = 2u;
            }
            case 1u: {
                state = select(1u, 0u, ((n % 5u) == 0u));
                n = nox_sub_u32(n, (n / 3u), 55u);
                if n < 12u {
                    state = 3u;
                }
            }
            case 2u, 3u, default: {
                state = 1u;
            }
        }
    }
    var again = select(2u, 0u, ((x % 2u) == 0u));
    var m = x;
    for (var nox_33 = 0u; nox_33 < 40u; nox_33++) {
        advance(&again, &m);
    }
    return nox_add_u32(nox_add_u32(nox_mul_u32(n, 1000u, 58u), rounds, 59u), nox_mul_u32(m, 100000u, 60u), 61u);
}

// corners (tests/zz_show.nox:804)
fn corners(i: u32) {
    var nox_32: u32;
    let nox_2 = nox_mul_u32(i, 8u, 1u);
    let nox_3 = nox_slice(nox_2, arrayLength(&out), arrayLength(&out), 2u);
    let nox_4 = nox_slice(0u, 8u, nox_3, 3u);
    let nox_5 = nox_index(0u, nox_4, 4u);
    let nox_7 = bitcast<u32>(nox_add_i32(nox_mul_i32(worth(STEPS[(i % 8u)]), 3i, 14u), worth(STEPS[3u]), 15u));
    if nox_failed == 0u { out[nox_2 + nox_5] = nox_7; }
    var s = STEPS[(nox_add_u32(i, 1u, 16u) % 8u)];
    if s.tag == 3u {
        var nox_8 = s.row;
        nox_8[(i % 3u)] = i;
        s.row = nox_8;
    } else if (s.tag == 2u) && (i > 20u) {
        let nox_9 = s.both;
        let n = nox_9.i0;
        let t = nox_9.i1;
        s.both = nox_tuple_u32_i32(nox_add_u32(n, i, 17u), t);
    }
    let nox_10 = nox_index(1u, nox_4, 18u);
    let nox_11 = bitcast<u32>(worth(s));
    if nox_failed == 0u { out[nox_2 + nox_10] = nox_11; }
    var runs = 0u;
    let nox_12 = nox_index(2u, nox_4, 19u);
    let nox_18 = twice((data[nox_index(i, arrayLength(&data), 20u)] % 40u), &runs);
    let nox_19 = select(77u, nox_18.ok, (nox_18.tag == 0u));
    if nox_failed == 0u { out[nox_2 + nox_12] = nox_19; }
    let nox_20 = nox_index(3u, nox_4, 24u);
    let nox_21 = runs;
    if nox_failed == 0u { out[nox_2 + nox_20] = nox_21; }
    let nox_22 = nox_index(4u, nox_4, 25u);
    let nox_30 = wander(i);
    if nox_failed == 0u { out[nox_2 + nox_22] = nox_30; }
    let r = twice(i, &runs);
    let nox_31 = nox_index(5u, nox_4, 50u);
    if r.tag == 0u {
        if r.tag != 0u { nox_fail(51u); }
        nox_32 = r.ok;
    } else {
        nox_32 = 5u;
    }
    let nox_34 = nox_add_u32(nox_32, machines(i), 62u);
    if nox_failed == 0u { out[nox_2 + nox_31] = nox_34; }
    let some = data[nox_index(i, arrayLength(&data), 63u)] % 4u;
    if some == 0u {
        {
            let nox_35 = nox_index(7u, nox_4, 64u);
            let nox_36 = nox_add_u32(out[nox_2 + nox_35], 1u, 65u);
            if nox_failed == 0u { out[nox_2 + nox_35] = nox_36; }
        }
        return;
    }
    let nox_37 = nox_index(7u, nox_4, 66u);
    if nox_failed == 0u { out[nox_2 + nox_37] = some; }
    if some == 3u {
        {
            let nox_38 = nox_index(7u, nox_4, 67u);
            let nox_39 = nox_add_u32(out[nox_2 + nox_38], 1u, 68u);
            if nox_failed == 0u { out[nox_2 + nox_38] = nox_39; }
        }
        return;
    }
    let nox_40 = nox_index(6u, nox_4, 69u);
    if nox_failed == 0u { out[nox_2 + nox_40] = (some * 2u); }
    {
        let nox_41 = nox_index(7u, nox_4, 70u);
        let nox_42 = nox_add_u32(out[nox_2 + nox_41], 1u, 71u);
        if nox_failed == 0u { out[nox_2 + nox_41] = nox_42; }
    }
}

fn nox_body(nox_global: vec3<u32>, nox_local_index: u32) {
    for (var nox_k0 = nox_local_index; nox_k0 < 16u; nox_k0 += 16u) {
        held_steps[nox_k0] = Step();
    }
    workgroupBarrier();
    let nox_1 = STEPS[(nox_local_index % 8u)];
    if nox_failed == 0u { held_steps[nox_local_index] = nox_1; }
    workgroupBarrier();
    if held_steps[((nox_local_index + 1u) % 16u)].tag == 0u {
        if nox_failed == 0u { held_steps[nox_local_index] = Step(0u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32()); }
    }
    corners(nox_global.x);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>, @builtin(local_invocation_index) nox_local_index: u32) {
    nox_body(nox_global, nox_local_index);
    if nox_failed != 0u { nox_report(nox_global); }
}
