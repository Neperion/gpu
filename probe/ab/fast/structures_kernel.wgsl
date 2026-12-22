//== structures_kernel
// kernel 'structures_kernel' (tests/zz_show.nox:235), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

struct nox_tuple_u32_u32 {
    i0: u32,
    i1: u32,
}

struct Cell {
    @size(16) at: vec3<i32>,
    mode: u32,
    age: u32,
    @size(24) last: array<u32, 3>,
}
const FIRST = Cell(vec3<i32>(1i, -2i, 3i), 1u, 7u, array<u32, 3>(4u, 5u, 6u));

struct nox_optional_Cell {
    has: bool,
    value: Cell,
}

// find (tests/zz_show.nox:134)
fn find(items_start: u32, items_len: u32, what: u32) -> nox_optional_u32 {
    for (var k = 0u; k < items_len; k++) {
        let nox_3 = items_start + k;
        if (data[nox_3] % 16u) == what {
            return nox_optional_u32(true, k);
        }
    }
    return nox_optional_u32();
}

// largest_two (tests/zz_show.nox:143)
fn largest_two(items_start: u32, items_len: u32) -> nox_tuple_u32_u32 {
    var a = 0u;
    var b = 0u;
    for (var nox_11 = 0u; nox_11 < items_len; nox_11++) {
        let nox_12 = items_start + nox_11;
        if data[nox_12] >= a {
            b = a;
            a = data[nox_12];
        } else if data[nox_12] > b {
            b = data[nox_12];
        }
    }
    return nox_tuple_u32_u32(a, b);
}

// step (tests/zz_show.nox:157)
fn step(this_: ptr<function, Cell>, by_how: u32) {
    (*this_).age = (*this_).age + by_how;
    var nox_15 = (*this_).last;
    nox_15[((*this_).age % 3u)] = by_how;
    (*this_).last = nox_15;
    switch (*this_).mode | 0u {
        case 0u: {
            (*this_).mode = 1u;
        }
        case 1u: {
            (*this_).mode = 2u;
        }
        case 2u, default: {
            (*this_).at = (*this_).at.zxy * vec3<i32>(2i);
        }
    }
}

// Vec(3, i32).sum (builtin.nox:772)
fn Vec_3_i32_sum(v: vec3<i32>) -> i32 {
    var total = 0i;
    for (var i = 0u; i < 3u; i++) {
        total = total + v[i];
    }
    return total;
}

// sum (tests/zz_show.nox:173)
fn sum(this_: Cell) -> i32 {
    var n = i32(this_.age) + Vec_3_i32_sum(this_.at);
    for (var nox_17 = 0u; nox_17 < 3u; nox_17++) {
        let x = this_.last[nox_17];
        n = n + i32(x);
    }
    return n + (i32(this_.mode) * 100i);
}

// bump (tests/zz_show.nox:181)
fn bump(x: ptr<function, u32>, n: u32) {
    (*x) = (*x) + n;
}

// shift_up (tests/zz_show.nox:185)
fn shift_up(items: ptr<function, array<u32, 6>>, items_len: u32) {
    let nox_20 = items_len - 1u;
    for (var nox_21 = 0u; nox_21 < nox_20; nox_21++) {
        let k = (nox_20 - 1u) - nox_21;
        (*items)[(k + 1u)] = (*items)[k];
    }
    (*items)[0u] = 9u;
}

// shift_up (tests/zz_show.nox:185)
fn shift_up_2(items: ptr<function, array<u32, 6>>, items_start: u32, items_len: u32) {
    let nox_23 = items_len - 1u;
    for (var nox_24 = 0u; nox_24 < nox_23; nox_24++) {
        let k = (nox_23 - 1u) - nox_24;
        (*items)[items_start + (k + 1u)] = (*items)[items_start + k];
    }
    (*items)[items_start] = 9u;
}

// largest_two (tests/zz_show.nox:143)
fn largest_two_2(items: array<u32, 6>, items_len: u32) -> nox_tuple_u32_u32 {
    var a = 0u;
    var b = 0u;
    for (var nox_25 = 0u; nox_25 < items_len; nox_25++) {
        if items[nox_25] >= a {
            b = a;
            a = items[nox_25];
        } else if items[nox_25] > b {
            b = items[nox_25];
        }
    }
    return nox_tuple_u32_u32(a, b);
}

// bump (tests/zz_show.nox:181)
fn bump_2(x_at: u32, n: u32) {
    out[x_at] = out[x_at] + n;
}

// structures (tests/zz_show.nox:192)
fn structures(i: u32) {
    var nox_27: nox_optional_Cell;
    var nox_28: nox_optional_u32;
    var nox_29: nox_optional_u32;
    let at = i * 8u;
    let nox_1 = (at + 8u) - at;
    let nox_2 = arrayLength(&data) - i;
    let nox_4 = find(i, 4u, (i % 16u));
    if nox_4.has && (nox_4.value > 0u) {
        let where_ = nox_4.value;
        out[at] = where_;
    } else {
        let nox_8 = i + 400u;
        if nox_8 < arrayLength(&data) {
            out[at] = data[nox_8];
        } else {
            let nox_9 = arrayLength(&data) - i;
            let nox_10 = find(i, nox_9, (i % 16u));
            out[at] = select(77u, nox_10.value, nox_10.has);
        }
    }
    let nox_13 = largest_two(i, 4u);
    let a = nox_13.i0;
    let b = nox_13.i1;
    out[at + 1u] = a - b;
    var cell = FIRST;
    cell.age = cell.age + i;
    for (var k = 0u; k < (i % 5u); k++) {
        step(&cell, (k + 1u));
    }
    out[at + 2u] = bitcast<u32>(sum(cell));
    var cells = array<Cell, 3>(FIRST, cell, Cell(vec3<i32>(2i), 0u, 1u, array<u32, 3>(0u, 0u, i)));
    var nox_18 = cells[(i % 3u)];
    step(&nox_18, 5u);
    cells[(i % 3u)] = nox_18;
    var nox_19 = cells[1u].last[(i % 3u)];
    bump(&nox_19, 3u);
    cells[1u].last[(i % 3u)] = nox_19;
    out[at + 3u] = bitcast<u32>((((sum(cells[0u]) * 3i) + (sum(cells[1u]) * 5i)) + (sum(cells[2u]) * 7i)));
    var row = array<u32, 6>(1u, 2u, 3u, 4u, 5u, i);
    shift_up(&row, 6u);
    let nox_22 = 5u - 2u;
    shift_up_2(&row, 2u, nox_22);
    let nox_26 = largest_two_2(row, 6u);
    let hi = nox_26.i0;
    out[at + 4u] = (((row[2u] * 100u) + (row[4u] * 10u)) + row[5u]) + (hi * 1000u);
    out[at + 5u] = 0u;
    bump_2(at + 5u, i);
    if (i % 2u) == 0u {
        nox_27 = nox_optional_Cell(true, cell);
    } else {
        nox_27 = nox_optional_Cell();
    }
    let maybe = nox_27;
    if !maybe.has {
        out[at + 6u] = 1u;
    } else {
        out[at + 6u] = maybe.value.age;
    }
    if i > 9u {
        nox_28 = nox_optional_u32(true, (data[i] % 3u));
    } else {
        nox_28 = nox_optional_u32();
    }
    let seen = nox_28;
    if i > 40u {
        nox_29 = nox_optional_u32(true, (i % 3u));
    } else {
        nox_29 = nox_optional_u32();
    }
    let other = nox_29;
    out[at + 7u] = (((u32((seen.has && seen.value == 2u)) + (u32((seen.has == other.has && (!seen.has || seen.value == other.value))) * 1000u)) + (u32(!(other.has == seen.has && (!other.has || other.value == seen.value))) * 2000u)) + (u32(!!seen.has) * 2u)) + (u32((cell.mode == 2u)) * 4u);
    let nox_30 = i + 200u;
    if !(nox_30 < arrayLength(&data)) {
        return;
    }
    out[at + 7u] = out[at + 7u] + ((data[nox_30] % 100u) * 8u);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    structures(nox_global.x);
}
