//== unions_kernel
// kernel 'unions_kernel' (tests/zz_show.nox:462), written by the Nox compiler
@group(0) @binding(0) var<storage, read> data: array<u32>;
@group(0) @binding(1) var<storage, read_write> out: array<u32>;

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

struct Low {
    tag: u32,
    large: u32,
}

struct High {
    tag: u32,
    low: Low,
    spent: vec2<u32>,
}

struct Result_High_u32 {
    tag: u32,
    ok: u32,
    err: High,
}

struct Result_Low_u32 {
    tag: u32,
    ok: u32,
    err: Low,
}

struct Result_Low {
    tag: u32,
    err: Low,
}

struct Wide {
    tag: u32,
    large: u32,
}

struct Result_Wide_u32 {
    tag: u32,
    ok: u32,
    err: Wide,
}

struct nox_optional_Shape {
    has: bool,
    value: Shape,
}

struct Result_High {
    tag: u32,
    err: High,
}

struct nox_optional_Low {
    has: bool,
    value: Low,
}

struct Room {
    shape: Shape,
    at: vec2<f32>,
    seats: array<u32, 3>,
    kind: nox_optional_Low,
}

struct nox_optional_Room {
    has: bool,
    value: Room,
}

fn nox_equal_Line(a: Line, b: Line) -> bool {
    return all(a.from_ == b.from_) && all(a.to == b.to);
}

fn nox_equal_Shape(a: Shape, b: Shape) -> bool {
    if a.tag_ != b.tag_ { return false; }
    switch a.tag_ {
        case 1u: { return a.circle == b.circle; }
        case 2u: { return a.circle == b.circle; }
        case 3u: { return nox_equal_Line(a.line, b.line); }
        case 4u: { return a.count == b.count; }
        case 5u: { return a.tag == b.tag; }
        default: { }
    }
    return true;
}

fn nox_equal_arrayu32_3(a: array<u32, 3>, b: array<u32, 3>) -> bool {
    var x = a;
    var y = b;
    for (var k = 0u; k < 3u; k++) {
        if !(x[k] == y[k]) { return false; }
    }
    return true;
}

fn nox_equal_Low(a: Low, b: Low) -> bool {
    if a.tag != b.tag { return false; }
    switch a.tag {
        case 1u: { return a.large == b.large; }
        default: { }
    }
    return true;
}

fn nox_equal_nox_optional_Low(a: nox_optional_Low, b: nox_optional_Low) -> bool {
    return a.has == b.has && (!a.has || nox_equal_Low(a.value, b.value));
}

fn nox_equal_Room(a: Room, b: Room) -> bool {
    return nox_equal_Shape(a.shape, b.shape) && all(a.at == b.at) && nox_equal_arrayu32_3(a.seats, b.seats) && nox_equal_nox_optional_Low(a.kind, b.kind);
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

// size (tests/zz_show.nox:311)
fn size(this_: Shape) -> f32 {
    let nox_3 = this_;
    switch nox_3.tag_ {
        case 0u: {
            return 0.5f;
        }
        case 1u, 2u: {
            let r = nox_3.circle;
            return r * 2.0f;
        }
        case 3u: {
            let l = nox_3.line;
            let d = l.to - l.from_;
            return (d.x * d.x) + (d.y * d.y);
        }
        case 4u: {
            let n = nox_3.count;
            return f32(n);
        }
        case 5u, default: {
            let t = nox_3.tag;
            return f32(t) - 0.25f;
        }
    }
}

// grow (tests/zz_show.nox:333)
fn grow(this_: ptr<function, Shape>, by_how: f32) {
    switch (*this_).tag_ | 0u {
        case 1u, 2u: {
            (*this_).circle = (*this_).circle + by_how;
        }
        case 3u: {
            (*this_).line.to.y = (*this_).line.to.y - by_how;
        }
        case 4u: {
            if (*this_).count > 50u {
                (*this_) = Shape(1u, by_how, Line(), u32(), i32());
            } else {
                (*this_).count = (*this_).count + 1u;
            }
        }
        default: {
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

// even (tests/zz_show.nox:366)
fn even(x: u32) -> Result_Low {
    let nox_15 = half(x);
    if nox_15.tag != 0u {
        return Result_Low(1u, nox_15.err);
    }
    _ = nox_15.ok;
    return Result_Low(0u, Low());
}

// quarter (tests/zz_show.nox:371)
fn quarter(x: u32, spent: ptr<function, u32>) -> Result_High_u32 {
    (*spent) = (*spent) + 1u;
    let nox_14 = half(x);
    if nox_14.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_14.err, vec2<u32>()));
    }
    let h = nox_14.ok;
    (*spent) = (*spent) + 1u;
    if h > 400u {
        return Result_High_u32(1u, u32(), High(1u, Low(), vec2<u32>(h, x)));
    }
    let nox_16 = even(h);
    if nox_16.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_16.err, vec2<u32>()));
    }
    let nox_17 = half(h);
    if nox_17.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_17.err, vec2<u32>()));
    }
    return Result_High_u32(0u, nox_17.ok + 1u, High());
}

// wide (tests/zz_show.nox:382)
fn wide(x: u32) -> Result_Wide_u32 {
    var nox_19: Wide;
    var nox_21: Wide;
    if x == 0u {
        return Result_Wide_u32(1u, u32(), Wide(1u, u32()));
    }
    let nox_18 = half(x);
    if nox_18.tag != 0u {
        switch nox_18.err.tag {
            case 0u: { nox_19 = Wide(2u, u32()); }
            case 1u: { nox_19 = Wide(0u, nox_18.err.large); }
            default: { }
        }
        return Result_Wide_u32(1u, u32(), nox_19);
    }
    let nox_22 = nox_18.ok;
    let nox_20 = half(((x / 2u) * 2u));
    if nox_20.tag != 0u {
        switch nox_20.err.tag {
            case 0u: { nox_21 = Wide(2u, u32()); }
            case 1u: { nox_21 = Wide(0u, nox_20.err.large); }
            default: { }
        }
        return Result_Wide_u32(1u, u32(), nox_21);
    }
    return Result_Wide_u32(0u, nox_22 + nox_20.ok, Wide());
}

// both (tests/zz_show.nox:390)
fn both(x: u32) -> Result_High {
    let nox_32 = even(x);
    if nox_32.tag != 0u {
        return Result_High(1u, High(0u, nox_32.err, vec2<u32>()));
    }
    return Result_High(0u, High());
}

// alike (tests/zz_show.nox:397)
fn alike(a: Room, b: Room) -> u32 {
    var nox_37: nox_optional_Room;
    var n = u32(nox_equal_Room(a, b)) + (u32(!nox_equal_Shape(a.shape, b.shape)) * 2u);
    n = n + ((u32((a.shape.tag_ == 0u)) * 4u) + (u32(nox_equal_Shape(a.shape, Shape(4u, f32(), Line(), 3u, i32()))) * 8u));
    n = n + ((u32(nox_equal_arrayu32_3(a.seats, b.seats)) * 16u) + (u32((a.kind.has == b.kind.has && (!a.kind.has || nox_equal_Low(a.kind.value, b.kind.value)))) * 32u));
    if (b.seats[1u] % 2u) == 0u {
        nox_37 = nox_optional_Room(true, b);
    } else {
        nox_37 = nox_optional_Room();
    }
    let maybe = nox_37;
    return n + (u32((maybe.has && nox_equal_Room(maybe.value, a))) * 64u);
}

// unions (tests/zz_show.nox:405)
fn unions(i: u32) {
    var nox_26: u32;
    var nox_27: u32;
    var nox_28: nox_optional_Shape;
    var nox_29: Shape;
    var nox_33: nox_optional_Low;
    let nox_1 = i * 8u;
    let nox_2 = arrayLength(&out) - nox_1;
    var s = shape_of(data[i]);
    let was = size(s);
    grow(&s, 3.0f);
    out[nox_1] = bitcast<u32>(i32((((was * 4.0f) + size(s)) * 4.0f)));
    var shapes = array<Shape, 3>(s, Shape(0u, f32(), Line(), u32(), i32()), shape_of(i));
    var nox_4 = shapes[(i % 3u)];
    grow(&nox_4, 1.5f);
    shapes[(i % 3u)] = nox_4;
    var n = 0u;
    for (var nox_5 = 0u; nox_5 < 3u; nox_5++) {
        let nox_7 = (n * 3u) + u32((shapes[nox_5].tag_ == 0u));
        let nox_6 = shapes[nox_5];
        n = (nox_7 + (u32((nox_6.tag_ == 1u)) * 2u)) + u32(shapes[nox_5].tag_);
        let nox_8 = shapes[nox_5];
        if (nox_8.tag_ == 4u) && (nox_8.count > 10u) {
            let c = nox_8.count;
            n = n + c;
        } else {
            let nox_10 = shapes[nox_5];
            if nox_10.tag_ == 3u {
                let l_2 = nox_10.line;
                n = n + u32(l_2.from_.x);
            }
        }
    }
    out[nox_1 + 1u] = n;
    if shapes[2u].tag_ == 2u {
        shapes[2u].circle = 11.0f;
    }
    let nox_11 = shapes[2u];
    let side = select((0.5f + f32(i)), nox_11.circle, (nox_11.tag_ == 2u));
    let nox_13 = u32(side);
    let nox_12 = shapes[0u];
    out[nox_1 + 2u] = nox_13 + select(1000u, nox_12.count, (nox_12.tag_ == 4u));
    var spent = 0u;
    let r = quarter((data[i] % 2000u), &spent);
    switch r.tag {
        case 0u: {
            let q = r.ok;
            out[nox_1 + 3u] = q;
        }
        case 1u, default: {
            let e = r.err;
            switch e.tag {
                case 0u: {
                    let l_3 = e.low;
                    out[nox_1 + 3u] = 10000u + select(5u, l_3.large, (l_3.tag == 1u));
                }
                case 1u, default: {
                    let v = e.spent;
                    out[nox_1 + 3u] = (v.x * 3u) + v.y;
                }
            }
        }
    }
    let nox_24 = spent;
    let nox_23 = wide((i * 7u));
    out[nox_1 + 4u] = nox_24 + select(100u, nox_23.ok, (nox_23.tag == 0u));
    out[nox_1 + 5u] = 0u;
    let nox_25 = wide((i * 6u));
    if nox_25.tag == 1u {
        let e_2 = nox_25.err;
        if e_2.tag == 1u {
            nox_26 = 1u;
        } else {
            if e_2.tag == 2u {
                nox_27 = 2u;
            } else {
                nox_27 = e_2.large;
            }
            nox_26 = nox_27;
        }
        out[nox_1 + 5u] = nox_26;
    }
    if (i % 2u) == 0u {
        nox_28 = nox_optional_Shape(true, s);
    } else {
        nox_28 = nox_optional_Shape();
    }
    let maybe = nox_28;
    let nox_31 = u32(!!maybe.has);
    if maybe.has {
        nox_29 = maybe.value;
    } else {
        nox_29 = Shape(4u, f32(), Line(), 4u, i32());
    }
    let nox_30 = nox_29;
    out[nox_1 + 6u] = nox_31 + select(9u, nox_30.count, (nox_30.tag_ == 4u));
    out[nox_1 + 7u] = u32((both(i).tag == 0u));
    let room = Room(shape_of(i), vec2<f32>(1.0f, 2.0f), array<u32, 3>(i, 2u, 3u), nox_optional_Low(true, Low(0u, u32())));
    let nox_34 = shape_of(((i / 14u) * 14u));
    let nox_35 = vec2<f32>(1.0f, 2.0f);
    let nox_36 = array<u32, 3>(i, (2u + (i % 2u)), 3u);
    if (i % 3u) == 0u {
        nox_33 = nox_optional_Low(true, Low(1u, i));
    } else {
        nox_33 = nox_optional_Low(true, Low(0u, u32()));
    }
    let other = Room(nox_34, nox_35, nox_36, nox_33);
    out[nox_1 + 2u] = out[nox_1 + 2u] + ((alike(room, room) * 1000u) + (alike(room, other) * 200000u));
    let nox_38 = even((data[i] % 1000u));
    if !(nox_38.tag == 0u) {
        return;
    }
    out[nox_1 + 7u] = out[nox_1 + 7u] + 2u;
    s = Shape(4u, f32(), Line(), 70u + i, i32());
    out[nox_1 + 7u] = out[nox_1 + 7u] + s.count;
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    unions(nox_global.x);
}
