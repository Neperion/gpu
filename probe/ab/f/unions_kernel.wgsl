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

fn nox_neg_i32(a: i32, n: u32) -> i32 {
    if any(a == i32(-2147483647i - 1i)) { nox_fail(n); }
    return -a;
}

fn nox_add_u32(a: u32, b: u32, n: u32) -> u32 {
    let r = a + b;
    if any(b > ~a) { nox_fail(n); }
    return r;
}

fn nox_i32_from_f32(x: f32, n: u32) -> i32 {
    if any(!((f32(x) >= f32(-2147483648.0f)) & (f32(x) < f32(2147483648.0f)))) { nox_fail(n); }
    return i32(x);
}

fn nox_u32_from_f32(x: f32, n: u32) -> u32 {
    if any(!((f32(x) > f32(-1.0f)) & (f32(x) < f32(4294967296.0f)))) { nox_fail(n); }
    return u32(x);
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
            return Shape(5u, f32(), Line(), u32(), nox_neg_i32(i32(n), 5u));
        }
    }
}

// size (tests/zz_show.nox:311)
fn size(this_: Shape) -> f32 {
    let nox_4 = this_;
    switch nox_4.tag_ {
        case 0u: {
            return 0.5f;
        }
        case 1u, 2u: {
            let r = nox_4.circle;
            return r * 2.0f;
        }
        case 3u: {
            let l = nox_4.line;
            let d = l.to - l.from_;
            return (d.x * d.x) + (d.y * d.y);
        }
        case 4u: {
            let n = nox_4.count;
            return f32(n);
        }
        case 5u, default: {
            let t = nox_4.tag;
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
                (*this_).count = nox_add_u32((*this_).count, 1u, 6u);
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
    let nox_23 = half(x);
    if nox_23.tag != 0u {
        return Result_Low(1u, nox_23.err);
    }
    _ = nox_23.ok;
    return Result_Low(0u, Low());
}

// quarter (tests/zz_show.nox:371)
fn quarter(x: u32, spent: ptr<function, u32>) -> Result_High_u32 {
    (*spent) = nox_add_u32((*spent), 1u, 24u);
    let nox_22 = half(x);
    if nox_22.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_22.err, vec2<u32>()));
    }
    let h = nox_22.ok;
    (*spent) = nox_add_u32((*spent), 1u, 25u);
    if h > 400u {
        return Result_High_u32(1u, u32(), High(1u, Low(), vec2<u32>(h, x)));
    }
    let nox_24 = even(h);
    if nox_24.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_24.err, vec2<u32>()));
    }
    let nox_25 = half(h);
    if nox_25.tag != 0u {
        return Result_High_u32(1u, u32(), High(0u, nox_25.err, vec2<u32>()));
    }
    return Result_High_u32(0u, nox_add_u32(nox_25.ok, 1u, 26u), High());
}

// wide (tests/zz_show.nox:382)
fn wide(x: u32) -> Result_Wide_u32 {
    var nox_33: Wide;
    var nox_35: Wide;
    if x == 0u {
        return Result_Wide_u32(1u, u32(), Wide(1u, u32()));
    }
    let nox_32 = half(x);
    if nox_32.tag != 0u {
        switch nox_32.err.tag {
            case 0u: { nox_33 = Wide(2u, u32()); }
            case 1u: { nox_33 = Wide(0u, nox_32.err.large); }
            default: { }
        }
        return Result_Wide_u32(1u, u32(), nox_33);
    }
    let nox_36 = nox_32.ok;
    let nox_34 = half(nox_mul_u32((x / 2u), 2u, 35u));
    if nox_34.tag != 0u {
        switch nox_34.err.tag {
            case 0u: { nox_35 = Wide(2u, u32()); }
            case 1u: { nox_35 = Wide(0u, nox_34.err.large); }
            default: { }
        }
        return Result_Wide_u32(1u, u32(), nox_35);
    }
    return Result_Wide_u32(0u, nox_add_u32(nox_36, nox_34.ok, 36u), Wide());
}

// both (tests/zz_show.nox:390)
fn both(x: u32) -> Result_High {
    let nox_53 = even(x);
    if nox_53.tag != 0u {
        return Result_High(1u, High(0u, nox_53.err, vec2<u32>()));
    }
    return Result_High(0u, High());
}

// alike (tests/zz_show.nox:397)
fn alike(a: Room, b: Room) -> u32 {
    var nox_60: nox_optional_Room;
    var n = nox_add_u32(u32(nox_equal_Room(a, b)), nox_mul_u32(u32(!nox_equal_Shape(a.shape, b.shape)), 2u, 47u), 48u);
    n = nox_add_u32(n, nox_add_u32(nox_mul_u32(u32((a.shape.tag_ == 0u)), 4u, 49u), nox_mul_u32(u32(nox_equal_Shape(a.shape, Shape(4u, f32(), Line(), 3u, i32()))), 8u, 50u), 51u), 52u);
    n = nox_add_u32(n, nox_add_u32(nox_mul_u32(u32(nox_equal_arrayu32_3(a.seats, b.seats)), 16u, 53u), nox_mul_u32(u32((a.kind.has == b.kind.has && (!a.kind.has || nox_equal_Low(a.kind.value, b.kind.value)))), 32u, 54u), 55u), 56u);
    if (b.seats[1u] % 2u) == 0u {
        nox_60 = nox_optional_Room(true, b);
    } else {
        nox_60 = nox_optional_Room();
    }
    let maybe = nox_60;
    return nox_add_u32(n, nox_mul_u32(u32((maybe.has && nox_equal_Room(maybe.value, a))), 64u, 57u), 58u);
}

// unions (tests/zz_show.nox:405)
fn unions(i: u32) {
    var nox_17: f32;
    var nox_43: u32;
    var nox_44: u32;
    var nox_46: nox_optional_Shape;
    var nox_48: Shape;
    var nox_55: nox_optional_Low;
    let nox_1 = nox_mul_u32(i, 8u, 1u);
    let nox_2 = nox_slice(nox_1, arrayLength(&out), arrayLength(&out), 2u);
    let nox_3 = nox_slice(0u, 8u, nox_2, 3u);
    var s = shape_of(data[nox_index(i, arrayLength(&data), 4u)]);
    let was = size(s);
    grow(&s, 3.0f);
    let nox_5 = nox_index(0u, nox_3, 7u);
    let nox_6 = bitcast<u32>(nox_i32_from_f32((((was * 4.0f) + size(s)) * 4.0f), 8u));
    if nox_failed == 0u { out[nox_1 + nox_5] = nox_6; }
    var shapes = array<Shape, 3>(s, Shape(0u, f32(), Line(), u32(), i32()), shape_of(i));
    var nox_7 = shapes[(i % 3u)];
    grow(&nox_7, 1.5f);
    shapes[(i % 3u)] = nox_7;
    var n = 0u;
    for (var nox_8 = 0u; nox_8 < 3u && nox_failed == 0u; nox_8++) {
        let nox_10 = nox_add_u32(nox_mul_u32(n, 3u, 9u), u32((shapes[nox_8].tag_ == 0u)), 10u);
        let nox_9 = shapes[nox_8];
        n = nox_add_u32(nox_add_u32(nox_10, nox_mul_u32(u32((nox_9.tag_ == 1u)), 2u, 11u), 12u), u32(shapes[nox_8].tag_), 13u);
        let nox_11 = shapes[nox_8];
        if (nox_11.tag_ == 4u) && (nox_11.count > 10u) {
            let c = nox_11.count;
            n = nox_add_u32(n, c, 14u);
        } else {
            let nox_13 = shapes[nox_8];
            if nox_13.tag_ == 3u {
                let l_2 = nox_13.line;
                n = nox_add_u32(n, nox_u32_from_f32(l_2.from_.x, 17u), 18u);
            }
        }
    }
    let nox_14 = nox_index(1u, nox_3, 19u);
    let nox_15 = n;
    if nox_failed == 0u { out[nox_1 + nox_14] = nox_15; }
    if shapes[2u].tag_ == 2u {
        shapes[2u].circle = 11.0f;
    }
    let nox_16 = shapes[2u];
    if nox_16.tag_ == 2u {
        nox_17 = nox_16.circle;
    } else {
        nox_17 = 0.5f + f32(i);
    }
    let side = nox_17;
    let nox_18 = nox_index(2u, nox_3, 20u);
    let nox_20 = nox_u32_from_f32(side, 21u);
    let nox_19 = shapes[0u];
    let nox_21 = nox_add_u32(nox_20, select(1000u, nox_19.count, (nox_19.tag_ == 4u)), 22u);
    if nox_failed == 0u { out[nox_1 + nox_18] = nox_21; }
    var spent = 0u;
    let r = quarter((data[nox_index(i, arrayLength(&data), 23u)] % 2000u), &spent);
    switch r.tag {
        case 0u: {
            let q = r.ok;
            let nox_26 = nox_index(3u, nox_3, 27u);
            if nox_failed == 0u { out[nox_1 + nox_26] = q; }
        }
        case 1u, default: {
            let e = r.err;
            switch e.tag {
                case 0u: {
                    let l_3 = e.low;
                    let nox_27 = nox_index(3u, nox_3, 28u);
                    let nox_28 = nox_add_u32(10000u, select(5u, l_3.large, (l_3.tag == 1u)), 29u);
                    if nox_failed == 0u { out[nox_1 + nox_27] = nox_28; }
                }
                case 1u, default: {
                    let v = e.spent;
                    let nox_29 = nox_index(3u, nox_3, 30u);
                    let nox_30 = nox_add_u32(nox_mul_u32(v.x, 3u, 31u), v.y, 32u);
                    if nox_failed == 0u { out[nox_1 + nox_29] = nox_30; }
                }
            }
        }
    }
    let nox_31 = nox_index(4u, nox_3, 33u);
    let nox_38 = spent;
    let nox_37 = wide(nox_mul_u32(i, 7u, 34u));
    let nox_39 = nox_add_u32(nox_38, select(100u, nox_37.ok, (nox_37.tag == 0u)), 37u);
    if nox_failed == 0u { out[nox_1 + nox_31] = nox_39; }
    let nox_40 = nox_index(5u, nox_3, 38u);
    if nox_failed == 0u { out[nox_1 + nox_40] = 0u; }
    let nox_41 = wide(nox_mul_u32(i, 6u, 39u));
    if nox_41.tag == 1u {
        let e_2 = nox_41.err;
        let nox_42 = nox_index(5u, nox_3, 40u);
        if e_2.tag == 1u {
            nox_43 = 1u;
        } else {
            if e_2.tag == 2u {
                nox_44 = 2u;
            } else {
                if e_2.tag != 0u { nox_fail(41u); }
                nox_44 = e_2.large;
            }
            nox_43 = nox_44;
        }
        let nox_45 = nox_43;
        if nox_failed == 0u { out[nox_1 + nox_42] = nox_45; }
    }
    if (i % 2u) == 0u {
        nox_46 = nox_optional_Shape(true, s);
    } else {
        nox_46 = nox_optional_Shape();
    }
    let maybe = nox_46;
    let nox_47 = nox_index(6u, nox_3, 42u);
    let nox_50 = u32(!!maybe.has);
    if maybe.has {
        nox_48 = maybe.value;
    } else {
        nox_48 = Shape(4u, f32(), Line(), 4u, i32());
    }
    let nox_49 = nox_48;
    let nox_51 = nox_add_u32(nox_50, select(9u, nox_49.count, (nox_49.tag_ == 4u)), 43u);
    if nox_failed == 0u { out[nox_1 + nox_47] = nox_51; }
    let nox_52 = nox_index(7u, nox_3, 44u);
    let nox_54 = u32((both(i).tag == 0u));
    if nox_failed == 0u { out[nox_1 + nox_52] = nox_54; }
    let room = Room(shape_of(i), vec2<f32>(1.0f, 2.0f), array<u32, 3>(i, 2u, 3u), nox_optional_Low(true, Low(0u, u32())));
    let nox_56 = shape_of(nox_mul_u32((i / 14u), 14u, 45u));
    let nox_57 = vec2<f32>(1.0f, 2.0f);
    let nox_58 = array<u32, 3>(i, (2u + (i % 2u)), 3u);
    if (i % 3u) == 0u {
        nox_55 = nox_optional_Low(true, Low(1u, i));
    } else {
        nox_55 = nox_optional_Low(true, Low(0u, u32()));
    }
    let other = Room(nox_56, nox_57, nox_58, nox_55);
    let nox_59 = nox_index(2u, nox_3, 46u);
    let nox_61 = nox_add_u32(out[nox_1 + nox_59], nox_add_u32(nox_mul_u32(alike(room, room), 1000u, 59u), nox_mul_u32(alike(room, other), 200000u, 60u), 61u), 62u);
    if nox_failed == 0u { out[nox_1 + nox_59] = nox_61; }
    let nox_62 = even((data[nox_index(i, arrayLength(&data), 63u)] % 1000u));
    if !(nox_62.tag == 0u) {
        return;
    }
    let nox_63 = nox_index(7u, nox_3, 64u);
    let nox_64 = nox_add_u32(out[nox_1 + nox_63], 2u, 65u);
    if nox_failed == 0u { out[nox_1 + nox_63] = nox_64; }
    s = Shape(4u, f32(), Line(), nox_add_u32(70u, i, 66u), i32());
    let nox_65 = nox_index(7u, nox_3, 67u);
    if s.tag_ != 4u { nox_fail(68u); }
    let nox_66 = nox_add_u32(out[nox_1 + nox_65], s.count, 69u);
    if nox_failed == 0u { out[nox_1 + nox_65] = nox_66; }
}

fn nox_body(nox_global: vec3<u32>) {
    unions(nox_global.x);
}

@compute @workgroup_size(16)
fn main(@builtin(global_invocation_id) nox_global: vec3<u32>) {
    nox_body(nox_global);
    if nox_failed != 0u { nox_report(nox_global); }
}
