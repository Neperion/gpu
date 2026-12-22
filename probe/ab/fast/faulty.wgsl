//== faulty
// kernel 'faulty' (tests/zz_show.nox:918), written by the Nox compiler

struct Fault {
    item: u32,
    how: u32,
    spare: u32,
    done: u32,
}
@group(0) @binding(0) var<storage, read_write> items: array<Fault>;

struct nox_optional_u32 {
    has: bool,
    value: u32,
}

struct Line {
    from_: vec2<f32>,
    to: vec2<f32>,
}

struct Shape {
    tag_: u32,
    circle: f32,
    line: Line,
    count: u32,
    tag: i32,
}

// shape_of (tests/zz_show.nox:287)
fn shape_of(x: u32) -> Shape {
    let n = x % 100u;
    switch x % 7u {
        case 0u: {
            return Shape(0u, f32(), Line(), u32(), i32());
        }
        case 1u: {
            return Shape(1u, f32(n), Line(), u32(), i32());
        }
        case 2u: {
            return Shape(2u, f32(n) * 0.5f, Line(), u32(), i32());
        }
        case 3u: {
            return Shape(3u, f32(), Line(vec2<f32>(f32(n), 1.0f), vec2<f32>(2.0f, f32(n))), u32(), i32());
        }
        case 4u, 5u: {
            return Shape(4u, f32(), Line(), n, i32());
        }
        default: {
            return Shape(5u, f32(), Line(), u32(), -i32(n));
        }
    }
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    var nox_2: nox_optional_u32;
    var nox_5: bool;
    if nox_global.x >= arrayLength(&items) {
        return;
    }
    let nox_1 = nox_global.x;
    items[nox_1].spare = 1u;
    switch items[nox_1].how {
        case 1u: {
            items[nox_1].spare = items[(items[nox_1].item + 1000u)].item;
        }
        case 2u: {
            items[nox_1].spare = items[nox_1].item + 4294967280u;
        }
        case 3u: {
            items[nox_1].spare = 5u / (items[nox_1].item - items[nox_1].item);
        }
        case 4u: {
            items[nox_1].spare = 1u << (items[nox_1].item * 40u);
        }
        case 5u: {
            items[nox_1].spare = u32((3i - (i32(items[nox_1].item) * 100i)));
        }
        case 6u: {
        }
        case 7u: {
        }
        case 8u: {
            if items[nox_1].item > 0u {
                nox_2 = nox_optional_u32();
            } else {
                nox_2 = nox_optional_u32(true, 1u);
            }
            let none = nox_2;
            items[nox_1].spare = none.value;
        }
        case 9u: {
            loop {
                items[nox_1].spare = items[(items[nox_1].item + 5000u)].how;
            }
        }
        case 10u: {
            items[nox_1].spare = (items[nox_1].item % 100u) + 4294967280u;
        }
        case 11u: {
            items[nox_1].spare = (items[nox_1].item % 100u) * 268435456u;
        }
        case 12u: {
            items[nox_1].spare = bitcast<u32>((i32((items[nox_1].item % 100u)) * -268435456i));
        }
        case 13u: {
            items[nox_1].spare = bitcast<u32>((-2147483647i - i32((items[nox_1].item % 100u))));
        }
        case 14u: {
            let nox_3 = shape_of(items[nox_1].item);
            items[nox_1].spare = nox_3.count;
        }
        case 15u: {
            loop {
                nox_5 = false;
                for (var k = 0u; k < 100u; k++) {
                    if items[((items[nox_1].item + k) + 5000u)].how != 90u {
                        {
                            items[nox_1].spare = 7u;
                        }
                        nox_5 = true;
                        break;
                    }
                }
                if nox_5 {
                    continue;
                }
                {
                    items[nox_1].spare = 7u;
                }
            }
        }
        default: {
        }
    }
    items[nox_1].done = 1u;
}
