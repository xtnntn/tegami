// The ink plate is drawn from curves, then sampled once to give each particle
// a permanent place in the bird. Coordinates below are in a 1000-unit square.
function inkPlate() {
  const paper = document.createElement('canvas');
  paper.width = paper.height = 1200;
  const c = paper.getContext('2d', { willReadFrequently: true });
  c.scale(1.2, 1.2);
  const fill = (path, paint) => {
    c.fillStyle = paint;
    c.fill(new Path2D(path));
  };
  const line = (path, paint, width) => {
    c.lineWidth = width;
    c.strokeStyle = paint;
    c.stroke(new Path2D(path));
  };
  function wash(x, y, u, v, ...stops) {
    const g = c.createLinearGradient(x, y, u, v);
    stops.forEach((s, i) => g.addColorStop(i / (stops.length - 1), 'rgba(0,0,0,' + s + ')'));
    return g;
  }
  // A feather with a tapered tip, curved shaft and two differently inked vanes.
  function plume(x, y, midX, midY, u, v, width, dark) {
    const length = Math.hypot(v - y, u - x);
    const nx = ((v - y) / length) * width,
      ny = ((x - u) / length) * width;
    const end = (side, t) => [
      (1 - t) ** 2 * x + 2 * t * (1 - t) * (midX + nx * side) + t * t * u,
      (1 - t) ** 2 * y + 2 * t * (1 - t) * (midY + ny * side) + t * t * v,
    ];
    for (const side of [-1, 1]) {
      const start = end(side, 0.18),
        k = end(side, 0.56);
      const tip = end(side * 0.55, 0.89);
      const body =
        'M' + [x, y] + ' Q' + start + ' ' + k + ' Q' + tip + ' ' + [u, v] + ' Q' + [midX, midY] + ' ' + [x, y];
      fill(body, wash(x, y, u, v, 0.94, dark * 1.18, dark * (side > 0 ? 0.98 : 0.52), 0.87));
    }
    line('M' + [x, y] + ' Q' + [midX, midY] + ' ' + [u, v], '#000b', 1.6);
    c.globalCompositeOperation = 'destination-out';
    line(
      'M' + [x + nx * 0.03, y + ny * 0.03] + ' Q' + [midX + nx * 0.09, midY + ny * 0.09] + ' ' + [u, v],
      '#0009',
      2,
    );
    c.globalCompositeOperation = 'source-over';
  }
  // Far wing.
  fill(
    'M295 448 Q240 368 229 269 Q186 154 122 94 Q267 167 355 307 L490 482Z',
    wash(225, 205, 310, 430, 0.5, 0.8, 0.92),
  );
  for (let i = 10; i >= 0; i--) {
    const q = i / 10;
    plume(
      331 + 114 * q,
      435 + 52 * q,
      280 + 5 * q,
      247 + 169 * q,
      96 + 82 * q,
      76 + 323 * q,
      43 + 12 * q,
      0.67 - 0.24 * q,
    );
  }
  // Forked streamers, with shorter coverts towards the middle.
  for (let i = 0; i < 11; i++) {
    const q = i / 10,
      outer = Math.pow(Math.abs(2 * q - 1), 4);
    plume(
      526,
      523 + 36 * q,
      711 + 42 * outer,
      588 + 90 * q,
      760 + 185 * outer - 10 * q,
      615 + 118 * q + 181 * outer * q - 105 * outer * (1 - q),
      36,
      0.52 + outer * 0.46,
    );
  }
  // Head, back and breast.
  const body =
    'M117 460 L174 426 Q204 360 304 391 Q371 428 465 438 Q525 456 614 533 L722 618 Q607 569 536 583 C402 609 261 577 221 502 Q205 466 117 460';
  fill(body, wash(364, 415, 326, 573, 1, 1, 0.95, 0.52, 0.15, 0.4));
  fill('M105 464 L185 418 L228 430 L192 452Z', '#000');
  fill('M180 438 C211 376 287 383 355 421 Q264 388 226 431Z', '#000');
  c.globalCompositeOperation = 'destination-out';
  fill('M200 424 Q219 399 252 417 Q223 445 200 424', '#000');
  fill('M169 460 Q218 449 261 474 Q237 442 246 436 Q292 439 308 458 Q264 399 207 446Z', '#0009');
  fill(
    'M252 520 Q295 559 407 558 Q553 553 669 594 Q579 571 478 582 Q322 601 252 520',
    wash(310, 521, 316, 587, 0.95, 0.83, 0.23),
  );
  c.globalCompositeOperation = 'source-over';
  fill('M212 420 Q224 408 234 420 Q231 432 220 429Z', '#000');
  // Near wing sweeps up from the shoulder.
  fill(
    'M292 470 C343 412 352 300 468 240 Q695 119 817 37 Q726 159 609 282 Q529 452 489 525Z',
    wash(482, 255, 625, 383, 0.98, 0.55, 0.23),
  );
  const tips = [
    [862, 13],
    [852, 81],
    [831, 134],
    [795, 185],
    [758, 232],
    [716, 274],
    [678, 311],
    [642, 343],
    [614, 372],
    [595, 405],
    [581, 438],
    [569, 468],
    [553, 491],
    [531, 507],
    [509, 514],
  ];
  for (let i = 0; i < tips.length; i++) {
    let q = i / (tips.length - 1);
    plume(
      355 + 105 * q,
      426 + 64 * q,
      470 + 256 * q * (1 - q),
      267 + 206 * q,
      ...tips[i],
      52 - 17 * q,
      0.97 - 0.56 * q,
    );
  }
  fill(
    'M288 466 Q337 426 382 329 Q423 245 572 195 Q520 267 539 311 L468 498 Q366 529 288 466',
    wash(362, 368, 519, 442, 1, 0.79, 0.33),
  );
  for (let i = 0; i < 14; i++) {
    let q = i / 13;
    plume(
      305 + q * 63,
      458 + q * 30,
      414 + q * 30,
      271 + q * 221,
      611 - 125 * q,
      174 + 335 * q,
      26,
      0.81 - 0.57 * q,
    );
  }
  line('M293 463 Q343 425 378 338 Q422 252 560 206 Q779 100 862 13', '#000', 3);
  return c.getImageData(0, 0, paper.width, paper.height);
}

// Four states share a single set of dots. A point keeps its random phase on
// both journeys so reversing a scroll traces the same curve.
function inkField(count) {
  const { sin, cos, sqrt, PI, abs, min, max } = Math;
  let seed = 34873;
  function random() {
    return (seed = (seed * 16807) % 2147483647) / 2147483647;
  }
  const plate = inkPlate();
  const map = document.createElement('canvas');
  map.width = 1080;
  map.height = 540;
  const land = map.getContext('2d', { willReadFrequently: true });
  land.fill(new Path2D(coastline));
  const mask = land.getImageData(0, 0, 1080, 540).data;
  const cloud = new Float32Array(count * 16);
  for (let i = 0; i < count; i++) {
    const j = i * 16;
    let x, y, a;
    do {
      x = random();
      y = random();
      a = plate.data[(Math.floor(y * 1200) * 1200 + Math.floor(x * 1200)) * 4 + 3] / 255;
    } while (a === 0 || random() > a);
    // Let the ink break into dust along the trailing edges.
    const dust = random() ** 9;
    const jitter = dust * (0.038 + max(0, x - 0.36) * 0.36) * random();
    const u = (random() - 0.5) * jitter;
    cloud[j] = x - 0.5 + jitter * 1.12;
    cloud[j + 1] = y - 0.49 + u + 0.024 * sin(x * 11 + y * 9) * dust;
    cloud[j + 2] = (0.38 + 0.62 * a) * (1 - 0.78 * dust);
    cloud[j + 3] = max(0, 0.39 - y) ** 1.5 * (x < 0.28 ? -0.56 : 1);
    // Equal-area Fibonacci sphere with the land mask sampled in lon/lat.
    const z = 1 - ((i + 0.5) * 2) / count,
      lat = Math.asin(z),
      lon = ((i * 0.61803398875) % 1) * 2 * PI - PI;
    const col = Math.floor(540 + (lon * 540) / PI),
      row = Math.floor(270 - (lat * 540) / PI);
    const solid = mask[(row * 1080 + col) * 4 + 3] > 120;
    const ring = i % 19 === 0,
      R = ring ? 0.53 : 0.403;
    cloud[j + 4] = R * cos(lat) * sin(lon);
    cloud[j + 5] = -R * z;
    cloud[j + 6] = R * cos(lat) * cos(lon);
    cloud[j + 7] = ring ? 0.09 : solid ? 1 : 0.046;
    // Closed back of the envelope, its fold lines and paper grain.
    let X = random() - 0.5,
      Y = random() - 0.5,
      shade = 0.1 + 0.22 * (Y + 0.5);
    const fold = i % 10;
    if (fold < 4) {
      Y = 0.128 - abs(X) * 1.256;
      const f = random() ** 3;
      Y += f * 0.11;
      shade = 1 - 0.9 * f;
    } else if (fold < 6) {
      X = (X > 0 ? 1 : -1) * (0.09 + abs(X) * 0.82);
      const f = random() ** 3;
      Y = abs(X) * 1.2 - 0.1 + f * 0.085;
      shade = 0.87 - 0.75 * f;
    } else if (fold === 6 || fold === 7) {
      X = fold === 6 ? Math.sign(X) * (0.5 - random() ** 4 * 0.034) : X;
      Y = fold === 7 ? Math.sign(Y) * (0.5 - random() ** 4 * 0.056) : Y;
      shade = 0.94;
    }
    if (abs(Y) > 0.5) {
      Y = 0.5;
      shade = 0.36;
    }
    cloud[j + 8] = 0.81 * X;
    cloud[j + 9] = 0.5 * Y;
    cloud[j + 10] = shade;
    cloud[j + 11] = random();
    const angle = random() * PI * 2;
    const spread = random() ** 0.7;
    cloud[j + 12] = sin(angle) * spread;
    cloud[j + 13] = cos(angle) * spread;
    cloud[j + 14] = random() ** 14;
    cloud[j + 15] = (1 - cloud[j + 2]) ** 3;
  }
  return cloud;
}

// A common projection buffer for point sprites and the Canvas fallback.
function printer(canvas) {
  const gpu = canvas.getContext('webgl', {
    alpha: true,
    antialias: false,
    depth: false,
    premultipliedAlpha: true,
  });
  if (!gpu) {
    const c = canvas.getContext('2d');
    return (frame, size) => {
      c.clearRect(0, 0, canvas.width, canvas.height);
      c.fillStyle = '#123bdf';
      for (let i = 0; i < size; i += 4) {
        c.globalAlpha = frame[i + 3];
        c.fillRect(frame[i], frame[i + 1], frame[i + 2] * 0.8, frame[i + 2] * 0.8);
      }
    };
  }
  const program = gpu.createProgram();
  function shader(type, src) {
    const s = gpu.createShader(type);
    gpu.shaderSource(s, src);
    gpu.compileShader(s);
    if (!gpu.getShaderParameter(s, gpu.COMPILE_STATUS)) throw Error(gpu.getShaderInfoLog(s));
    gpu.attachShader(program, s);
  }
  shader(
    gpu.VERTEX_SHADER,
    `
    attribute vec4 point;
    uniform vec2 viewport;
    varying float density;
    void main(){
      gl_Position=vec4((point.xy/viewport-.5)*vec2(2.,-2.),0.,1.);
      gl_PointSize=max(1.,point.z);
      density=point.w;
    }`,
  );
  shader(
    gpu.FRAGMENT_SHADER,
    `
    precision mediump float;
    varying float density;
    void main(){
      float a=density*(1.-smoothstep(.26,.50,length(gl_PointCoord-.5)));
      vec3 blue=mix(vec3(.145,.37,1.),vec3(.01,.12,.78),density);
      gl_FragColor=vec4(blue*a,a);
    }`,
  );
  gpu.linkProgram(program);
  gpu.useProgram(program);
  const point = gpu.getAttribLocation(program, 'point');
  const viewport = gpu.getUniformLocation(program, 'viewport');
  gpu.bindBuffer(gpu.ARRAY_BUFFER, gpu.createBuffer());
  gpu.vertexAttribPointer(point, 4, gpu.FLOAT, false, 0, 0);
  gpu.enableVertexAttribArray(point);
  gpu.enable(gpu.BLEND);
  gpu.blendFunc(gpu.ONE, gpu.ONE_MINUS_SRC_ALPHA);
  return (frame, size) => {
    gpu.viewport(0, 0, canvas.width, canvas.height);
    gpu.clear(gpu.COLOR_BUFFER_BIT);
    gpu.uniform2f(viewport, canvas.width, canvas.height);
    gpu.bufferData(gpu.ARRAY_BUFFER, frame.subarray(0, size), gpu.STREAM_DRAW);
    gpu.drawArrays(gpu.POINTS, 0, size / 4);
  };
}

function flight(canvas) {
  const { sin, cos, min, max, sqrt, PI, abs } = Math;
  const count = matchMedia('(max-width:650px)').matches ? 42000 : 87000;
  // At the halfway point the ink runs along a set of ruled curves.
  // Precompute the five projections so scrolling needs no per-dot trigonometry.
  const routes = Array.from({ length: 5 }, () => new Float32Array(count * 2));
  for (let i = 0; i < count; i++) {
    const p = i / count,
      q = 2 * PI * p,
      v = (i % 59) / 58 - 0.5,
      k = i * 2;
    // Paired orbits, postmark waves, a loop of thread, turning pages and a spiral.
    routes[0][k] = 0.6 * cos(q + 0.36 * v) + 0.08 * sin(3 * q + v);
    routes[0][k + 1] = 0.255 * sin(q * 2) - 0.22 * sin(q + v) * v + 0.115 * cos(q + 0.5);
    routes[1][k] = (p - 0.5) * 2.48;
    routes[1][k + 1] = (0.18 + 0.1 * v) * sin(3 * q + v * 1.7) + 0.13 * sin(q + 0.8) + v * 0.18;
    routes[2][k] = 0.38 * sin(2 * q + v) + 0.24 * cos(q);
    routes[2][k + 1] = 0.255 * cos(2 * q) + 0.17 * sin(3 * q + 0.86 * v);
    const leaf = Math.floor(p * 18) / 17,
      u = (p * 18) % 1;
    const arc = PI * (0.035 + 0.93 * leaf);
    routes[3][k] = 0.73 * cos(arc) * (u + 0.022 * v);
    routes[3][k + 1] = 0.244 - u * 0.22 - 0.49 * sin(arc) * u + 0.07 * v * u + 0.09 * sin(u * PI * 1.4);
    const a = q * 2.34 + v * 0.68;
    routes[4][k] = (0.66 * p + 0.04) * cos(a);
    routes[4][k + 1] = (0.46 * p + 0.04) * sin(a);
  }
  const cloud = inkField(count),
    frame = new Float32Array(count * 4);
  let print = printer(canvas);
  canvas.addEventListener('webglcontextlost', (e) => e.preventDefault());
  canvas.addEventListener('webglcontextrestored', () => (print = printer(canvas)));
  const letter = document.querySelector('#carried'),
    pin = document.querySelector('.locator');
  const seal = document.querySelector('.seal');
  let w, h, pixel, mobile, frames;
  const mix = (a, b, t) => a + (b - a) * t;
  const clamp = (x) => min(1, max(0, x));
  function resize(compact) {
    w = canvas.clientWidth;
    h = canvas.clientHeight;
    pixel = min(2, devicePixelRatio, 3200 / w);
    canvas.width = Math.round(w * pixel);
    canvas.height = Math.round(h * pixel);
    mobile = compact;
    const L = min(0.528 * w, 0.77 * h),
      B = min(0.92 * w, 0.44 * h);
    frames = mobile
      ? [
          [0.5 * w, 0.32 * h, B],
          [0.5 * w, 0.312 * h, B * 0.94],
          [0.5 * w, 0.3 * h, B * 0.97],
          [0.5 * w, 0.3 * h, B * 0.96],
          [0.5 * w, 0.312 * h, B],
          [0.5 * w, 0.225 * h, 0.22 * h],
        ]
      : [
          [0.71 * w, 0.511 * h, L],
          [0.287 * w, 0.506 * h, L * 0.97],
          [0.715 * w, 0.508 * h, L * 0.92],
          [0.284 * w, 0.5 * h, L * 0.92],
          [0.704 * w, 0.5 * h, L],
          [0.5 * w, 0.247 * h, 0.262 * h],
        ];
  }
  function draw(progress, time, lon, lat, mouse) {
    const step = min(4, Math.floor(progress));
    const r = clamp((progress - step - 0.17) / 0.66);
    const t = r * r * (3 - 2 * r),
      turb = 4 * t * (1 - t);
    const blend = (index) => mix(frames[step][index], frames[step + 1][index], t);
    const cx = blend(0),
      cy = blend(1),
      S = blend(2);
    const weight = (index) => (index === step ? 1 - t : index === step + 1 ? t : 0);
    const bird = weight(0) + weight(5),
      globe = weight(1),
      mail = weight(2),
      paper = weight(3),
      app = weight(4);
    const angle = lon + 0.68 * turb,
      cl = cos(angle),
      sl = sin(angle),
      ca = cos(lat),
      sa = sin(lat);
    const slope = -0.17 + turb * 0.53,
      cs = cos(slope),
      sn = sin(slope);
    const flap = 0.22 * sin(time * 1.65),
      float = 0.009 * sin(time * 1.65 + 0.8);
    const radius = mobile ? 40 : 76,
      mx = mouse.x,
      my = mouse.y;
    const size = max(0.84, 1.08 * sqrt(S / 660) * sqrt(87000 / count));
    const blendPhase = min(1, (1 - Math.abs(2 * r - 1)) * 1.3);
    const gather = blendPhase * blendPhase * (3 - 2 * blendPhase);
    const route = routes[step];
    const turn = 0.31 * sin(time * 0.54) + 2.9 * t;
    const dx = cos(turn),
      dy = sin(turn);
    const reach = gather * (mobile ? 0.64 : 1);
    const trailScale = (mobile ? w * 0.73 : min(0.62 * w, 0.91 * h)) * (step === 3 ? 0.86 : 1);
    let n = 0;
    for (let j = 0; j < cloud.length; j += 16) {
      const U = cloud[j + 12],
        V = cloud[j + 13],
        phase = cloud[j + 11];
      let x = 0,
        y = 0,
        a = 0;
      if (bird) {
        x = bird * (cloud[j] + cloud[j + 3] * flap * 0.4);
        y = bird * (cloud[j + 1] + cloud[j + 3] * flap + float);
        x += flap * cloud[j + 13] * cloud[j + 15];
        y += flap * cloud[j + 12] * cloud[j + 15];
        a = bird * cloud[j + 2];
      }
      if (globe) {
        const X = cl * cloud[j + 4] - sl * cloud[j + 6],
          Z = sl * cloud[j + 4] + cl * cloud[j + 6];
        const depth = ca * Z - sa * cloud[j + 5];
        x += globe * X;
        y += globe * (ca * cloud[j + 5] + sa * Z);
        a += globe * cloud[j + 7] * (depth < 0 ? 0.09 : 0.65 + depth * 0.6);
      }
      if (mail) {
        x += mail * (cs * cloud[j + 8] - sn * cloud[j + 9]);
        y += mail * (sn * cloud[j + 8] + cs * cloud[j + 9] + float);
        a += mail * cloud[j + 10] * 0.82;
      }
      if (paper + app) {
        const fx = U * (0.49 + app * 0.16),
          fy = V * (0.55 - app * 0.1);
        x += (paper + app) * fx;
        y += (paper + app) * fy;
        a += (paper + app) * phase * 0.34 * max(0, 1 - U * U - V * V);
      }
      // The individual trajectories curl into a stream between the two resting shapes.
      const wind = (0.035 + phase * 0.16) * turb;
      x += wind * (dx * U - dy * V);
      y += wind * (dy * U + dx * V);
      y += turb * (x * x * 1.65 - 0.12 + (0.5 - phase) * x) * ((step % 2) * 2 - 1);
      a = a * (1 - 0.28 * turb) + turb * 0.09;
      if (!gather && a < 0.025) continue;
      let X = cx + x * S,
        Y = cy + y * S;
      if (gather > 0) {
        const k = j / 8;
        const loose = cloud[j + 14] * 0.073;
        const floatY = (step === 3 ? 0.58 : 0.5) * h + 0.08 * h * (step === 4 ? 1 : -1) * (t - 0.5);
        const sweep = route[k] + loose * U;
        X = mix(X, w / 2 + trailScale * sweep, gather);
        Y = mix(Y, floatY + trailScale * (route[k + 1] + loose * V + (t - 0.5) * sweep * 0.55), gather);
        a = mix(a, (0.29 + 0.43 * phase) * (1 - 5 * loose), gather);
      }
      const ex = X - mx,
        ey = Y - my,
        d2 = (ex * ex + ey * ey) / (radius * radius);
      if (d2 < 1) {
        const force = (1 - d2) ** 3 * 1.7 * mouse.power * (0.3 + phase);
        X += (ex + 0.38 * ey) * force;
        Y += (ey - 0.38 * ex) * force;
      }
      frame[n++] = X * pixel;
      frame[n++] = Y * pixel;
      frame[n++] = size * pixel * (1 + 1.45 * phase + 0.92 * globe + 0.46 * mail) * (1 - reach * 0.45);
      frame[n++] = a;
    }
    print(frame, n);
    function anchor(el, x, y, width, angle, opacity) {
      el.style.opacity = opacity;
      if (el !== pin && el.disabled !== opacity < 0.8) el.disabled = opacity < 0.8;
      if (opacity > 0)
        el.style.transform =
          'translate3d(' + x + 'px,' + y + 'px,0) rotate(' + angle + 'deg) scale(' + width / 100 + ')';
    }
    anchor(
      letter,
      cx - 0.394 * S,
      cy + (-0.03 + float) * S,
      0.133 * S,
      18 + 3 * sin(time * 1.65),
      clamp(1 - turb * 3) * bird,
    );
    anchor(seal, cx - 0.047 * S, cy + (0.001 + float) * S, 0.116 * S, -10, clamp((mail - 0.83) * 6));
    anchor(pin, cx, cy, 100, 0, clamp((globe - 0.86) * 7));
  }
  return { resize, draw };
}
