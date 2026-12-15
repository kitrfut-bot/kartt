import * as THREE from 'three';

const orange = 0xf96a1d, gold = 0xff8b29, rust = 0xd84b16;
const ivory = 0xfff6df, cream = 0xffdfb4, ink = 0x271b21, cocoa = 0x452730;

// Each panel is a convex paper cutout, listed in perimeter order.
function fold(material, panels, mirror = false) {
  const positions = [], colors = [], uvs = [];
  const sides = mirror ? [1, -1] : [1];
  const tint = new THREE.Color();
  const origin = new THREE.Vector3(), edge = new THREE.Vector3(), diagonal = new THREE.Vector3();
  for (const [color, a, ...rim] of panels) {
    tint.set(color);
    origin.fromArray(a);
    for (const side of sides) {
      if (side < 0) rim.reverse();
      for (let i = 1; i < rim.length; i++) {
        const b = rim[i - 1], c = rim[i];
        for (const [x, y, z] of [a, b, c]) {
          positions.push(side * x, y, z);
          colors.push(tint.r, tint.g, tint.b);
        }
        // Unfold into UV space so paper fibers retain their scale on steep facets.
        edge.fromArray(b).sub(origin);
        diagonal.fromArray(c).sub(origin);
        const w = edge.length();
        const u = diagonal.dot(edge) / w;
        const v = diagonal.cross(edge).length() / w;
        uvs.push(.5, .1, .5 + w * .75, .1, .5 + u * .75, .1 + v * .75);
      }
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geometry.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geometry.computeVertexNormals();
  const mesh = new THREE.Mesh(geometry, material);
  mesh.castShadow = mesh.receiveShadow = true;
  return mesh;
}

function face() {
  const crown = [0, 1.045, .07], fringe = [0, 1.008, .223], brow = [.238, .954, .238];
  const temple = [.341, .882, .086], cheek = [.331, .782, .241], wing = [.46, .721, .079];
  const bridge = [0, .852, .332], snout = [0, .678, .406], mask = [.091, .684, .336];
  const ruff = [.245, .632, .289], jaw = [.213, .547, .188];
  const muzzle = [0, .572, .393], chin = [0, .49, .247];
  const nape = [0, .736, -.238], back = [.296, .756, -.118], neck = [0, .526, -.114];
  const poll = [0, .954, -.16], ridge = [.231, .932, -.124], hinge = [.215, .568, -.091];
  const nose = [0, .656, .464], top = [0, .691, .41], lip = [0, .619, .427];
  const side = [.056, .678, .402], base = [0, .648, .37];
  return [
    [gold, crown, fringe, brow], [gold, fringe, bridge, brow],
    [orange, bridge, mask, cheek, brow], [gold, bridge, snout, mask],
    [orange, brow, cheek, temple], [rust, temple, cheek, wing],
    [ivory, mask, ruff, cheek], [ivory, cheek, ruff, wing],
    [cream, ruff, jaw, wing], [ivory, mask, jaw, ruff],
    [ivory, muzzle, jaw, mask], [ivory, muzzle, mask, snout],
    [cream, muzzle, chin, jaw], [cream, wing, jaw, hinge],
    [cream, chin, neck, hinge, jaw], [rust, wing, hinge, back],
    [orange, temple, wing, back], [orange, crown, brow, temple],
    [orange, crown, temple, ridge], [gold, crown, ridge, poll],
    [rust, temple, back, ridge], [orange, poll, ridge, nape],
    [orange, nape, ridge, back], [rust, nape, back, hinge, neck],
    [cocoa, nose, side, top], [ink, lip, side, nose],
    [ink, base, side, lip], [ink, base, top, side],
  ];
}

function ears() {
  const left = [.073, .911, .148], right = [.348, .846, .058], back = [.217, .893, -.12];
  const a = [.283, 1.18, .041], b = [.357, 1.146, .012], c = [.312, 1.158, -.054];
  const inner = [.137, .936, .158], outer = [.319, .908, .102], peak = [.313, 1.162, .061];
  const crease = [.255, 1.048, .051], tip = [.365, 1.28, -.01];
  return [
    [gold, left, inner, peak, a], [orange, right, b, peak, outer],
    [gold, left, right, outer, inner], [orange, a, peak, b],
    [cocoa, inner, crease, peak], [ink, crease, outer, peak],
    [0xe88972, inner, outer, crease],
    [rust, left, a, c, back], [orange, right, back, c, b], [rust, left, back, right],
    [ink, a, b, tip], [ink, b, c, tip], [cocoa, c, a, tip],
  ];
}

function join(panels, color, lower, upper) {
  for (let i = 0; i < lower.length; i++) {
    const j = (i + 1) % lower.length;
    panels.push([color, lower[i], lower[j], upper[j], upper[i]]);
  }
}

function body() {
  const panels = [];
  const chest = [0, .655, .224], shoulder = [.216, .546, .14], bib = [0, .419, .281];
  const tip = [0, .201, .195], tuft = [.102, .332, .227], hip = [.25, .279, -.114];
  const back = [0, .587, -.186], rump = [0, .177, -.36];
  const seat = [0, .015, -.282], belly = [0, .015, .102], thigh = [.212, .015, -.11];
  panels.push(
    [ivory, chest, bib, shoulder], [cream, bib, tuft, shoulder], [ivory, bib, tip, tuft],
    [orange, tip, belly, thigh, tuft], [gold, tuft, thigh, hip, shoulder],
    [orange, chest, shoulder, back], [orange, back, shoulder, hip, rump],
    [rust, hip, thigh, seat, rump], [rust, seat, thigh, belly],
  );
  for (const hind of [false, true]) {
    const x = hind ? .236 : .105;
    const ring = (y, z, w, d) => [
      [x - w * .65, y, z + d], [x + w * .65, y, z + d],
      [x + w, y, z], [x, y, z - d], [x - w, y, z],
    ];
    const sole = ring(0, hind ? -.03 : .145, .081, .117);
    const toes = ring(.075, hind ? -.018 : .16, .082, .107);
    const sock = ring(hind ? .105 : .165, hind ? -.075 : .143, .068, .067);
    const knee = hind ? ring(.216, -.116, .093, .161) : ring(.325, .118, .081, .085);
    const upper = hind ? ring(.342, -.125, .025, .07) : ring(.471, .022, .071, .075);
    panels.push([ink, ...sole.slice().reverse()], [orange, ...upper]);
    join(panels, ink, sole, toes);
    join(panels, cocoa, toes, sock);
    join(panels, orange, sock, knee);
    join(panels, gold, knee, upper);
  }
  return panels;
}

function brush() {
  const root = [.09, .16, -.236], tip = [.582, .934, -.25];
  const low = [[.256, .29, -.33], [.32, .14, -.115], [.375, .03, -.285], [.31, .15, -.415]];
  const bend = [[.413, .34, -.315], [.535, .238, -.045], [.63, .093, -.245], [.51, .24, -.443]];
  const fan = [[.515, .477, -.27], [.666, .418, -.046], [.827, .313, -.205], [.649, .422, -.431]];
  const stripe = [[.54, .59, -.245], [.717, .457, -.044], [.867, .642, -.23], [.688, .494, -.412]];
  const crest = [[.536, .754, -.246], [.684, .699, -.114], [.767, .78, -.251], [.672, .71, -.337]];
  const panels = [];
  for (let i = 0; i < 4; i++) {
    const j = (i + 1) % 4;
    panels.push([rust, root, low[j], low[i]], [ivory, crest[i], crest[j], tip]);
  }
  join(panels, rust, low, bend);
  join(panels, orange, bend, fan);
  join(panels, gold, fan, stripe);
  join(panels, ivory, stripe, crest);
  return panels;
}

export function createFox() {
  const fox = new THREE.Group();
  const paper = new THREE.MeshLambertMaterial({ vertexColors: true, flatShading: true });
  const head = fold(paper, [...face(), ...ears()], true);
  head.geometry.translate(0, -.675, 0);
  head.position.y = .675;
  const tail = fold(paper, brush());
  tail.geometry.translate(-.09, -.16, .236);
  tail.position.set(.09, .16, -.236);
  fox.add(fold(paper, body(), true), head, tail);

  const rim = Array.from({ length: 10 }, (_, i) => {
    const a = i * Math.PI / 5;
    return [.053 * Math.cos(a), .064 * Math.sin(a), 0];
  });
  const eye = fold(paper, [
    [0x19141b, ...rim],
    [0xffffff, [-.033, .022, .003], [-.015, .004, .003], [.003, .022, .003], [-.015, .04, .003]],
  ]);
  const eyes = [eye, eye.clone()];
  eyes.forEach((part, i) => {
    const side = i ? 1 : -1;
    part.position.set(side * .173, .127, .291);
    part.rotation.set(-.184, side * .305, 0, 'YXZ');
    head.add(part);
  });

  fox.userData.animate = t => {
    head.rotation.set(-.145 + .025 * Math.sin(1.8 * t), .065 * Math.sin(1.23 * t), .06 * Math.sin(1.52 * t));
    tail.rotation.y = .13 * Math.sin(t * 2.3);
    tail.rotation.z = .025 * Math.sin(t * 2.3 + 1);
    const blink = Math.min(1, .08 + Math.abs((t % 4.7) - 3.17) * 11);
    for (const part of eyes) part.scale.y = blink;
  };
  fox.userData.animate(0);
  return fox;
}
