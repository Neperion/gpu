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

// note (tests/zz_show.nox:469)
fn note(log_: ptr<function, u32>, digit: u32) {
    (*log_) = (((*log_) * 7u) % 1000003u) + digit;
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
    var nox_3: bool;
    var nox_7: bool;
    nox_3 = true;
    if (x % 5u) == 0u {
        let nox_4 = Result_Low_u32(0u, x + (*log_), Low());
        {
            note(log_, 3u);
        }
        if nox_3 {
            note(log_, 2u);
        }
        {
            note(log_, 1u);
        }
        return nox_4;
    }
    let nox_5 = half(x);
    if nox_5.tag != 0u {
        if nox_3 {
            note(log_, 2u);
        }
        {
            note(log_, 1u);
        }
        return nox_5;
    }
    let n = nox_5.ok;
    if n > 40u {
        note(log_, 6u);
    } else {
        note(log_, 0u);
    }
    for (var k = 0u; k < 4u; k++) {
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
    nox_7 = true;
    if (n % 3u) == 0u {
        nox_3 = false;
        nox_7 = false;
    }
    let kept = *log_;
    let nox_8 = Result_Low_u32(0u, kept, Low());
    if nox_7 {
        note(log_, 6u);
    }
    if nox_3 {
        note(log_, 2u);
    }
    {
        note(log_, 1u);
    }
    return nox_8;
}

// labels (tests/zz_show.nox:503)
fn labels(x: u32) -> u32 {
    var nox_11: bool;
    var nox_12: bool;
    var nox_13: bool;
    var nox_15: bool;
    var n = 0u;
    for (var row = 0u; row < 5u; row++) {
        nox_11 = false;
        nox_12 = false;
        for (var cell = 0u; cell < 5u; cell++) {
            let y = data[((x + (row * 5u)) + cell)] % 16u;
            nox_13 = false;
            switch y | 0u {
                case 0u: {
                    nox_11 = true;
                    break;
                }
                case 1u, 2u: {
                    nox_12 = true;
                    break;
                }
                case 3u: {
                    nox_13 = true;
                    break;
                }
                case 4u: {
                    continue;
                }
                case 5u: {
                    nox_15 = false;
                    for (var k = 0u; k < y; k++) {
                        if k == (x % 4u) {
                            nox_15 = true;
                            break;
                        }
                        n = n + 1u;
                    }
                    if nox_15 {
                        continue;
                    }
                }
                default: {
                }
            }
            if nox_11 {
                break;
            }
            if nox_12 {
                break;
            }
            if nox_13 {
                break;
            }
            n = n + y;
        }
        if nox_11 {
            break;
        }
        if nox_12 {
            continue;
        }
        n = n + 100u;
    }
    return n;
}

// steps_down (tests/zz_show.nox:541)
fn steps_down(x: u32) -> u32 {
    var nox_18: Phase;
    var nox_21: bool;
    var steps = 0u;
    var nox_16 = Phase(0u, x);
    loop {
        nox_21 = false;
        switch nox_16.tag | 0u {
            case 0u: {
                let n = nox_16.check;
                if (n <= 1u) || (steps > 60u) {
                    let nox_17 = Phase(3u, u32());
                    nox_16 = nox_17;
                    continue;
                }
                if (n % 2u) == 0u {
                    nox_18 = Phase(1u, n);
                } else {
                    nox_18 = Phase(2u, n);
                }
                let nox_19 = nox_18;
                nox_16 = nox_19;
                continue;
            }
            case 1u: {
                let n_2 = nox_16.check;
                steps = steps + 1u;
                let nox_20 = Phase(0u, n_2 / 2u);
                nox_16 = nox_20;
                continue;
            }
            case 2u: {
                let n_3 = nox_16.check;
                steps = steps + 1u;
                if n_3 > 100000u {
                    nox_21 = true;
                    break;
                }
                let nox_22 = Phase(0u, (n_3 * 3u) + 1u);
                nox_16 = nox_22;
                continue;
            }
            case 3u, default: {
                steps = steps + 1000u;
            }
        }
        if nox_21 {
            break;
        }
        break;
    }
    return steps;
}

// first_over (tests/zz_show.nox:568)
fn first_over(items_start: u32, items_len: u32, limit: u32) -> u32 {
    var nox_25: bool;
    var found = 0u;
    loop {
        nox_25 = false;
        for (var k = 0u; k < items_len; k++) {
            let nox_24 = items_start + k;
            if (data[nox_24] % 1000u) > limit {
                found = k;
                nox_25 = true;
                break;
            }
        }
        if nox_25 {
            break;
        }
        found = 99u;
        break;
    }
    return found;
}

// fields (tests/zz_show.nox:584)
fn fields(t: Three, x: u32) -> u32 {
    var nox_27: bool;
    var n = 0u;
    loop {
        nox_27 = false;
        loop {
            let v = t.a;
            if (v % 3u) == (x % 3u) {
                break;
            }
            if (v % 5u) == 0u {
                nox_27 = true;
                break;
            }
            n = (n * 10u) + (v % 10u);
            break;
        }
        if nox_27 {
            break;
        }
        nox_27 = false;
        loop {
            let v_2 = t.b;
            if (v_2 % 3u) == (x % 3u) {
                break;
            }
            if (v_2 % 5u) == 0u {
                nox_27 = true;
                break;
            }
            n = (n * 10u) + (v_2 % 10u);
            break;
        }
        if nox_27 {
            break;
        }
        nox_27 = false;
        loop {
            let v_3 = t.c;
            if (v_3 % 3u) == (x % 3u) {
                break;
            }
            if (v_3 % 5u) == 0u {
                nox_27 = true;
                break;
            }
            n = (n * 10u) + (v_3 % 10u);
            break;
        }
        if nox_27 {
            break;
        }
        break;
    }
    return n;
}

// leaving (tests/zz_show.nox:599)
fn leaving(i: u32) {
    var nox_30: bool;
    var nox_39: bool;
    var nox_40: u32;
    let nox_1 = i * 8u;
    let nox_2 = arrayLength(&out) - nox_1;
    var log_ = 0u;
    let r = deferred(i, &log_);
    out[nox_1] = select(12345u, r.ok, (r.tag == 0u));
    out[nox_1 + 1u] = log_;
    out[nox_1 + 2u] = labels(i);
    out[nox_1 + 3u] = steps_down(i);
    let nox_23 = arrayLength(&data) - i;
    out[nox_1 + 4u] = first_over(i, 8u, 900u);
    let nox_26 = Three(i, (i / 2u), (i * 3u));
    out[nox_1 + 5u] = fields(nox_26, (i / 5u));
    var n = 0u;
    for (var k = 0u; k < 6u; k++) {
        nox_30 = false;
        loop {
            let nox_31 = n;
            let nox_29 = half((data[(i + k)] % 64u));
            if !(nox_29.tag == 0u) {
                nox_30 = true;
                break;
            }
            if !((nox_31 < nox_29.ok)) { break; }
            n = n + (1u + k);
        }
        if nox_30 {
            break;
        }
        n = n + 100u;
    }
    out[nox_1 + 6u] = n;
    var total = 0u;
    for (var k_2 = 0u; k_2 < 8u; k_2++) {
        let nox_33 = arrayLength(&data) - i;
        let nox_34 = (k_2 + 3u) - k_2;
        let nox_35 = i + k_2;
        nox_39 = false;
        for (var nox_36 = 0u; nox_36 < nox_34; nox_36++) {
            let nox_37 = nox_35 + nox_36;
            let nox_38 = half((data[nox_37] % 128u));
            if !(nox_38.tag == 0u) {
                {
                    total = total + 1u;
                }
                nox_39 = true;
                break;
            }
            total = total + nox_38.ok;
        }
        if nox_39 {
            continue;
        }
        if (k_2 % 2u) == 0u {
            let nox_41 = half((data[k_2] % 256u));
            nox_40 = select(3u, nox_41.ok, (nox_41.tag == 0u));
        } else {
            {
                total = total + 1u;
            }
            break;
        }
        total = total + nox_40;
        {
            total = total + 1u;
        }
    }
    out[nox_1 + 7u] = total;
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    leaving(nox_global.x);
}
