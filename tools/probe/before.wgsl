@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    var c = Cell(vec3<i32>(1, 2, 3), 4u, array<u32, 3>(5u, 6u, i), array<vec3<u32>, 2>(vec3<u32>(1u), vec3<u32>(i)));
    var cells = array<Cell, 3>(c, c, c);
    var v = vec3<u32>(1u, 2u, i);
    var a = array<u32, 6>(1u, 2u, 3u, 4u, 5u, i);
    var av = array<vec3<u32>, 2>(vec3<u32>(7u), vec3<u32>(i));
    var aa = array<array<u32, 3>, 2>(array<u32, 3>(1u, 2u, i), array<u32, 3>(i, 2u, 1u));
    for (var k = 0u; k < data[i] % 7u; k++) {
        