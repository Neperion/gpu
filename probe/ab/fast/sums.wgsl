//== sums
// kernel 'sums' (tests/zz_show.nox:879), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;
var<workgroup> tile: array<u32, 64>;
var<workgroup> most: atomic<u32>;

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>, @builtin(workgroup_id) nox_group: vec3<u32>, @builtin(local_invocation_index) nox_local_index: u32) {
    for (var nox_k0 = nox_local_index; nox_k0 < 64u; nox_k0 += 64u) {
        tile[nox_k0] = u32();
    }
    if nox_local_index == 0u {
        atomicStore(&most, u32());
    }
    workgroupBarrier();
    let k = nox_local_index;
    tile[k] = data[nox_global.x] % 1000u;
    _ = atomicMax(&most, tile[k]);
    workgroupBarrier();
    var size = 32u;
    while size > 0u {
        if k < size {
            tile[k] = tile[k] + tile[(k + size)];
        }
        workgroupBarrier();
        size = size / 2u;
    }
    if k == 0u {
        let nox_1 = nox_group.x * 2u;
        out[nox_1] = tile[0u];
        let nox_2 = (nox_group.x * 2u) + 1u;
        out[nox_2] = atomicLoad(&most);
    }
}
