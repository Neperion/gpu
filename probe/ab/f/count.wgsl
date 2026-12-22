//== count
// kernel 'count' (tests/zz_show.nox:901), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;

struct Value_u32 {
    raw: atomic<u32>,
}
@group(0) @binding(1) var<storage, read_write> bins: array<Value_u32>;

struct Value_u32_2 {
    raw: atomic<u32>,
}

struct Totals {
    seen: Value_u32_2,
    first: u32,
    highest: atomic<i32>,
    weird: atomic<u32>,
}
@group(0) @binding(2) var<storage, read_write> totals: Totals;

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

// Set by a failed check (compiler/wgsl.nox).
@group(0) @binding(3) var<storage, read_write> nox_fault: NoxFault;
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

// Value(u32).fetch_add (std/atomic.nox:75)
fn Value_u32_fetch_add(this_at: u32, n: u32) -> u32 {
    var nox_2: u32;
    if nox_failed == 0u { nox_2 = atomicAdd(&bins[this_at].raw, n); }
    return nox_2;
}

// Value(u32).fetch_add (std/atomic.nox:75)
fn Value_u32_fetch_add_2(n: u32) -> u32 {
    var nox_3: u32;
    if nox_failed == 0u { nox_3 = atomicAdd(&totals.seen.raw, n); }
    return nox_3;
}

// Value(u32).load (std/atomic.nox:45)
fn Value_u32_load() -> u32 {
    return atomicLoad(&totals.seen.raw);
}

fn nox_body(nox_global: vec3<u32>) {
    var nox_4: i32;
    var nox_8: nox_optional_u32;
    var nox_9: nox_optional_u32;
    let x = data[nox_index(nox_global.x, arrayLength(&data), 1u)];
    let nox_1 = nox_index((x % 16u), arrayLength(&bins), 2u);
    _ = Value_u32_fetch_add(nox_1, 1u);
    _ = Value_u32_fetch_add_2(2u);
    if nox_failed == 0u { nox_4 = atomicMax(&totals.highest, nox_sub_i32(i32((x % 1000u)), 500i, 3u)); }
    _ = nox_4;
    var nox_10 = (Value_u32_load() > 0u);
    if nox_10 {
        let nox_5 = 0u;
        let nox_6 = 5u;
        nox_8 = nox_optional_u32();
        loop {
            if nox_failed != 0u { break; }
            let nox_7 = atomicCompareExchangeWeak(&totals.weird, nox_5, nox_6);
            if nox_7.exchanged { break; }
            if nox_7.old_value != nox_5 { nox_8 = nox_optional_u32(true, nox_7.old_value); break; }
        }
        nox_9 = nox_8;
        nox_10 = nox_9.has;
    }
    if nox_10 {
        let was = nox_9.value;
        if was != 5u {
            if nox_failed == 0u { totals.first = 99u; }
        }
    }
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
