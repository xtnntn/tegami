'use strict';
const one = (s) => document.querySelector(s);
const all = (s) => [...document.querySelectorAll(s)];
const sections = all('main section');
const media = matchMedia('(prefers-reduced-motion: reduce)');
const compact = matchMedia('(max-width:760px) and (orientation:portrait), (max-aspect-ratio: 9/10)');
const ink = flight(one('#ink'));
const mouse = { x: -900, y: -900, power: 0 };
const cities = [
  ['巴黎', 'Europe/Paris', 2.35, 48.86],
  ['里昂', 'Europe/Paris', 4.84, 45.76],
  ['北京', 'Asia/Shanghai', 116.41, 39.9],
  ['上海', 'Asia/Shanghai', 121.47, 31.23],
  ['广州', 'Asia/Shanghai', 113.26, 23.13],
  ['珠海', 'Asia/Shanghai', 113.57, 22.27],
  ['大理', 'Asia/Shanghai', 100.23, 25.59],
  ['伦敦', 'Europe/London', -0.13, 51.51],
  ['爱丁堡', 'Europe/London', -3.19, 55.95],
  ['罗马', 'Europe/Rome', 12.5, 41.9],
  ['米兰', 'Europe/Rome', 9.19, 45.46],
  ['纽约', 'America/New_York', -74.01, 40.71],
  ['洛杉矶', 'America/Los_Angeles', -118.24, 34.05],
  ['旧金山', 'America/Los_Angeles', -122.42, 37.77],
  ['西雅图', 'America/Los_Angeles', -122.33, 47.61],
  ['芝加哥', 'America/Chicago', -87.63, 41.88],
  ['京都', 'Asia/Tokyo', 135.77, 35.01],
  ['东京', 'Asia/Tokyo', 139.69, 35.68],
  ['札幌', 'Asia/Tokyo', 141.35, 43.06],
  ['函馆', 'Asia/Tokyo', 140.73, 41.77],
];
const select = one('select');
cities.forEach(([name]) => select.add(new Option(name, name)));
let clock,
  lon = 0,
  lat = 0,
  targetX = 0,
  targetY = 0;
const tick = () => (one('time').textContent = clock.format(new Date()));
function choose(index, instant = false) {
  select.selectedIndex = index;
  const [name, zone, x, y] = cities[index];
  one('.locator span').textContent = name;
  clock = new Intl.DateTimeFormat('en-GB', { timeStyle: 'medium', timeZone: zone });
  tick();
  targetX = (x * Math.PI) / 180;
  targetY = (y * Math.PI) / 180;
  const delta = targetX - lon;
  targetX = lon + Math.atan2(Math.sin(delta), Math.cos(delta));
  if (instant || paused) {
    lon = targetX;
    lat = targetY;
  }
  dirty = true;
}
const nav = all('nav a'),
  next = one('.next'),
  pause = one('.pause');
const copies = all('section .copy');
const paper = one('.sample'),
  screenShot = one('.app');
const path = one('.trail path'),
  bead = one('.trail circle');
let paused = media.matches,
  dirty = true,
  progress = 0,
  height,
  live = -1,
  visible = true,
  last = 0,
  elapsed = 0,
  frame = 0;
const ease = (x) => {
  x = Math.max(0, Math.min(1, x));
  return x * x * (3 - 2 * x);
};
function setPause(value) {
  paused = value;
  pause.setAttribute('aria-pressed', paused);
  pause.title = paused ? '播放动效' : '暂停动效';
  pause.setAttribute('aria-label', pause.title);
  if (paused) {
    mouse.power = 0;
    lon = targetX;
    lat = targetY;
  }
  dirty = true;
  schedule();
}
// Use the same threshold for the visual hold and the decision on release.
const turnThreshold = () => Math.min(64, height * 0.08);
function sceneAt(raw) {
  const page = Math.round(raw);
  const offset = raw - page;
  const hold = turnThreshold() / height;
  return page + offset * ease((Math.abs(offset) - hold) / (0.22 - hold));
}
function position() {
  const raw = Math.min(sections.length - 1, Math.max(0, scrollY / height));
  progress = paused ? raw : sceneAt(raw);
  const correction = (raw - progress) * height;
  const nearest = Math.round(progress);
  if (live !== nearest) {
    live = nearest;
    nav.forEach((el, i) =>
      i === nearest - 1 ? el.setAttribute('aria-current', 'location') : el.removeAttribute('aria-current'),
    );
    next.href = '#' + sections[(nearest + 1) % 6].id;
    one('.next b').textContent = nearest === 5 ? '回到起点' : nearest === 0 ? '向下滚动' : '继续阅读';
    one('.next span').textContent = nearest === 5 ? '↑' : '↓';
    one('.progress span').textContent = '0' + (nearest + 1);
  }
  one('.progress i').style.transform = 'scaleX(' + (progress + 1) / 6 + ')';
  // Content stays in document order. The copy eases out at different speeds
  // while the stage stays pinned to the viewport.
  copies.forEach((el, i) => {
    const d = progress - i,
      amount = Math.abs(d);
    if (paused) {
      el.style.translate = '';
      el.style.opacity = '';
      el.style.pointerEvents = '';
      el.querySelector('h1,h2').style.translate = '';
      return;
    }
    const fade = ease((amount - 0.15) / 0.235);
    el.style.translate = '0 ' + (correction + d * height * 0.39) + 'px';
    el.style.opacity = 1 - fade;
    el.style.pointerEvents = fade > 0.85 ? 'none' : 'auto';
    el.querySelector('h1,h2').style.translate = '0 ' + -d * height * 0.09 + 'px';
  });
  for (const [el, n] of [
    [paper, 3],
    [screenShot, 4],
  ]) {
    const d = progress - n;
    const expansion = paused ? 1 : 1 - ease((Math.abs(d) - 0.1) / 0.31);
    el.style.opacity = expansion;
    el.style.pointerEvents = expansion < 0.35 ? 'none' : 'auto';
    const direction = d < 0 ? 1 : -1;
    const rotation = (n === 3 ? -5 : 0) + direction * 22 * (1 - expansion);
    const shift = paused ? 0 : correction + height * d * 0.77;
    el.style.transform =
      'translate(-50%,-50%) translateY(' +
      shift +
      'px) perspective(1000px) rotateX(' +
      (1 - expansion) * -60 +
      'deg) rotate(' +
      rotation +
      'deg) scale(' +
      (expansion * 0.62 + 0.38) +
      ')';
  }
  // The dashed post route travels with the ink, then erases behind it.
  const r = progress % 1;
  const fraction = ease((r - 0.06) / 0.87);
  const show = !paused && r > 0.07 && r < 0.93;
  path.style.opacity = show ? 0.47 : 0;
  bead.style.opacity = show ? 1 : 0;
  if (show) {
    const step = Math.floor(progress),
      w = innerWidth,
      h = height;
    const reverse = step % 2;
    const X = (q) => (reverse ? 1 - q : q) * w;
    path.setAttribute(
      'd',
      'M' +
        X(1.03) +
        ' ' +
        h * 0.72 +
        'C' +
        X(0.45) +
        ' ' +
        h * 0.8 +
        ' ' +
        X(0.31) +
        ' ' +
        h * 0.32 +
        ' ' +
        X(0.55) +
        ' ' +
        h * 0.29 +
        'S' +
        X(0.68) +
        ' ' +
        h * 0.79 +
        ' ' +
        X(-0.05) +
        ' ' +
        h * 0.38,
    );
    const length = path.getTotalLength();
    const pt = path.getPointAtLength(fraction * length);
    path.style.strokeDasharray = '3 6';
    path.style.strokeDashoffset = -fraction * length;
    path.style.opacity = 0.5 * Math.sin(Math.PI * fraction);
    bead.setAttribute('cx', pt.x);
    bead.setAttribute('cy', pt.y);
  }
  dirty = true;
  schedule();
}
// Let the browser handle the gesture and momentum. Only finish an incomplete
// turn after input stops. A new gesture always takes control immediately.
let restingPage = 0;
let idleTimer, settling = 0, held = false;
function interrupt() {
  clearTimeout(idleTimer);
  cancelAnimationFrame(settling);
  settling = 0;
}
function afterScroll() {
  clearTimeout(idleTimer);
  if (!held && !settling && !document.querySelector('dialog[open]')) {
    idleTimer = setTimeout(settle, 140);
  }
}
function settle() {
  const start = scrollY;
  const distance = start - restingPage * height;
  const threshold = turnThreshold();
  // Short gestures use the page we started from. Long swipes can span pages.
  const page = Math.abs(distance) < height
    ? restingPage + (Math.abs(distance) < threshold ? 0 : Math.sign(distance))
    : Math.round(start / height);
  const target = Math.min(sections.length - 1, Math.max(0, page));
  const end = Math.min(Math.round(target * height), document.documentElement.scrollHeight - innerHeight);
  const delta = end - start;
  if (Math.abs(delta) <= 1) {
    restingPage = target;
    return;
  }
  const duration = paused || Math.abs(delta) <= threshold
    ? 0 : 190 + 520 * Math.sqrt(Math.abs(delta) / height);
  const began = performance.now();
  function finish(now) {
    const t = duration ? Math.max(0, Math.min(1, (now - began) / duration)) : 1;
    window.scrollTo({ top: start + delta * ease(t), behavior: 'instant' });
    if (t < 1) settling = requestAnimationFrame(finish);
    else {
      settling = 0;
      restingPage = target;
    }
  }
  settling = requestAnimationFrame(finish);
}
function layout() {
  interrupt();
  height = sections[0].getBoundingClientRect().height;
  restingPage = Math.round(scrollY / height);
  ink.resize(compact.matches);
  position();
}
function schedule() {
  if (!frame && visible && !document.querySelector('dialog[open]')) frame = requestAnimationFrame(animate);
}
function animate(ts) {
  frame = 0;
  if (!visible) return;
  const dt = Math.min(0.06, (ts - last) / 1000);
  const moving =
    !paused &&
    (progress < 0.9 ||
      Math.abs(progress - 2) < 0.87 ||
      progress > 4.12 ||
      mouse.power > 0.005 ||
      Math.abs(targetX - lon) + Math.abs(targetY - lat) > 0.0001);
  if (!dirty && (!moving || dt < 0.03)) {
    if (moving) schedule();
    return;
  }
  last = ts;
  elapsed += dt;
  const amount = 1 - Math.exp(-7.7 * dt);
  lon += (targetX - lon) * amount;
  lat += (targetY - lat) * amount;
  one('.locator').hidden = Math.abs(targetX - lon) + Math.abs(targetY - lat) > 0.024;
  ink.draw(paused ? Math.round(progress) : progress, paused ? 0 : elapsed, lon, lat, mouse);
  mouse.power *= Math.exp(-3.8 * dt);
  dirty = false;
  if (moving) schedule();
}
addEventListener('pointermove', (e) => {
  if (paused || e.pointerType === 'touch' || document.querySelector('dialog[open]')) return;
  mouse.x = e.clientX;
  mouse.y = e.clientY;
  mouse.power = 1;
  dirty = true;
  schedule();
});
addEventListener('resize', layout);
addEventListener('scroll', () => {
  position();
  afterScroll();
}, { passive: true });
addEventListener('wheel', (e) => {
  if (!e.deltaY || e.ctrlKey) return;
  interrupt();
  afterScroll();
}, { passive: true });
function holdScroll() {
  held = true;
  interrupt();
}
function releaseScroll() {
  held = false;
  afterScroll();
}
addEventListener('blur', releaseScroll);
addEventListener('pointerdown', holdScroll, { passive: true });
addEventListener('pointerup', releaseScroll, { passive: true });
addEventListener('pointercancel', (e) => {
  if (e.pointerType !== 'touch') releaseScroll();
});
addEventListener('touchend', releaseScroll, { passive: true });
addEventListener('touchcancel', releaseScroll, { passive: true });
addEventListener('keydown', (e) => {
  if (!['ArrowUp', 'ArrowDown', 'PageUp', 'PageDown', 'Home', 'End', ' '].includes(e.key)) return;
  if (e.defaultPrevented || document.querySelector('dialog[open]') || e.target.closest('select')) return;
  interrupt();
  if (['ArrowUp', 'ArrowDown'].includes(e.key) && !e.metaKey && !e.altKey && !e.ctrlKey) {
    e.preventDefault();
    const index = live + (e.key === 'ArrowDown' ? 1 : -1);
    sections[index]?.scrollIntoView({ behavior: paused ? 'instant' : 'smooth' });
  }
  afterScroll();
});
document.addEventListener('visibilitychange', () => {
  visible = !document.hidden;
  if (visible) {
    tick();
    layout();
  }
});
pause.onclick = () => {
  setPause(!paused);

  position();
};
media.onchange = (e) => {
  setPause(e.matches);
  position();
};
select.onchange = () => {
  choose(select.selectedIndex);
  schedule();
};
one('.shuffle').onclick = () => {
  choose((select.selectedIndex + 1 + Math.floor(Math.random() * (cities.length - 1))) % cities.length);
  schedule();
};
choose(Math.floor(Math.random() * cities.length), true);
setInterval(tick, 1000);
layout();
setPause(paused);

function openDialog(dialog, event) {
  interrupt();
  dialog.showModal();
  if (!paused && event.detail)
    dialog.animate(
      [
        { opacity: 0, transform: 'translateY(4vh) rotate(-2deg) scale(.94)' },
        { opacity: 1, transform: 'none' },
      ],
      { duration: 340, easing: 'cubic-bezier(.22,1,.36,1)' },
    );
}
all('dialog').forEach((dialog) => {
  dialog.onclose = () => {
    dirty = true;
    schedule();
    afterScroll();
  };
  dialog.onclick = (e) => {
    if (e.target === dialog) dialog.close();
  };
  dialog.querySelector('.close').onclick = () => dialog.close();
});
const reader = one('.reader');
const [previous, following] = all('.flip button');
const letters = all('.pages article');
let page = 0;
function read(index) {
  if (!letters[index]) return;
  page = index;
  letters.forEach((letter, i) => (letter.hidden = i !== index));
  one('.pages').scrollTop = 0;
  previous.disabled = index === 0;
  following.disabled = index === letters.length - 1;
  one('.flip span').textContent = '0' + (page + 1) + '　/　03';
}
previous.onclick = () => read(page - 1);
following.onclick = () => read(page + 1);
reader.onkeydown = (e) => {
  if (e.key === 'ArrowRight') read(page + 1);
  if (e.key === 'ArrowLeft') read(page - 1);
};
all('.read,.peek').forEach(
  (b) =>
    (b.onclick = (e) => {
      read(Number(b.dataset.page || 0));
      openDialog(reader, e);
    }),
);
all('[data-info]').forEach(
  (b) =>
    (b.onclick = (e) => {
      const key = b.dataset.info;
      all('details').forEach((d) => (d.open = d.id === key || (key === 'install' && d.id === 'cost')));
      openDialog(one('.info'), e);
      one('.info').scrollTop = 0;
    }),
);
const captions = [
  one('.caption').textContent,
  '想起一句就写一句。没寄出的草稿会留在这台电脑上，即使封了信，寄出前也能再改。',
  '打开「全部信件」，原文和邮戳都在。隔了几个月，再读一遍你们刚认识时的信。',
];
const previews = all('.app img'),
  buttons = all('.views button');
buttons.forEach(
  (button, i) =>
    (button.onclick = (e) => {
      buttons.forEach((b, j) => {
        b.setAttribute('aria-pressed', i === j);
        previews[j].hidden = i !== j;
      });
      one('.caption').textContent = captions[i];
      if (!paused && e.detail)
        previews[i].animate(
          [
            { opacity: 0, transform: 'translateY(10px)' },
            { opacity: 1, transform: 'none' },
          ],
          { duration: 260 },
        );
    }),
);
// Keep keyboard navigation aligned with the illustrations, even in mid-scroll.
one('main').addEventListener('focusin', (event) => {
  const target = event.target.closest('section');
  const index = sections.indexOf(target);
  if (index !== -1 && Math.abs(index - progress) > 0.26 && event.target.matches(':focus-visible')) {
    target.scrollIntoView({ block: 'start', behavior: 'instant' });
  }
});
screenShot.onclick = (e) => {
  const image = previews.find((img) => !img.hidden);
  const zoom = one('.zoom');
  one('.detail img').src = image.src;
  one('.detail img').alt = image.alt;
  zoom.classList.remove('large');
  openDialog(zoom, e);
};
one('.detail').onclick = () => one('.zoom').classList.toggle('large');
