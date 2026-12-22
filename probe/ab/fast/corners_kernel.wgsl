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
            return t * 2i;
        }
        case 2u: {
            let b = s.both;
            let n = b.i0;
            let t_2 = b.i1;
            return i32(n) + (t_2 * 100i);
        }
        case 3u: {
            var r = s.row;
            var sum = 0u;
            for (var nox_3 = 0u; nox_3 < 3u; nox_3++) {
                let x = r[nox_3];
                sum = (sum * 10u) + x;
            }
            return i32(sum);
        }
        case 4u: {
            let l = s.inner;
            return i32(select(50u, l.large, (l.tag == 1u)));
        }
        case 5u, default: {
            let m = s.maybe;
            return i32(select(60u, m.value, m.has));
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
    (*runs) = (*runs) + 1u;
    let nox_6 = half(x);
    if nox_6.tag != 0u {
        return nox_6;
    }
    return Result_Low_u32(0u, nox_6.ok, Low());
}

// twice (tests/zz_show.nox:670)
fn twice(x: u32, runs: ptr<function, u32>) -> Result_Low_u32 {
    var nox_7: Result_Low_u32;
    var nox_9: Result_Low_u32;
    var nox_8 = (x > 10u);
    if nox_8 {
        nox_7 = counted(x, runs);
        if nox_7.tag != 0u {
            return nox_7;
        }
        nox_8 = ((nox_7.ok % 2u) == 0u);
    }
    var nox_10 = nox_8;
    if nox_10 {
        nox_9 = counted((x + 2u), runs);
        if nox_9.tag != 0u {
            return nox_9;
        }
        nox_10 = (nox_9.ok > 9u);
    }
    if nox_10 {
        return Result_Low_u32(0u, 1000u + (*runs), Low());
    }
    return Result_Low_u32(0u, *runs, Low());
}

// wander (tests/zz_show.nox:684)
fn wander(x: u32) -> u32 {
    var nox_13: bool;
    var nox_14: bool;
    var n = 0u;
    var k = x;
    while k < (x + 40u) {
        k = k + 1u;
        let nox_12 = data[k] % 100u;
        if (nox_12 >= 0u && nox_12 < 5u) {
            {
                n = n + 1u;
            }
            break;
        } else if (nox_12 >= 5u && nox_12 <= 30u) {
            {
                n = n + 1u;
            }
            continue;
        } else if nox_12 == 31u || nox_12 == 33u || nox_12 == 35u {
            let odd = nox_12;
            n = n + odd;
        } else {
            {
                n = n + 1u;
            }
            break;
        }
        nox_13 = false;
        nox_14 = false;
        loop {
            if (data[k] % 3u) == 0u {
                {
                    k = k + 1u;
                }
                {
                    n = n + 1u;
                }
                nox_13 = true;
                break;
            }
            n = n + 10u;
            if n > 300u {
                {
                    k = k + 1u;
                }
                {
                    n = n + 1u;
                }
                nox_14 = true;
                break;
            }
            {
                k = k + 1u;
            }
        }
        if nox_13 {
            continue;
        }
        if nox_14 {
            break;
        }
        {
            n = n + 1u;
        }
    }
    let left = x % 6u;
    var nox_15 = left;
    loop {
        if nox_15 == 0u {
        } else if nox_15 == 1u || nox_15 == 2u {
            let few = nox_15;
            n = n + (few * 1000u);
            let nox_16 = few - 1u;
            nox_15 = nox_16;
            continue;
        } else if (nox_15 >= 3u && nox_15 < 100u) {
            let many = nox_15;
            n = n + 10000u;
            if (n % 2u) == 0u {
                break;
            }
            let nox_17 = many - 2u;
            nox_15 = nox_17;
            continue;
        } else {
            n = 0u;
        }
        break;
    }
    var s = Step(1u, i32(x), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32());
    loop {
        switch s.tag | 0u {
            case 1u: {
                s.turn = s.turn - 1i;
                if nox_left_i32(s.turn, 4i) != 0i {
                    let nox_18 = s;
                    s = nox_18;
                    continue;
                }
                n = n + bitcast<u32>(s.turn);
            }
            default: {
                n = n + 5u;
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
            (*n) = ((*n) * 3u) + 1u;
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
    var n = x + 20u;
    var rounds = 0u;
    while (state != 3u) && (rounds < 60u) {
        rounds = rounds + 1u;
        switch state | 0u {
            case 0u: {
                n = n + 7u;
                state = 2u;
            }
            case 1u: {
                state = select(1u, 0u, ((n % 5u) == 0u));
                n = n - (n / 3u);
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
    for (var nox_20 = 0u; nox_20 < 40u; nox_20++) {
        advance(&again, &m);
    }
    return ((n * 1000u) + rounds) + (m * 100000u);
}

// corners (tests/zz_show.nox:804)
fn corners(i: u32) {
    var nox_19: u32;
    let nox_1 = i * 8u;
    let nox_2 = arrayLength(&out) - nox_1;
    out[nox_1] = bitcast<u32>(((worth(STEPS[(i % 8u)]) * 3i) + worth(STEPS[3u])));
    var s = STEPS[((i + 1u) % 8u)];
    if s.tag == 3u {
        var nox_4 = s.row;
        nox_4[(i % 3u)] = i;
        s.row = nox_4;
    } else if (s.tag == 2u) && (i > 20u) {
        let nox_5 = s.both;
        let n = nox_5.i0;
        let t = nox_5.i1;
        s.both = nox_tuple_u32_i32((n + i), t);
    }
    out[nox_1 + 1u] = bitcast<u32>(worth(s));
    var runs = 0u;
    let nox_11 = twice((data[i] % 40u), &runs);
    out[nox_1 + 2u] = select(77u, nox_11.ok, (nox_11.tag == 0u));
    out[nox_1 + 3u] = runs;
    out[nox_1 + 4u] = wander(i);
    let r = twice(i, &runs);
    if r.tag == 0u {
        nox_19 = r.ok;
    } else {
        nox_19 = 5u;
    }
    out[nox_1 + 5u] = nox_19 + machines(i);
    let some = data[i] % 4u;
    if some == 0u {
        {
            out[nox_1 + 7u] = out[nox_1 + 7u] + 1u;
        }
        return;
    }
    out[nox_1 + 7u] = some;
    if some == 3u {
        {
            out[nox_1 + 7u] = out[nox_1 + 7u] + 1u;
        }
        return;
    }
    out[nox_1 + 6u] = some * 2u;
    {
        out[nox_1 + 7u] = out[nox_1 + 7u] + 1u;
    }
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>, @builtin(local_invocation_index) nox_local_index: u32) {
    for (var nox_k0 = nox_local_index; nox_k0 < 16u; nox_k0 += 16u) {
        held_steps[nox_k0] = Step();
    }
    workgroupBarrier();
    held_steps[nox_local_index] = STEPS[(nox_local_index % 8u)];
    workgroupBarrier();
    if held_steps[((nox_local_index + 1u) % 16u)].tag == 0u {
        held_steps[nox_local_index] = Step(0u, i32(), nox_tuple_u32_i32(), array<u32, 3>(), Low(), nox_optional_u32());
    }
    corners(nox_global.x);
}
