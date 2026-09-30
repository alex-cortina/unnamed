// Fitted dressing for the Spellsworn opening cell block. Metres, Y up.
// The caller owns materials, mesh collection/export and the level architecture.
export function addProps(api) {
  const {T, world, block, beam, mesh, mat, palette: p} = api;
  const obstacles = [];
  const counts = {benches: 0, barrels: 0, crates: 0, banners: 0, chains: 0};
  let seed = 73049;
  const rand = (a = 0, b = 1) => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return a + (b - a) * seed / 4294967296;
  };
  const dark = mat('#252629');
  const pottery = mat('#766555');
  const potteryEdge = mat('#8c7962');
  const water = mat('#252d32', {roughness: .3});
  const strawLight = mat('#918166');
  const strawDark = mat('#675e48');
  const clothHem = mat('#584039');
  const woodVariation = [p.wood, p.woodLight, p.woodDark];
  const stoneMaterials = Array.isArray(p.stone) ? p.stone : [p.stone];

  function group(name, x, y, z, yaw = 0) {
    const g = new T.Group();
    g.name = name;
    g.position.set(x, y, z);
    g.rotation.y = yaw;
    world.add(g);
    return g;
  }
  function solid(x, z, width, depth) {
    obstacles.push([x - width / 2, z - depth / 2, width, depth]);
  }
  function torus(parent, x, y, z, radius, thickness, material, rotation = 0, arc = Math.PI * 2) {
    const m = mesh(new T.TorusGeometry(radius, thickness, 4, 12, arc), material, parent);
    m.position.set(x, y, z);
    m.rotation.x = rotation;
    return m;
  }
  function peg(parent, x, y, z, r = .025) {
    const m = mesh(new T.CylinderGeometry(r, r, .016, 6), p.iron, parent);
    m.position.set(x, y, z);
    return m;
  }

  function bench(x, z, length, yaw = 0) {
    const g = group('Worn wooden bench', x, 0, z, yaw);
    // Separate battered planks leave dark seams across the seat.
    for (let j = 0; j < 3; j++) {
      const sz = (j - 1) * .18;
      block(rand(-.015, .015), .59 + rand(-.009, .009), sz,
        length + rand(-.055, .035), .12, .16, woodVariation[j], rand(-.005, .005), g);
      for (let i = 0; i < 5; i++) {
        const gx = rand(-length * .35, length * .35);
        const gz = sz + rand(-.045, .045);
        beam([gx, .656, gz], [Math.min(length * .47, gx + rand(.18, .62)), .656, gz + rand(-.008, .008)],
          .005, p.woodDark, g);
      }
      for (const side of [-1, 1]) peg(g, side * (length / 2 - .23), .657, sz);
    }
    for (const xSide of [-1, 1]) {
      const lx = xSide * (length / 2 - .22);
      for (const zSide of [-1, 1]) {
        const leg = block(lx, .28, zSide * .20, .13, .53, .14, p.woodDark, 0, g);
        leg.rotation.z = -.035 * xSide;
      }
      block(lx, .46, 0, .17, .13, .57, p.woodLight, 0, g);
      block(lx, .14, 0, .12, .12, .48, p.wood, 0, g);
    }
    block(0, .24, 0, length - .32, .13, .11, p.woodDark, 0, g);
    const quarterTurn = Math.abs(Math.sin(yaw)) > .5;
    solid(x, z, quarterTurn ? .60 : length, quarterTurn ? length : .60);
    counts.benches++;
  }

  function barrel(x, z, radius, height, yaw = 0) {
    const g = group('Oak stave barrel', x, 0, z, yaw);
    const segments = 12;
    const levels = [0, .12, .48, .85, 1];
    const bulges = [.85, .93, 1, .94, .86];
    for (let side = 0; side < segments; side++) {
      const a0 = (side + .035) * Math.PI * 2 / segments;
      const a1 = (side + .965) * Math.PI * 2 / segments;
      const positions = [];
      for (let row = 0; row < levels.length - 1; row++) {
        const point = (a, i) => [Math.cos(a) * radius * bulges[i], levels[i] * height + .02,
          Math.sin(a) * radius * bulges[i]];
        const a = point(a0, row), b = point(a1, row), c = point(a1, row + 1), d = point(a0, row + 1);
        positions.push(...a, ...d, ...b, ...b, ...d, ...c);
      }
      const geometry = new T.BufferGeometry();
      geometry.setAttribute('position', new T.Float32BufferAttribute(positions, 3));
      geometry.computeVertexNormals();
      mesh(geometry, woodVariation[side % 3], g);
      if (side % 3 === 0) {
        const a = (a0 + a1) / 2;
        beam([Math.cos(a) * radius * .98, height * .30, Math.sin(a) * radius * .98],
          [Math.cos(a) * radius * 1.003, height * .64, Math.sin(a) * radius * 1.003],
          .006, p.woodDark, g);
      }
    }
    for (const [at, bulge] of [[.12, .94], [.32, .99], [.75, .98], [.92, .91]]) {
      // Flat iron straps, not round wire hoops.
      const r = radius * bulge + .015;
      const ring = mesh(new T.CylinderGeometry(r, r, .072, 12, 1, true), p.iron, g);
      ring.position.y = height * at + .02;
      for (let j = 0; j < 6; j++) {
        const a = j * Math.PI / 3;
        const bolt = mesh(new T.IcosahedronGeometry(.024, 0), p.rust, g);
        bolt.position.set(Math.cos(a) * (r + .009), ring.position.y, Math.sin(a) * (r + .009));
      }
    }
    const lidRadius = radius * .83;
    for (let j = -2; j <= 2; j++) {
      const zz = j * lidRadius * .365;
      const half = Math.sqrt(Math.max(.01, lidRadius * lidRadius - zz * zz));
      block(0, height + .007, zz, half * 2, .035, lidRadius * .345,
        woodVariation[(j + 3) % 3], 0, g);
    }
    torus(g, 0, height + .018, 0, radius * .85, .018, p.iron, Math.PI / 2);
    block(.10, height + .031, -.025, .11, .025, .09, p.woodDark, .3, g);
    solid(x, z, radius * 2, radius * 2);
    counts.barrels++;
  }

  function crate(x, z, width, height, depth, yaw = 0) {
    const g = group('Braced timber crate', x, 0, z, yaw);
    block(0, height / 2, 0, width * .92, height * .95, depth * .92, p.woodDark, 0, g);
    const boards = Math.max(3, Math.round(width / .22));
    for (let i = 0; i < boards; i++) {
      const xx = -width / 2 + (i + .5) * width / boards;
      for (const sign of [-1, 1])
        block(xx, height / 2, sign * depth / 2, width / boards - .018, height - .06,
          .056, woodVariation[i % 3], 0, g);
      block(xx, height, 0, width / boards - .014, .063, depth,
        woodVariation[(i + 1) % 3], 0, g);
    }
    for (let i = 0; i < 4; i++) {
      const zz = -depth / 2 + (i + .5) * depth / 4;
      for (const sign of [-1, 1])
        block(sign * width / 2, height / 2, zz, .065, height - .06,
          depth / 4 - .018, woodVariation[(i + 2) % 3], 0, g);
    }
    for (const sign of [-1, 1]) {
      for (const xx of [-width / 2 + .075, width / 2 - .075]) {
        block(xx, height / 2, sign * (depth / 2 + .037), .12, height, .085, p.woodLight, 0, g);
        for (const yy of [.12, height - .12]) {
          const nail = mesh(new T.IcosahedronGeometry(.024, 0), p.iron, g);
          nail.position.set(xx, yy, sign * (depth / 2 + .085));
        }
      }
      for (const yy of [.085, height - .06])
        block(0, yy, sign * (depth / 2 + .04), width, .12, .09, p.wood, 0, g);
      const diagonal = block(0, height / 2, sign * (depth / 2 + .10),
        Math.hypot(width - .16, height - .12), .115, .065, p.woodLight, 0, g);
      diagonal.rotation.z = Math.atan2(height - .12, width - .16) * sign;
    }
    const w = Math.abs(Math.cos(yaw)) * width + Math.abs(Math.sin(yaw)) * depth;
    const d = Math.abs(Math.sin(yaw)) * width + Math.abs(Math.cos(yaw)) * depth;
    solid(x, z, w, d);
    counts.crates++;
  }

  function bowl(x, z, scale = 1) {
    const profile = [[.02, .02], [.13, .025], [.23, .14], [.255, .22],
      [.24, .24], [.218, .20], [.185, .105], [.09, .065], [.02, .065]];
    const g = group('Earthenware bowl', x, 0, z);
    const potteryMesh = mesh(new T.LatheGeometry(profile.map(([r, y]) => new T.Vector2(r, y)), 10), pottery, g);
    potteryMesh.scale.setScalar(scale);
    torus(g, 0, .23 * scale, 0, .246 * scale, .013 * scale, potteryEdge, Math.PI / 2);
    const disk = mesh(new T.CircleGeometry(.163 * scale, 10), water, g);
    disk.rotation.x = -Math.PI / 2;
    disk.position.y = .094 * scale;
  }

  function pallet(x, z) {
    const g = group('Prison straw pallet', x, 0, z);
    for (const xx of [-.32, .32]) block(xx, .115, 0, .12, .19, 1.93, p.woodDark, 0, g);
    for (let i = 0; i < 7; i++) block(0, .19, -.82 + i * .27, .79, .085, .23, woodVariation[i % 3], 0, g);
    block(0, .28, 0, .77, .15, 1.85, strawDark, 0, g);
    for (let i = 0; i < 68; i++) {
      const px = rand(-.4, .4), pz = rand(-.92, .92);
      const length = rand(.09, .38), y = rand(.34, .365);
      beam([px, y, pz], [px + rand(-.085, .085), y + .009, pz + length],
        rand(.006, .012), i % 3 ? p.straw : strawLight, g);
    }
    // A lumpy pillow and short faded blanket leave the rough straw readable.
    const pillow = mesh(new T.IcosahedronGeometry(.27, 1), clothHem, g);
    pillow.position.set(0, .40, -.63); pillow.scale.set(1.15, .30, .65);
    const positions = [];
    const xs = [-.42, -.31, 0, .31, .42], zs = [-.22, .02, .35, .63, .83];
    const point = (i, j) => [xs[i], (i === 0 || i === 4 ? .18 : .381) + Math.sin(j * 2 + i) * .018, zs[j]];
    for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) {
      const a = point(i, j), b = point(i + 1, j), c = point(i + 1, j + 1), d = point(i, j + 1);
      positions.push(...a, ...c, ...b, ...a, ...d, ...c);
    }
    const geo = new T.BufferGeometry();
    geo.setAttribute('position', new T.Float32BufferAttribute(positions, 3)); geo.computeVertexNormals();
    mesh(geo, p.clothDark, g);
    solid(x, z, .84, 2.05);
  }

  function banner(x, z, top = 3.6, width = .85, height = 2.2) {
    const g = group('Ragged prison banner', x, top, z);
    beam([-width * .68, .06, -.015], [width * .68, .06, -.015], .036, p.woodDark, g);
    for (const sign of [-1, 1]) {
      beam([sign * width * .60, .06, -.03], [sign * width * .60, .06, -.18], .033, p.iron, g);
      torus(g, sign * width * .30, .012, 0, .047, .010, p.iron);
    }
    const columns = 8, rows = 10;
    const rag = [0, -.18, -.07, -.25, -.09, -.33, -.10, -.20, .02];
    const wave = (xx, yy) => .022 + Math.sin(xx * 12 + yy * 2.4) * .037 + Math.pow(-yy / height, 2) * .025;
    const vertex = (i, j) => {
      const xx = -width / 2 + i * width / columns;
      const yy = -height * j / rows + (j === rows ? rag[i] : 0);
      return [xx, yy, wave(xx, yy)];
    };
    for (let i = 0; i < columns; i++) for (let j = 0; j < rows; j++) {
      const a = vertex(i, j), b = vertex(i + 1, j), c = vertex(i + 1, j + 1), d = vertex(i, j + 1);
      const geo = new T.BufferGeometry();
      geo.setAttribute('position', new T.Float32BufferAttribute([...a, ...c, ...b, ...a, ...d, ...c], 3));
      geo.computeVertexNormals();
      mesh(geo, (i === 0 || i === columns - 1) ? clothHem : p.cloth, g);
    }
    const stroke = (points, thickness = .016) => {
      for (let i = 0; i < points.length - 1; i++) {
        const [ax, ay] = points[i], [bx, by] = points[i + 1];
        const steps = Math.max(1, Math.ceil(Math.hypot(bx - ax, by - ay) / .08));
        for (let j = 0; j < steps; j++) {
          const t0 = j / steps, t1 = (j + 1) / steps;
          const x0 = ax + (bx - ax) * t0, y0 = ay + (by - ay) * t0;
          const x1 = ax + (bx - ax) * t1, y1 = ay + (by - ay) * t1;
          beam([x0, y0, wave(x0, y0) + .015], [x1, y1, wave(x1, y1) + .015], thickness, p.glyph, g);
        }
      }
    };
    // One consistent fictional prison sigil, woven into each faded cloth.
    stroke([[0, -.30], [0, -1.78]]);
    stroke([[0, -.48], [-.22, -.82], [0, -1.03], [.22, -.82], [0, -.48]]);
    stroke([[-.12, -.30], [0, -.42], [.12, -.30]]);
    stroke([[-.16, -1.12], [0, -1.34], [.16, -1.12]]);
    stroke([[-.11, -1.62], [0, -1.78], [.11, -1.62]]);
    counts.banners++;
  }

  function wallChain(x, z, top, length) {
    const g = group('Hanging iron chain', x, top, z);
    block(0, .04, -.028, .16, .20, .045, p.iron, 0, g);
    const bolt = mesh(new T.IcosahedronGeometry(.039, 0), p.rust, g);
    bolt.position.set(0, .065, .015);
    torus(g, 0, -.035, .032, .062, .019, p.iron);
    const links = Math.floor(length / .105);
    for (let i = 0; i < links; i++) {
      const xx = Math.sin(i * .38) * .035;
      const link = torus(g, xx, -.15 - i * .105, .035 + i * .006, .052, .013, i % 5 === 0 ? p.rust : p.iron);
      link.scale.y = 1.4;
      link.rotation.y = i % 2 ? Math.PI / 2 : .12;
    }
    const shackle = torus(g, .015, -.16 - links * .105, .06 + links * .006,
      .112, .025, p.iron, 0, Math.PI * 1.72);
    shackle.rotation.z = -.45;
    block(.055, -.255 - links * .105, .06 + links * .006, .085, .06, .075, p.rust, .15, g);
    counts.chains++;
  }

  bench(-7.0, -.3, 2.2, Math.PI / 2);
  bench(0, -6.2, 2.1);
  pallet(-6.7, -5.4);
  bowl(-6.9, -4.15, .8);
  barrel(6.9, -1.9, .43, 1.06, .2);
  barrel(6.0, -1.75, .35, .86, -.12);
  barrel(-6.9, 4.9, .39, .96, .7);
  crate(6.7, 5.7, .96, .89, .90, .04);
  crate(5.67, 5.98, .64, .59, .64, -.10);
  banner(-2.5, -3.05);
  banner(7.35, -3.05);
  wallChain(-.7, -6.49, 2.25, 1.12);
  wallChain(.7, -6.49, 2.25, .87);
  wallChain(5.35, -6.49, 2.13, 1.21);

  // Handfuls of rubble sit against walls, not across the escape route.
  const rubbleZones = [[-7.45, 2.2, .30, 1.0], [-2.12, -6.25, .27, .48],
    [2.10, -5.82, .22, .8], [7.2, .75, .4, .7], [4.25, 6.15, .65, .25],
    [-5.6, 6.42, 1.0, .24], [-1.9, -3.0, .24, .25]];
  for (const [x, z, sx, sz] of rubbleZones) for (let i = 0; i < 9; i++) {
    const stone = mesh(new T.IcosahedronGeometry(rand(.075, .17), 0),
      stoneMaterials[Math.floor(rand(0, stoneMaterials.length))]);
    stone.position.set(x + rand(-sx, sx), rand(.035, .07), z + rand(-sz, sz));
    stone.scale.set(rand(.8, 1.5), rand(.35, .7), rand(.8, 1.5));
    stone.rotation.set(rand(0, 1), rand(0, Math.PI * 2), rand(0, 1));
  }
  const mossZones = [[-7.49, -2.28], [-7.32, 1.54], [7.49, -1.02], [4.27, -6.4],
    [-2.01, -4.32], [2.11, -6.43], [-4.2, 6.49], [2.2, 6.43], [7.30, 4.95]];
  for (const [x, z] of mossZones) {
    for (let i = 0; i < 7; i++) {
      const m = mesh(new T.IcosahedronGeometry(rand(.05, .13), 0), p.moss);
      m.position.set(x + rand(-.22, .22), .032, z + rand(-.22, .22));
      m.scale.set(1.4, .25, 1.05);
    }
    for (let i = 0; i < 5; i++) {
      const gx = x + rand(-.19, .19), gz = z + rand(-.19, .19);
      beam([gx, .025, gz], [gx + rand(-.06, .06), rand(.12, .23), gz + rand(-.06, .06)],
        .017, p.moss, world, .002);
    }
  }
  return {obstacles, counts};
}
