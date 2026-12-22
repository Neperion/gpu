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

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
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

fn nox_sub_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a - b;
    if any(a < b) { nox_fail(n); }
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

fn nox_i32_from_u32(x: u32, n: u32) -> i32 {
    if any(x > u32(2147483647u)) { nox_fail(n); }
    return i32(x);
}

fn nox_add_i32(a: i32, b: i32, n: u32) -> i32 {
    let r = a + b;
    if any(((a ^ r) & (b ^ r)) < i32()) { nox_fail(n); }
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

fn nox_unwrap_Cell(x: nox_optional_Cell, n: u32) -> Cell {
    if !x.has { nox_fail(n); }
    return x.value;
}

// find (tests/zz_show.nox:134)
fn find(items_start: u32, items_len: u32, what: u32) -> nox_optional_u32 {
    for (var k = 0u; k < items_len && nox_failed == 0u; k++) {
        let nox_5 = items_start + k;
        if (data[nox_5] % 16u) == what {
            return nox_optional_u32(true, k);
        }
    }
    return nox_optional_u32();
}

// largest_two (tests/zz_show.nox:143)
fn largest_two(items_start: u32, items_len: u32) -> nox_tuple_u32_u32 {
    var a = 0u;
    var b = 0u;
    for (var nox_22 = 0u; nox_22 < items_len && nox_failed == 0u; nox_22++) {
        let nox_23 = items_start + nox_22;
        if data[nox_23] >= a {
            b = a;
            a = data[nox_23];
        } else if data[nox_23] > b {
            b = data[nox_23];
        }
    }
    return nox_tuple_u32_u32(a, b);
}

// step (tests/zz_show.nox:157)
fn step(this_: ptr<function, Cell>, by_how: u32) {
    (*this_).age = nox_add_u32((*this_).age, by_how, 18u);
    var nox_28 = (*this_).last;
    nox_28[((*this_).age % 3u)] = by_how;
    (*this_).last = nox_28;
    switch (*this_).mode | 0u {
        case 0u: {
            (*this_).mode = 1u;
        }
        case 1u: {
            (*this_).mode = 2u;
        }
        case 2u, default: {
            (*this_).at = nox_mul_vec3i32((*this_).at.zxy, vec3<i32>(2i), 19u);
        }
    }
}

// Vec(3, i32).sum (builtin.nox:772)
fn Vec_3_i32_sum(v: vec3<i32>) -> i32 {
    var total = 0i;
    for (var i = 0u; i < 3u && nox_failed == 0u; i++) {
        total = nox_add_i32(total, v[i], 22u);
    }
    return total;
}

// sum (tests/zz_show.nox:173)
fn sum(this_: Cell) -> i32 {
    var n = nox_add_i32(nox_i32_from_u32(this_.age, 21u), Vec_3_i32_sum(this_.at), 23u);
    for (var nox_31 = 0u; nox_31 < 3u && nox_failed == 0u; nox_31++) {
        let x = this_.last[nox_31];
        n = nox_add_i32(n, nox_i32_from_u32(x, 24u), 25u);
    }
    return nox_add_i32(n, nox_mul_i32(i32(this_.mode), 100i, 26u), 27u);
}

// bump (tests/zz_show.nox:181)
fn bump(x: ptr<function, u32>, n: u32) {
    (*x) = nox_add_u32((*x), n, 28u);
}

// shift_up (tests/zz_show.nox:185)
fn shift_up(items: ptr<function, array<u32, 6>>, items_len: u32) {
    let nox_37 = nox_sub_u32(items_len, 1u, 35u);
    for (var nox_38 = 0u; nox_38 < nox_37 && nox_failed == 0u; nox_38++) {
        let k = (nox_37 - 1u) - nox_38;
        let nox_39 = nox_index(nox_add_u32(k, 1u, 36u), items_len, 37u);
        (*items)[nox_39] = (*items)[nox_index(k, items_len, 38u)];
    }
    (*items)[nox_index(0u, items_len, 39u)] = 9u;
}

// shift_up (tests/zz_show.nox:185)
fn shift_up_2(items: ptr<function, array<u32, 6>>, items_start: u32, items_len: u32) {
    let nox_41 = nox_sub_u32(items_len, 1u, 41u);
    for (var nox_42 = 0u; nox_42 < nox_41 && nox_failed == 0u; nox_42++) {
        let k = (nox_41 - 1u) - nox_42;
        let nox_43 = nox_index(nox_add_u32(k, 1u, 42u), items_len, 43u);
        (*items)[items_start + nox_43] = (*items)[items_start + nox_index(k, items_len, 44u)];
    }
    (*items)[items_start + nox_index(0u, items_len, 45u)] = 9u;
}

// largest_two (tests/zz_show.nox:143)
fn largest_two_2(items: array<u32, 6>, items_len: u32) -> nox_tuple_u32_u32 {
    var a = 0u;
    var b = 0u;
    for (var nox_44 = 0u; nox_44 < items_len && nox_failed == 0u; nox_44++) {
        if items[nox_44] >= a {
            b = a;
            a = items[nox_44];
        } else if items[nox_44] > b {
            b = items[nox_44];
        }
    }
    return nox_tuple_u32_u32(a, b);
}

// bump (tests/zz_show.nox:181)
fn bump_2(x_at: u32, n: u32) {
    let nox_50 = nox_add_u32(out[x_at], n, 55u);
    if nox_failed == 0u { out[x_at] = nox_50; }
}

// structures (tests/zz_show.nox:192)
fn structures(i: u32) {
    var nox_51: nox_optional_Cell;
    var nox_55: nox_optional_u32;
    var nox_56: nox_optional_u32;
    let at = nox_mul_u32(i, 8u, 1u);
    let nox_1 = nox_add_u32(at, 8u, 2u);
    let nox_2 = nox_slice(at, nox_1, arrayLength(&out), 3u);
    let nox_3 = nox_slice(i, arrayLength(&data), arrayLength(&data), 4u);
    let nox_4 = nox_slice(0u, 4u, nox_3, 5u);
    let nox_6 = find(i, nox_4, (i % 16u));
    if nox_6.has && (nox_6.value > 0u) {
        let where_ = nox_6.value;
        let nox_7 = nox_index(0u, nox_2, 6u);
        if nox_failed == 0u { out[at + nox_7] = where_; }
    } else {
        let nox_15 = nox_add_u32(i, 400u, 11u);
        if nox_15 < arrayLength(&data) {
            let nox_16 = nox_index(0u, nox_2, 12u);
            let nox_17 = data[nox_15];
            if nox_failed == 0u { out[at + nox_16] = nox_17; }
        } else {
            let nox_18 = nox_index(0u, nox_2, 13u);
            let nox_19 = nox_slice(i, arrayLength(&data), arrayLength(&data), 14u);
            let nox_20 = find(i, nox_19, (i % 16u));
            let nox_21 = select(77u, nox_20.value, nox_20.has);
            if nox_failed == 0u { out[at + nox_18] = nox_21; }
        }
    }
    let nox_24 = largest_two(i, nox_4);
    let a = nox_24.i0;
    let b = nox_24.i1;
    let nox_25 = nox_index(1u, nox_2, 15u);
    let nox_26 = nox_sub_u32(a, b, 16u);
    if nox_failed == 0u { out[at + nox_25] = nox_26; }
    var cell = FIRST;
    cell.age = nox_add_u32(cell.age, i, 17u);
    for (var k = 0u; k < (i % 5u) && nox_failed == 0u; k++) {
        step(&cell, (k + 1u));
    }
    let nox_29 = nox_index(2u, nox_2, 20u);
    let nox_32 = bitcast<u32>(sum(cell));
    if nox_failed == 0u { out[at + nox_29] = nox_32; }
    var cells = array<Cell, 3>(FIRST, cell, Cell(vec3<i32>(2i), 0u, 1u, array<u32, 3>(0u, 0u, i)));
    var nox_33 = cells[(i % 3u)];
    step(&nox_33, 5u);
    cells[(i % 3u)] = nox_33;
    var nox_34 = cells[1u].last[(i % 3u)];
    bump(&nox_34, 3u);
    cells[1u].last[(i % 3u)] = nox_34;
    let nox_35 = nox_index(3u, nox_2, 29u);
    let nox_36 = bitcast<u32>(nox_add_i32(nox_add_i32(nox_mul_i32(sum(cells[0u]), 3i, 30u), nox_mul_i32(sum(cells[1u]), 5i, 31u), 32u), nox_mul_i32(sum(cells[2u]), 7i, 33u), 34u));
    if nox_failed == 0u { out[at + nox_35] = nox_36; }
    var row = array<u32, 6>(1u, 2u, 3u, 4u, 5u, i);
    shift_up(&row, 6u);
    let nox_40 = nox_slice(2u, 5u, 6u, 40u);
    shift_up_2(&row, 2u, nox_40);
    let nox_45 = largest_two_2(row, 6u);
    let hi = nox_45.i0;
    let nox_46 = nox_index(4u, nox_2, 46u);
    let nox_47 = nox_add_u32(nox_add_u32(nox_add_u32(nox_mul_u32(row[2u], 100u, 47u), nox_mul_u32(row[4u], 10u, 48u), 49u), row[5u], 50u), nox_mul_u32(hi, 1000u, 51u), 52u);
    if nox_failed == 0u { out[at + nox_46] = nox_47; }
    let nox_48 = nox_index(5u, nox_2, 53u);
    if nox_failed == 0u { out[at + nox_48] = 0u; }
    let nox_49 = nox_index(5u, nox_2, 54u);
    bump_2(at + nox_49, i);
    if (i % 2u) == 0u {
        nox_51 = nox_optional_Cell(true, cell);
    } else {
        nox_51 = nox_optional_Cell();
    }
    let maybe = nox_51;
    if !maybe.has {
        let nox_52 = nox_index(6u, nox_2, 56u);
        if nox_failed == 0u { out[at + nox_52] = 1u; }
    } else {
        let nox_53 = nox_index(6u, nox_2, 57u);
        let nox_54 = nox_unwrap_Cell(maybe, 58u).age;
        if nox_failed == 0u { out[at + nox_53] = nox_54; }
    }
    if i > 9u {
        nox_55 = nox_optional_u32(true, (data[nox_index(i, arrayLength(&data), 59u)] % 3u));
    } else {
        nox_55 = nox_optional_u32();
    }
    let seen = nox_55;
    if i > 40u {
        nox_56 = nox_optional_u32(true, (i % 3u));
    } else {
        nox_56 = nox_optional_u32();
    }
    let other = nox_56;
    let nox_57 = nox_index(7u, nox_2, 60u);
    let nox_58 = nox_add_u32(nox_add_u32(nox_add_u32(nox_add_u32(u32((seen.has && seen.value == 2u)), nox_mul_u32(u32((seen.has == other.has && (!seen.has || seen.value == other.value))), 1000u, 61u), 62u), nox_mul_u32(u32(!(other.has == seen.has && (!other.has || other.value == seen.value))), 2000u, 63u), 64u), nox_mul_u32(u32(!!seen.has), 2u, 65u), 66u), nox_mul_u32(u32((cell.mode == 2u)), 4u, 67u), 68u);
    if nox_failed == 0u { out[at + nox_57] = nox_58; }
    let nox_59 = nox_add_u32(i, 200u, 69u);
    if !(nox_59 < arrayLength(&data)) {
        return;
    }
    let nox_60 = nox_index(7u, nox_2, 70u);
    let nox_61 = nox_add_u32(out[at + nox_60], ((data[nox_59] % 100u) * 8u), 71u);
    if nox_failed == 0u { out[at + nox_60] = nox_61; }
}

fn nox_body(nox_global: vec3<u32>) {
    structures(nox_global.x);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
