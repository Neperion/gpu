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

// Value(u32).fetch_add (std/atomic.nox:75)
fn Value_u32_fetch_add(this_at: u32, n: u32) -> u32 {
    return atomicAdd(&bins[this_at].raw, n);
}

// Value(u32).fetch_add (std/atomic.nox:75)
fn Value_u32_fetch_add_2(n: u32) -> u32 {
    return atomicAdd(&totals.seen.raw, n);
}

// Value(u32).load (std/atomic.nox:45)
fn Value_u32_load() -> u32 {
    return atomicLoad(&totals.seen.raw);
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    var nox_4: nox_optional_u32;
    var nox_5: nox_optional_u32;
    let x = data[nox_global.x];
    _ = Value_u32_fetch_add((x % 16u), 1u);
    _ = Value_u32_fetch_add_2(2u);
    _ = atomicMax(&totals.highest, (i32((x % 1000u)) - 500i));
    var nox_6 = (Value_u32_load() > 0u);
    if nox_6 {
        let nox_1 = 0u;
        let nox_2 = 5u;
        nox_4 = nox_optional_u32();
        loop {
            let nox_3 = atomicCompareExchangeWeak(&totals.weird, nox_1, nox_2);
            if nox_3.exchanged { break; }
            if nox_3.old_value != nox_1 { nox_4 = nox_optional_u32(true, nox_3.old_value); break; }
        }
        nox_5 = nox_4;
        nox_6 = nox_5.has;
    }
    if nox_6 {
        let was = nox_5.value;
        if was != 5u {
            totals.first = 99u;
        }
    }
}
