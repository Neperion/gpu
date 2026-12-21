
    }
    var h = 1u;
    h = hash(h, u32(c.at.x)); h = hash(h, u32(c.at.y)); h = hash(h, u32(c.at.z)); h = hash(h, c.mode);
    h = hash(h, c.last[0]); h = hash(h, c.last[1]); h = hash(h, c.last[2]); h = hash(h, c.vs[0].y); h = hash(h, c.vs[1].z);
    h = hash(h, v.x); h = hash(h, v.y); h = hash(h, v.z);
    h = hash(h, a[0]); h = hash(h, a[1]); h = hash(h, a[2]); h = hash(h, a[3]); h = hash(h, a[4]); h = hash(h, a[5]);
    h = hash(h, cells[0].mode); h = hash(h, cells[1].mode); h = hash(h, cells[2].mode);
    h = hash(h, cells[0].last[0]); h = hash(h, cells[1].last[1]); h = hash(h, cells[2].last[2]); h = hash(h, cells[1].last[0]);
    h = hash(h, av[0].x); h = hash(h, av[0].y); h = hash(h, av[1].y); h = hash(h, av[1].z);
    h = hash(h, aa[0][0]); h = hash(h, aa[0][1]); h = hash(h, aa[0][2]); h = hash(h, aa[1][0]); h = hash(h, aa[1][1]); h = hash(h, aa[1][2]);
    out[i] = h;
}
