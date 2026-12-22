//== leaving_kernel
// kernel 'leaving_kernel' (tests/zz_show.nox:630), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

struct Low {
    tag: u32,
    large: u32,
}

struct Result_Low_u32 {
    tag: u32,
    ok: u32,
    err: Low,
}

struct Phase {
    tag: u32,
    check: u32,
}

struct Three {
    a: u32,
    b: u32,
    c: u32,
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

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_index(i: u32, len: u32, n: u32) -> u32 {
    if i < len { return i; }
    nox_fail(n);
    return 0u;
}

// note (tests/zz_show.nox:469)
fn note(log_: ptr<function, u32>, digit: u32) {
    (*log_) = nox_add_u32((nox_mul_u32((*log_), 7u, 5u) % 1000003u), digit, 6u);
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

// deferred (tests/zz_show.nox:473)
fn deferred(x: u32, log_: ptr<function, u32>) -> Result_Low_u32 {
    var nox_4: bool;
    var nox_8: bool;
    nox_4 = true;
    if (x % 5u) == 0u {
        let nox_5 = Result_Low_u32(0u, nox_add_u32(x, (*log_), 4u), Low());
        {
            note(log_, 3u);
        }
        if nox_4 {
            note(log_, 2u);
        }
        {
            note(log_, 1u);
        }
        return nox_5;
    }
    let nox_6 = half(x);
    if nox_6.tag != 0u {
        if nox_4 {
            note(log_, 2u);
        }
        {
            note(log_, 1u);
        }
        return nox_6;
    }
    let n = nox_6.ok;
    if n > 40u {
        note(log_, 6u);
    } else {
        note(log_, 0u);
    }
    for (var k = 0u; k < 4u && nox_failed == 0u; k++) {
        if k == (x % 3u) {
            {
                let once = k + 4u;
                note(log_, (once % 7u));
            }
            continue;
        }
        if (k + (n % 4u)) == 5u {
            {
                let once_2 = k + 4u;
                note(log_, (once_2 % 7u));
            }
            break;
        }
        note(log_, 5u);
        {
            let once_3 = k + 4u;
            note(log_, (once_3 % 7u));
        }
    }
    nox_8 = true;
    if (n % 3u) == 0u {
        nox_4 = false;
        nox_8 = false;
    }
    let kept = *log_;
    let nox_9 = Result_Low_u32(0u, kept, Low());
    if nox_8 {
        note(log_, 6u);
    }
    if nox_4 {
        note(log_, 2u);
    }
    {
        note(log_, 1u);
    }
    return nox_9;
}

// labels (tests/zz_show.nox:503)
fn labels(x: u32) -> u32 {
    var nox_17: bool;
    var nox_18: bool;
    var nox_19: bool;
    var nox_21: bool;
    var n = 0u;
    for (var row = 0u; row < 5u && nox_failed == 0u; row++) {
        nox_17 = false;
        nox_18 = false;
        for (var cell = 0u; cell < 5u && nox_failed == 0u; cell++) {
            let y = data[nox_index(nox_add_u32(nox_add_u32(x, (row * 5u), 10u), cell, 11u), arrayLength(&data), 12u)] % 16u;
            nox_19 = false;
            switch y | 0u {
                case 0u: {
                    nox_17 = true;
                    break;
                }
                case 1u, 2u: {
                    nox_18 = true;
                    break;
                }
                case 3u: {
                    nox_19 = true;
                    break;
                }
                case 4u: {
                    continue;
                }
                case 5u: {
                    nox_21 = false;
                    for (var k = 0u; k < y && nox_failed == 0u; k++) {
                        if k == (x % 4u) {
                            nox_21 = true;
                            break;
                        }
                        n = nox_add_u32(n, 1u, 13u);
                    }
                    if nox_21 {
                        continue;
                    }
                }
                default: {
                }
            }
            if nox_17 {
                break;
            }
            if nox_18 {
                break;
            }
            if nox_19 {
                break;
            }
            n = nox_add_u32(n, y, 14u);
        }
        if nox_17 {
            break;
        }
        if nox_18 {
            continue;
        }
        n = nox_add_u32(n, 100u, 15u);
    }
    return n;
}

// steps_down (tests/zz_show.nox:541)
fn steps_down(x: u32) -> u32 {
    var nox_26: Phase;
    var nox_29: bool;
    var steps = 0u;
    var nox_24 = Phase(0u, x);
    loop {
        if nox_failed != 0u { break; }
        nox_29 = false;
        switch nox_24.tag | 0u {
            case 0u: {
                let n = nox_24.check;
                if (n <= 1u) || (steps > 60u) {
                    let nox_25 = Phase(3u, u32());
                    nox_24 = nox_25;
                    continue;
                }
                if (n % 2u) == 0u {
                    nox_26 = Phase(1u, n);
                } else {
                    nox_26 = Phase(2u, n);
                }
                let nox_27 = nox_26;
                nox_24 = nox_27;
                continue;
            }
            case 1u: {
                let n_2 = nox_24.check;
                steps = nox_add_u32(steps, 1u, 17u);
                let nox_28 = Phase(0u, n_2 / 2u);
                nox_24 = nox_28;
                continue;
            }
            case 2u: {
                let n_3 = nox_24.check;
                steps = nox_add_u32(steps, 1u, 18u);
                if n_3 > 100000u {
                    nox_29 = true;
                    break;
                }
                let nox_30 = Phase(0u, nox_add_u32(nox_mul_u32(n_3, 3u, 19u), 1u, 20u));
                nox_24 = nox_30;
                continue;
            }
            case 3u, default: {
                steps = nox_add_u32(steps, 1000u, 21u);
            }
        }
        if nox_29 {
            break;
        }
        break;
    }
    return steps;
}

// first_over (tests/zz_show.nox:568)
fn first_over(items_start: u32, items_len: u32, limit: u32) -> u32 {
    var nox_36: bool;
    var found = 0u;
    loop {
        nox_36 = false;
        for (var k = 0u; k < items_len && nox_failed == 0u; k++) {
            let nox_35 = items_start + k;
            if (data[nox_35] % 1000u) > limit {
                found = k;
                nox_36 = true;
                break;
            }
        }
        if nox_36 {
            break;
        }
        found = 99u;
        break;
    }
    return found;
}

// fields (tests/zz_show.nox:584)
fn fields(t: Three, x: u32) -> u32 {
    var nox_40: bool;
    var n = 0u;
    loop {
        nox_40 = false;
        loop {
            let v = t.a;
            if (v % 3u) == (x % 3u) {
                break;
            }
            if (v % 5u) == 0u {
                nox_40 = true;
                break;
            }
            n = nox_add_u32(nox_mul_u32(n, 10u, 27u), (v % 10u), 28u);
            break;
        }
        if nox_40 {
            break;
        }
        nox_40 = false;
        loop {
            let v_2 = t.b;
            if (v_2 % 3u) == (x % 3u) {
                break;
            }
            if (v_2 % 5u) == 0u {
                nox_40 = true;
                break;
            }
            n = nox_add_u32(nox_mul_u32(n, 10u, 29u), (v_2 % 10u), 30u);
            break;
        }
        if nox_40 {
            break;
        }
        nox_40 = false;
        loop {
            let v_3 = t.c;
            if (v_3 % 3u) == (x % 3u) {
                break;
            }
            if (v_3 % 5u) == 0u {
                nox_40 = true;
                break;
            }
            n = nox_add_u32(nox_mul_u32(n, 10u, 31u), (v_3 % 10u), 32u);
            break;
        }
        if nox_40 {
            break;
        }
        break;
    }
    return n;
}

// leaving (tests/zz_show.nox:599)
fn leaving(i: u32) {
    var nox_44: bool;
    var nox_55: bool;
    var nox_56: u32;
    let nox_1 = nox_mul_u32(i, 8u, 1u);
    let nox_2 = nox_slice(nox_1, arrayLength(&out), arrayLength(&out), 2u);
    let nox_3 = nox_slice(0u, 8u, nox_2, 3u);
    var log_ = 0u;
    let r = deferred(i, &log_);
    let nox_10 = nox_index(0u, nox_3, 7u);
    let nox_11 = select(12345u, r.ok, (r.tag == 0u));
    if nox_failed == 0u { out[nox_1 + nox_10] = nox_11; }
    let nox_12 = nox_index(1u, nox_3, 8u);
    let nox_13 = log_;
    if nox_failed == 0u { out[nox_1 + nox_12] = nox_13; }
    let nox_14 = nox_index(2u, nox_3, 9u);
    let nox_22 = labels(i);
    if nox_failed == 0u { out[nox_1 + nox_14] = nox_22; }
    let nox_23 = nox_index(3u, nox_3, 16u);
    let nox_31 = steps_down(i);
    if nox_failed == 0u { out[nox_1 + nox_23] = nox_31; }
    let nox_32 = nox_index(4u, nox_3, 22u);
    let nox_33 = nox_slice(i, arrayLength(&data), arrayLength(&data), 23u);
    let nox_34 = nox_slice(0u, 8u, nox_33, 24u);
    let nox_37 = first_over(i, nox_34, 900u);
    if nox_failed == 0u { out[nox_1 + nox_32] = nox_37; }
    let nox_38 = nox_index(5u, nox_3, 25u);
    let nox_39 = Three(i, (i / 2u), nox_mul_u32(i, 3u, 26u));
    let nox_41 = fields(nox_39, (i / 5u));
    if nox_failed == 0u { out[nox_1 + nox_38] = nox_41; }
    var n = 0u;
    for (var k = 0u; k < 6u && nox_failed == 0u; k++) {
        nox_44 = false;
        loop {
            let nox_45 = n;
            let nox_43 = half((data[nox_index(nox_add_u32(i, k, 33u), arrayLength(&data), 34u)] % 64u));
            if !(nox_43.tag == 0u) {
                nox_44 = true;
                break;
            }
            if nox_failed != 0u || !((nox_45 < nox_43.ok)) { break; }
            n = nox_add_u32(n, (1u + k), 35u);
        }
        if nox_44 {
            break;
        }
        n = nox_add_u32(n, 100u, 36u);
    }
    let nox_46 = nox_index(6u, nox_3, 37u);
    let nox_47 = n;
    if nox_failed == 0u { out[nox_1 + nox_46] = nox_47; }
    var total = 0u;
    for (var k_2 = 0u; k_2 < 8u && nox_failed == 0u; k_2++) {
        let nox_49 = nox_slice(i, arrayLength(&data), arrayLength(&data), 38u);
        let nox_50 = nox_slice(k_2, (k_2 + 3u), nox_49, 39u);
        let nox_51 = i + k_2;
        nox_55 = false;
        for (var nox_52 = 0u; nox_52 < nox_50 && nox_failed == 0u; nox_52++) {
            let nox_53 = nox_51 + nox_52;
            let nox_54 = half((data[nox_53] % 128u));
            if !(nox_54.tag == 0u) {
                {
                    total = nox_add_u32(total, 1u, 40u);
                }
                nox_55 = true;
                break;
            }
            total = nox_add_u32(total, nox_54.ok, 41u);
        }
        if nox_55 {
            continue;
        }
        if (k_2 % 2u) == 0u {
            let nox_57 = half((data[nox_index(k_2, arrayLength(&data), 42u)] % 256u));
            nox_56 = select(3u, nox_57.ok, (nox_57.tag == 0u));
        } else {
            {
                total = nox_add_u32(total, 1u, 43u);
            }
            break;
        }
        total = nox_add_u32(total, nox_56, 44u);
        {
            total = nox_add_u32(total, 1u, 45u);
        }
    }
    let nox_58 = nox_index(7u, nox_3, 46u);
    let nox_59 = total;
    if nox_failed == 0u { out[nox_1 + nox_58] = nox_59; }
}

fn nox_body(nox_global: vec3<u32>) {
    leaving(nox_global.x);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
