// 2판 시안용 가짜 동네 지도 (수원 행궁동 근처를 단순하게 그린 그림 + 행정동 경계)
// 실제 앱은 assets/map/cartoon_map.html (MapLibre) 위에 같은 규칙으로 그린다.
window.V2 = (function () {
  const W = 780, H = 1000;
  // 행정동 (그림용 모양). pts = 그 동에 붙인 내 스티커 + 들른 날
  const DONGS = [
    { id: 'yeonmu', name: '연무동', poly: [[0, 0], [780, 0], [780, 170], [520, 210], [300, 190], [0, 230]] },
    { id: 'hwaseo', name: '화서2동', poly: [[0, 230], [300, 190], [260, 520], [200, 700], [0, 720]] },
    { id: 'haeng', name: '행궁동', poly: [[300, 190], [520, 210], [560, 430], [520, 640], [260, 620], [260, 520]], open: true, pts: 8, here: true, center: [445, 605] },
    { id: 'ji', name: '지동', poly: [[520, 210], [780, 170], [780, 560], [560, 430]] },
    { id: 'maegyo', name: '매교동', poly: [[560, 430], [780, 560], [780, 820], [540, 800], [520, 640]], open: true, pts: 2, center: [690, 760] },
    { id: 'godeung', name: '고등동', poly: [[0, 720], [200, 700], [260, 620], [520, 640], [540, 800], [520, 1000], [0, 1000]] },
    { id: 'ingye', name: '인계동', poly: [[540, 800], [780, 820], [780, 1000], [520, 1000]] },
  ];
  const TIERS = [['초보', 0], ['여행자', 5], ['주민', 15], ['토박이', 30]];
  const tierOf = (p) => TIERS.reduce((t, x, i) => (p >= x[1] ? i : t), 0);
  // 지도 선명도: 제안(칭호 단계마다 확 달라짐) / 지금 앱(점수에 따라 조금씩)
  const WASH = { proposal: [0.62, 0.42, 0.2, 0], now: null };

  function rnd(seed) { let x = seed; return () => (x = (x * 16807) % 2147483647) / 2147483647; }
  function center(poly) { const n = poly.length; return [poly.reduce((a, p) => a + p[0], 0) / n, poly.reduce((a, p) => a + p[1], 0) / n]; }
  const pstr = (poly) => poly.map((p) => p.join(',')).join(' ');

  function worldSVG(mode) {
    const r = rnd(7);
    const roads = [
      'M-20 150 C 200 130, 420 175, 800 140', 'M-20 400 C 260 420, 520 380, 800 410', 'M-20 650 C 240 630, 500 670, 800 640', 'M-20 880 C 300 900, 520 860, 800 890',
      'M120 -20 C 140 300, 100 600, 130 1020', 'M330 -20 C 310 260, 350 700, 320 1020', 'M600 -20 C 620 300, 580 700, 610 1020',
    ];
    let b = '';
    for (let gx = 0; gx < 13; gx++) for (let gy = 0; gy < 17; gy++) {
      if (r() < 0.35) continue;
      const x = gx * 60 + 8 + r() * 18, y = gy * 60 + 8 + r() * 18, w = 18 + r() * 24, h = 14 + r() * 22;
      if ([150, 400, 650, 880].some((ry) => Math.abs(y + h / 2 - ry) < 26) || [120, 330, 600].some((rx) => Math.abs(x + w / 2 - rx) < 26)) continue;
      if (Math.hypot(x - 180, y - 380) < 80) continue;
      b += `<rect x="${x + 3}" y="${y + 3}" width="${w}" height="${h}" rx="3" fill="#24322C" opacity=".85"/><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="#FDE3CC" stroke="#24322C" stroke-width="1.6"/>`;
    }
    const open = DONGS.filter((d) => d.open);
    const wash = (d) => {
      const t = tierOf(d.pts);
      if (mode === 'now') { // 지금 앱: 짙은 안개를 점수만큼 조금씩 걷어 냄 (0.45 → 1)
        const clear = 0.45 + 0.55 * Math.min(1, d.pts / 30);
        return `<polygon points="${pstr(d.poly)}" fill="rgb(84,94,88)" fill-opacity="${(0.82 * (1 - clear)).toFixed(2)}"/>`;
      }
      return `<polygon points="${pstr(d.poly)}" fill="#FFFBF2" fill-opacity="${WASH.proposal[t]}"/>` +
        (t === 0 ? `<polygon points="${pstr(d.poly)}" fill="url(#hatch)" opacity=".55"/>` : '');
    };
    return `<svg class="world" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <pattern id="hatch" width="10" height="10" patternUnits="userSpaceOnUse" patternTransform="rotate(35)"><rect width="10" height="10" fill="none"/><line x1="0" y1="0" x2="0" y2="10" stroke="#D9CFBC" stroke-width="3"/></pattern>
        <mask id="fogm"><rect width="${W}" height="${H}" fill="#fff"/>${open.map((d) => `<polygon points="${pstr(d.poly)}" fill="#000"/>`).join('')}</mask>
      </defs>
      <rect width="${W}" height="${H}" fill="#FFF9ED"/>
      <ellipse cx="180" cy="380" rx="78" ry="62" fill="#A9DDB4" stroke="#24322C" stroke-width="2"/>
      <path d="M470 -20 C 440 200, 520 380, 470 560 S 520 860, 480 1020" fill="none" stroke="#24322C" stroke-width="16"/><path d="M470 -20 C 440 200, 520 380, 470 560 S 520 860, 480 1020" fill="none" stroke="#8CCBF0" stroke-width="11"/>
      ${roads.map((d) => `<path d="${d}" fill="none" stroke="#24322C" stroke-width="17" stroke-linecap="round"/>`).join('')}
      ${roads.map((d) => `<path d="${d}" fill="none" stroke="#FFFFFF" stroke-width="12" stroke-linecap="round"/>`).join('')}
      ${b}
      ${open.map(wash).join('')}
      <rect width="${W}" height="${H}" fill="rgb(90,100,95)" fill-opacity=".74" mask="url(#fogm)"/>
      ${DONGS.filter((d) => !d.open).map((d) => `<polygon points="${pstr(d.poly)}" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="2" stroke-dasharray="7 7"/>`).join('')}
      ${open.map((d) => `<polygon points="${pstr(d.poly)}" fill="none" stroke="#fff" stroke-width="7" stroke-linejoin="round"/><polygon points="${pstr(d.poly)}" fill="none" stroke="#24322C" stroke-width="3" stroke-linejoin="round"/>`).join('')}
    </svg>`;
  }

  // 지도 위 표시들 (세계 좌표)
  const MARKS = [
    { kind: 'mine', x: 380, y: 330, sticker: 'b00', href: 'V2MySticker.dc.html' },
    { kind: 'mine', x: 440, y: 540, sticker: 'a18', href: 'V2MySticker.dc.html' },
    { kind: 'mine', x: 650, y: 650, sticker: 'b04', href: 'V2MySticker.dc.html' },
    { kind: 'gift', x: 340, y: 470, sticker: 'a13', from: '테스트계정', href: 'V2FriendSticker.dc.html' },
    { kind: 'gift', x: 680, y: 320, sticker: 'a17', from: '골목참새', href: 'V2FriendSticker.dc.html' },
    { kind: 'lm', x: 300, y: 262, art: 'hwaseong', name: '수원화성' },
    { kind: 'me', x: 420, y: 420 },
  ];

  function markerHTML(m) {
    if (m.kind === 'mine') return `<a class="mk mine" href="${m.href}"><img src="../img/${m.sticker}.webp" alt="내 스티커"></a>`;
    if (m.kind === 'gift') return `<a class="mk gift" href="${m.href}" aria-label="${m.from}님이 보낸 스티커"><div class="bub">From. <b>${m.from}</b></div><div class="ring"><img src="../img/${m.sticker}.webp" alt=""></div></a>`;
    if (m.kind === 'lm') return `<div class="mk lm"><img src="../img/lm/${m.art}.svg" alt=""><div class="tx">${m.name}</div></div>`;
    if (m.kind === 'me') return `<div class="mk"><div class="me"></div></div>`;
    return '';
  }
  function dongTagHTML(d) {
    const [x, y] = d.center || center(d.poly);
    if (d.open) return `<div class="mk dongtag open" data-x="${x}" data-y="${y}"><div class="nm">${d.name} <b>${TIERS[tierOf(d.pts)][0]}</b></div></div>`;
    return `<div class="mk dongtag" data-x="${x}" data-y="${y}"><div class="lk">🔒</div><div class="nm">${d.name}</div></div>`;
  }

  // 화면 가운데에 둘 세계 좌표와 확대 배율
  const VIEWS = { near: { s: 1, cx: 420, cy: 430, sy: 430 }, far: { s: 0.68, cx: 400, cy: 500, sy: 440 } };

  function mount(el, opts) {
    opts = opts || {};
    el.innerHTML = worldSVG(opts.mode || 'proposal') +
      DONGS.map(dongTagHTML).join('') +
      MARKS.map((m) => markerHTML(m).replace('class="mk', `data-x="${m.x}" data-y="${m.y}" class="mk`)).join('');
    const svg = el.querySelector('svg.world');
    function set(view) {
      const v = typeof view === 'string' ? VIEWS[view] : view;
      const tx = (v.sx || 195) - v.cx * v.s, ty = v.sy - v.cy * v.s;
      svg.style.transform = `translate(${tx}px, ${ty}px) scale(${v.s})`;
      el.querySelectorAll('.mk').forEach((m) => {
        m.style.transform = `translate(${tx + m.dataset.x * v.s}px, ${ty + m.dataset.y * v.s}px)`;
      });
      el.classList.toggle('far', view === 'far' || v.s < 0.8);
    }
    set(opts.view || 'near');
    return { set };
  }

  return { mount, DONGS, TIERS, tierOf, worldSVG };
})();
