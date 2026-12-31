// 시안용 가짜 동네 지도 (수원 행궁동 근처를 단순하게 그린 그림 + 행정동 경계)
// 실제 앱은 assets/map/cartoon_map.html (MapLibre) 위에 같은 규칙으로 그린다.
// 3판(2026-12-31): 칭호 = 동 안 내 땅(스티커 반경 30m) 점유율. 칭호가 오르면 색 대신 깃발·구름·큰 깃발·왕관이 늘어난다.
//   V2.mount(el, { view, terr: 내 땅 보기, weather: 'rain'|'snow'|'clouds', theme: 'pastel'|'night'|'retro'|'treasure', king: true })
window.V2 = (function () {
  const W = 780, H = 1000;
  // 행정동 (그림용 모양). occ = 내 땅 점유율(%)
  const DONGS = [
    { id: 'yeonmu', name: '연무동', poly: [[0, 0], [780, 0], [780, 170], [520, 210], [300, 190], [0, 230]] },
    { id: 'hwaseo', name: '화서2동', poly: [[0, 230], [300, 190], [260, 520], [200, 700], [0, 720]] },
    { id: 'haeng', name: '행궁동', poly: [[300, 190], [520, 210], [560, 430], [520, 640], [260, 620], [260, 520]], open: true, occ: 2.1, here: true, center: [445, 605] },
    { id: 'ji', name: '지동', poly: [[520, 210], [780, 170], [780, 560], [560, 430]] },
    { id: 'maegyo', name: '매교동', poly: [[560, 430], [780, 560], [780, 820], [540, 800], [520, 640]], open: true, occ: 0.6, center: [690, 760] },
    { id: 'godeung', name: '고등동', poly: [[0, 720], [200, 700], [260, 620], [520, 640], [540, 800], [520, 1000], [0, 1000]] },
    { id: 'ingye', name: '인계동', poly: [[540, 800], [780, 820], [780, 1000], [520, 1000]] },
  ];
  // 3판 칭호: 점유율 % (lib/data/progress.dart tiers 와 같게)
  const TIERS = [['신입', 0], ['순찰대', 1], ['부대장', 3], ['골목대장', 7]];
  const tierOf = (p) => TIERS.reduce((t, x, i) => (p >= x[1] ? i : t), 0);
  const pctText = (p) => (p >= 10 ? Math.round(p) + '%' : p.toFixed(1) + '%');
  const TERR_R = 17; // 그림 좌표로 반경 30m쯤

  function rnd(seed) { let x = seed; return () => (x = (x * 16807) % 2147483647) / 2147483647; }
  function center(poly) { const n = poly.length; return [poly.reduce((a, p) => a + p[0], 0) / n, poly.reduce((a, p) => a + p[1], 0) / n]; }
  const pstr = (poly) => poly.map((p) => p.join(',')).join(' ');
  function inside(poly, x, y) {
    let c = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      const [xi, yi] = poly[i], [xj, yj] = poly[j];
      if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) c = !c;
    }
    return c;
  }
  // 장식 자리: 동 안에 고르게 퍼진 14곳 (늘 같은 자리)
  function sites(d) {
    const r = rnd(d.id.length * 977 + d.name.charCodeAt(0)), out = [];
    const xs = d.poly.map((p) => p[0]), ys = d.poly.map((p) => p[1]);
    const [x0, x1, y0, y1] = [Math.min(...xs) + 20, Math.max(...xs) - 20, Math.min(...ys) + 30, Math.max(...ys) - 10];
    for (let k = 0; k < 14; k++) {
      let best = null, bd = -1;
      for (let t = 0; t < 30; t++) {
        const x = x0 + r() * (x1 - x0), y = y0 + r() * (y1 - y0);
        if (!inside(d.poly, x, y)) continue;
        const dd = out.reduce((m, [a, b]) => Math.min(m, (a - x) ** 2 + (b - y) ** 2), 1e9);
        if (dd > bd) { bd = dd; best = [x, y]; }
      }
      if (best) out.push(best);
    }
    return out;
  }
  // 내 땅 원 자리 (내 스티커 + 예전에 붙인 스티커들)
  const TERR = [[380, 330], [440, 540], [404, 352], [470, 300], [350, 420], [430, 470], [470, 560], [330, 560], [650, 650], [660, 678]];

  const FX = {
    pastel: { flags: ['#F39A45', '#EE7C8B', '#5FAE78', '#4FA8D8', '#FFC94D'], ink: '#24322C', banner: '#E4572E' },
    night: { flags: ['#FFD46B', '#FFB877', '#8CE0FF'], ink: '#070B18', banner: '#FFD46B' },
    retro: { flags: ['#EE964B', '#F4D35E', '#4FA8D8', '#E4572E'], ink: '#16210F', banner: '#E4572E' },
    treasure: { flags: ['#A8321E', '#4A2E17', '#C8692A'], ink: '#4A2E17', banner: '#A8321E' },
  };
  const BG = { pastel: ['#FFF9ED', '#FDE3CC', '#24322C', '#FFFFFF'], night: ['#1B2140', '#2C3358', '#0B1022', '#3A4270'],
    retro: ['#B9D77A', '#F4D35E', '#16210F', '#E8D7A3'], treasure: ['#EFDCAE', '#E6CF9C', '#4A2E17', '#F3E6C4'] };

  function flagSVG(f, x, y, i) {
    const c = f.flags[i % f.flags.length];
    return `<g class="fx-flag" style="animation-delay:${-i * 0.3}s"><ellipse cx="${x}" cy="${y}" rx="5" ry="2.2" fill="${f.ink}"/><line x1="${x}" y1="${y}" x2="${x}" y2="${y - 32}" stroke="${f.ink}" stroke-width="2.4"/>
      <path class="cloth" d="M${x} ${y - 32} Q ${x + 10} ${y - 36} ${x + 20} ${y - 26} L ${x} ${y - 20} Z" fill="${c}" stroke="${f.ink}" stroke-width="1.6"/></g>`;
  }
  function cloudSVG(f, x, y, i) {
    return `<g class="fx-cloud" style="animation-delay:${-i * 1.7}s"><ellipse cx="${x}" cy="${y + 2}" rx="22" ry="5" fill="rgba(36,50,44,.1)"/>
      <g stroke="${f.ink}" stroke-width="1.8" fill="#fff"><circle cx="${x - 11}" cy="${y - 44}" r="9"/><circle cx="${x}" cy="${y - 50}" r="12"/><circle cx="${x + 12}" cy="${y - 44}" r="9"/></g>
      <g fill="#fff"><circle cx="${x - 11}" cy="${y - 44}" r="7.6"/><circle cx="${x}" cy="${y - 50}" r="10.6"/><circle cx="${x + 12}" cy="${y - 44}" r="7.6"/><rect x="${x - 11}" y="${y - 47}" width="23" height="10"/></g></g>`;
  }
  function bannerSVG(f, x, y) {
    return `<g class="fx-banner"><ellipse cx="${x}" cy="${y}" rx="9" ry="3.4" fill="${f.ink}"/><line x1="${x}" y1="${y}" x2="${x}" y2="${y - 62}" stroke="${f.ink}" stroke-width="3.2"/>
      <path class="cloth" d="M${x} ${y - 62} Q ${x + 18} ${y - 68} ${x + 36} ${y - 54} Q ${x + 20} ${y - 46} ${x} ${y - 41} Z" fill="${f.banner}" stroke="${f.ink}" stroke-width="2"/>
      <text x="${x + 15}" y="${y - 50}" font-size="13" text-anchor="middle" fill="#FFE19A">★</text>
      <text class="crown" x="${x}" y="${y - 70}" font-size="22" text-anchor="middle">👑</text></g>`;
  }
  function sparkSVG(x, y, i) {
    return `<path class="fx-spark" style="animation-delay:${-i * 0.45}s" d="M${x} ${y - 9} Q ${x} ${y} ${x + 9} ${y} Q ${x} ${y} ${x} ${y + 9} Q ${x} ${y} ${x - 9} ${y} Q ${x} ${y} ${x} ${y - 9} Z" fill="#FFD45E"/>`;
  }
  // 칭호 단계 장식: 순찰대 깃발 3 / 부대장 깃발 5 + 구름 3 / 골목대장 깃발 6 + 구름 + 큰 깃발·왕관·반짝이
  function decorSVG(d, f) {
    const t = tierOf(d.occ || 0);
    if (!t) return '';
    const s = sites(d), nFlags = [0, 3, 5, 6][t];
    let out = '';
    s.forEach(([x, y], k) => {
      if (k === 0) return;
      if (k <= nFlags) out += flagSVG(f, x, y, k);
      else if (t >= 2 && k < 4 + nFlags) out += cloudSVG(f, x, y, k);
      else if (t >= 3 && k >= 10) out += sparkSVG(x, y - 20, k);
    });
    if (t >= 3 && s.length) out += bannerSVG(f, s[0][0], s[0][1]);
    return out;
  }

  function worldSVG(opts) {
    opts = opts || {};
    const th = opts.theme || 'pastel', f = FX[th], [bg, bld, ink, road] = BG[th];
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
      const fill = th === 'night' ? (r() < 0.5 ? '#FFD46B' : bld) : bld;
      b += `<rect x="${x + 3}" y="${y + 3}" width="${w}" height="${h}" rx="${th === 'retro' ? 0 : 3}" fill="${ink}" opacity=".85"/><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${th === 'retro' ? 0 : 3}" fill="${fill}" stroke="${ink}" stroke-width="1.6"/>`;
    }
    const open = DONGS.filter((d) => d.open);
    const clip = `<clipPath id="openclip">${open.map((d) => `<polygon points="${pstr(d.poly)}"/>`).join('')}</clipPath>`;
    // 내 땅 = 와드 (늘 켜짐): 해금한 동은 흐린 안개가 남고, 스티커 둘레 30m 원 안만 맑게 + 가는 빛 테두리
    const fogc = th === 'night' ? 'rgb(6,9,22)' : 'rgb(90,100,95)';
    const terr = opts.terr === false ? '' : `<g clip-path="url(#openclip)"><rect width="${W}" height="${H}" fill="${fogc}" fill-opacity=".4" mask="url(#wardm)"/>
        <g fill="none" stroke="rgba(255,240,190,.95)" stroke-width="2">${TERR.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="${TERR_R + 1}"/>`).join('')}</g></g>`;
    return `<svg class="world" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <mask id="fogm"><rect width="${W}" height="${H}" fill="#fff"/>${open.map((d) => `<polygon points="${pstr(d.poly)}" fill="#000"/>`).join('')}</mask>
        ${clip}
        <mask id="wardm"><rect width="${W}" height="${H}" fill="#fff"/>${TERR.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="${TERR_R}" fill="#000"/>`).join('')}</mask>
      </defs>
      <rect width="${W}" height="${H}" fill="${bg}"/>
      <ellipse cx="180" cy="380" rx="78" ry="62" fill="${th === 'night' ? '#1E3640' : '#A9DDB4'}" stroke="${ink}" stroke-width="2"/>
      <path d="M470 -20 C 440 200, 520 380, 470 560 S 520 860, 480 1020" fill="none" stroke="${ink}" stroke-width="16"/><path d="M470 -20 C 440 200, 520 380, 470 560 S 520 860, 480 1020" fill="none" stroke="${th === 'night' ? '#10304E' : '#8CCBF0'}" stroke-width="11"/>
      ${roads.map((d) => `<path d="${d}" fill="none" stroke="${ink}" stroke-width="17" stroke-linecap="${th === 'retro' ? 'square' : 'round'}"/>`).join('')}
      ${roads.map((d) => `<path d="${d}" fill="none" stroke="${road}" stroke-width="12" stroke-linecap="${th === 'retro' ? 'square' : 'round'}"/>`).join('')}
      ${b}
      ${terr}
      <rect width="${W}" height="${H}" fill="${th === 'night' ? 'rgb(6,9,22)' : 'rgb(90,100,95)'}" fill-opacity=".74" mask="url(#fogm)"/>
      ${DONGS.filter((d) => !d.open).map((d) => `<polygon points="${pstr(d.poly)}" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="2" stroke-dasharray="7 7"/>`).join('')}
      ${open.map((d) => `<polygon points="${pstr(d.poly)}" fill="none" stroke="#fff" stroke-width="7" stroke-linejoin="round"/><polygon points="${pstr(d.poly)}" fill="none" stroke="${ink}" stroke-width="3" stroke-linejoin="round"/>`).join('')}
      ${open.map((d) => decorSVG(d, f)).join('')}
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
  const KING = { kind: 'king', x: 500, y: 470, sticker: 'a17', name: '골목참새', href: 'V2King.dc.html' };

  function markerHTML(m) {
    if (m.kind === 'mine') return `<a class="mk mine" href="${m.href}"><img src="../img/${m.sticker}.webp" alt="내 스티커"></a>`;
    if (m.kind === 'gift') return `<a class="mk gift" href="${m.href}" aria-label="${m.from}님이 보낸 스티커"><div class="bub">From. <b>${m.from}</b></div><div class="ring"><img src="../img/${m.sticker}.webp" alt=""></div></a>`;
    if (m.kind === 'lm') return `<div class="mk lm"><img src="../img/lm/${m.art}.svg" alt=""><div class="tx">${m.name}</div></div>`;
    if (m.kind === 'king') return `<a class="mk king" href="${m.href}" aria-label="1등 골목대장 ${m.name}"><div class="cr">👑</div><img src="../img/${m.sticker}.webp" alt=""><div class="ped"></div><div class="tag">${m.name}</div></a>`;
    if (m.kind === 'me') return `<div class="mk"><div class="me"></div></div>`;
    return '';
  }
  function dongTagHTML(d, terr) {
    const [x, y] = d.center || center(d.poly);
    if (d.open) return `<div class="mk dongtag open" data-x="${x}" data-y="${y}"><div class="nm">${d.name} <b>${TIERS[tierOf(d.occ)][0]}${terr === false ? '' : ' · ' + pctText(d.occ)}</b></div></div>`;
    return `<div class="mk dongtag" data-x="${x}" data-y="${y}"><div class="lk">🔒</div><div class="nm">${d.name}</div></div>`;
  }

  // 날씨 효과 (화면에 고정, 캔버스)
  function weather(el, kind) {
    if (!kind) return;
    const c = document.createElement('canvas'); c.className = 'wx';
    el.appendChild(c);
    const g = c.getContext('2d'), Wd = el.clientWidth || 390, Hd = el.clientHeight || 844, dpr = window.devicePixelRatio || 1;
    c.width = Wd * dpr; c.height = Hd * dpr; g.scale(dpr, dpr);
    const n = kind === 'rain' ? 140 : kind === 'snow' ? 90 : 5;
    const ps = Array.from({ length: n }, () => ({ x: Math.random() * Wd, y: Math.random() * Hd, v: 0.6 + Math.random() * 0.8, r: Math.random() }));
    let last = 0;
    (function tick(t) {
      const dt = Math.min(0.08, (t - last) / 1000 || 0.03); last = t;
      g.clearRect(0, 0, Wd, Hd);
      if (kind === 'rain') {
        g.fillStyle = 'rgba(40,55,80,.12)'; g.fillRect(0, 0, Wd, Hd);
        g.strokeStyle = 'rgba(90,130,190,.6)'; g.lineWidth = 1.3; g.beginPath();
        for (const p of ps) { p.y += 620 * p.v * dt; p.x -= 120 * p.v * dt; if (p.y > Hd + 20) { p.y = -20; p.x = Math.random() * (Wd + 80); } if (p.x < -20) p.x += Wd + 40; g.moveTo(p.x, p.y); g.lineTo(p.x + 3, p.y - 15); }
        g.stroke();
      } else if (kind === 'snow') {
        g.fillStyle = 'rgba(255,255,255,.12)'; g.fillRect(0, 0, Wd, Hd);
        for (const p of ps) { p.y += 38 * p.v * dt; p.x += Math.sin(t / 900 + p.r * 9) * 14 * dt; if (p.y > Hd + 6) { p.y = -6; p.x = Math.random() * Wd; }
          g.fillStyle = '#fff'; g.beginPath(); g.arc(p.x, p.y, 1.6 + p.r * 2.4, 0, 7); g.fill(); g.strokeStyle = 'rgba(110,125,150,.35)'; g.lineWidth = 0.8; g.stroke(); }
      } else {
        g.fillStyle = 'rgba(90,100,110,.07)'; g.fillRect(0, 0, Wd, Hd);
        for (const p of ps) { p.x += 9 * p.v * dt; if (p.x > Wd + 160) p.x = -160; const s = 0.9 + p.r * 0.9;
          g.fillStyle = 'rgba(255,255,255,.75)'; g.beginPath(); g.arc(p.x - 34 * s, p.y + 6 * s, 24 * s, 0, 7); g.arc(p.x, p.y - 8 * s, 34 * s, 0, 7); g.arc(p.x + 36 * s, p.y + 6 * s, 24 * s, 0, 7); g.rect(p.x - 34 * s, p.y + 6 * s, 70 * s, 24 * s); g.fill(); }
      }
      if (c.isConnected) requestAnimationFrame(tick);
    })(0);
  }

  // 화면 가운데에 둘 세계 좌표와 확대 배율
  const VIEWS = { near: { s: 1, cx: 420, cy: 430, sy: 430 }, far: { s: 0.68, cx: 400, cy: 500, sy: 440 } };

  function mount(el, opts) {
    opts = opts || {};
    const marks = opts.king ? [...MARKS, KING] : MARKS;
    el.innerHTML = worldSVG(opts) +
      DONGS.map((d) => dongTagHTML(d, opts.terr)).join('') +
      marks.map((m) => markerHTML(m).replace('class="mk', `data-x="${m.x}" data-y="${m.y}" class="mk`)).join('');
    weather(el, opts.weather);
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

  return { mount, DONGS, TIERS, tierOf, pctText, worldSVG };
})();
