//== sums
// kernel 'sums' (tests/zz_show.nox:879), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;
var<workgroup> tile: array<u32, 64>;
var<workgroup> most: atomic<u32>;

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

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_mul_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a * b;
    if any((b != u32()) & (a > u32(4294967295u) / b)) { nox_fail(n); }
    return r;
}

fn nox_body(nox_global: vec3<u32>, nox_group: vec3<u32>, nox_local_index: u32) {
    for (var nox_k0 = nox_local_index; nox_k0 < 64u; nox_k0 += 64u) {
        tile[nox_k0] = u32();
    }
    if nox_local_index == 0u {
        atomicStore(&most, u32());
    }
    workgroupBarrier();
    var nox_2: u32;
    let k = nox_local_index;
    let nox_1 = data[nox_index(nox_global.x, arrayLength(&data), 1u)] % 1000u;
    if nox_failed == 0u { tile[k] = nox_1; }
    if nox_failed == 0u { nox_2 = atomicMax(&most, tile[k]); }
    _ = nox_2;
    workgroupBarrier();
    var size = 32u;
    while size > 0u {
        if k < size {
            let nox_3 = nox_add_u32(tile[k], tile[nox_index(nox_add_u32(k, size, 2u), 64u, 3u)], 4u);
            if nox_failed == 0u { tile[k] = nox_3; }
        }
        workgroupBarrier();
        size = size / 2u;
    }
    if k == 0u {
        let nox_4 = nox_index(nox_mul_u32(nox_group.x, 2u, 5u), arrayLength(&out), 6u);
        let nox_5 = tile[0u];
        if nox_failed == 0u { out[nox_4] = nox_5; }
        let nox_6 = nox_index(nox_add_u32(nox_mul_u32(nox_group.x, 2u, 7u), 1u, 8u), arrayLength(&out), 9u);
        let nox_7 = atomicLoad(&most);
        if nox_failed == 0u { out[nox_6] = nox_7; }
    }
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>, @builtin(workgroup_id) nox_group: vec3<u32>, @builtin(local_invocation_index) nox_local_index: u32) {
    nox_body(nox_global, nox_group, nox_local_index);
    if nox_failed != 0u { nox_report(nox_global); }
}
