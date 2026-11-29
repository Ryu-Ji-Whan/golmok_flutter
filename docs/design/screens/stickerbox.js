// 스티커 보관함 (카카오톡 이모티콘 창처럼): 위 묶음 아이콘 줄은 옆으로 밀리고, 맨 오른쪽 상점은 고정
window.PACKS = [
  { id: 'recent', name: '최근 쓴 스티커', icon: '🕘', items: ['a18', 'b00', 'a13', 'c13', 'a04'] },
  { id: 'basic', name: '기본 팩', items: ['a00', 'a01', 'a02', 'a04', 'a21', 'c01', 'a11', 'a13', 'a14', 'a15', 'a18', 'a19'] },
  { id: 'welcome', name: '환영 팩', items: ['c13', 'a20', 'a17'] },
  { id: 'cat', name: '골목 고양이', items: ['a03', 'c02', 'c03', 'c05'], lock: { 'c03': '매교동 여행자', 'c05': '행궁동 주민' } },
  { id: 'sparrow', name: '참새 친구', items: ['a05', 'a06', 'a07', 'a08', 'a09', 'a10'], lock: { 'a08': '행궁동 주민', 'a09': '행궁동 주민', 'a10': '행궁동 토박이' } },
  { id: 'street', name: '골목 풍경', items: ['a12', 'b04', 'b05', 'b06', 'b07', 'b08', 'b09', 'b10'], lock: { 'b08': '새 동네 해금', 'b09': '새 동네 해금', 'b10': '새 동네 해금' } },
  { id: 'reward', name: '토박이 한정', items: ['b11', 'b12'], lock: { 'b11': '아무 동네 토박이', 'b12': '아무 동네 토박이' } },
  { id: 'snack', name: '골목 간식', items: ['snack_bungeo', 'snack_tteok', 'snack_hotteok', 'snack_icecream', 'snack_coffee', 'snack_goguma'], isNew: true },
  { id: 'weather', name: '오늘 날씨', items: ['wx_sun', 'wx_cloud', 'wx_rain', 'wx_snowman', 'wx_rainbow', 'wx_moon'], isNew: true },
  { id: 'friends', name: '동네 친구들', items: ['ani_shiba', 'ani_loaf', 'ani_duck', 'ani_squirrel', 'ani_hedgehog', 'ani_pigeon'], isNew: true },
  { id: 'say', name: '한마디', items: ['say_good', 'say_again', 'say_matjip', 'say_photo', 'say_secret', 'say_sparkle'], isNew: true },
];
// 새 스티커(이름에 _ 가 있음)는 SVG 시안
window.stSrc = (id) => id.includes('_') ? '../img/st2/' + id + '.svg' : '../img/' + id + '.webp';
window.mountStickerBox = function (el, opts) {
  opts = opts || {};
  const order = opts.order || ['recent', 'say', 'snack', 'weather', 'friends', 'basic', 'welcome', 'cat', 'sparrow', 'street', 'reward'];
  let sel = opts.selected || null;
  let cur = opts.start || 'say';
  el.innerHTML = `<div class="sb-tabs"><div class="sb-scroll" id="sbScroll"></div><a class="sb-shop" href="V2Shop.dc.html" aria-label="스티커 상점"><span>🏪</span><b>상점</b></a></div>
    <div class="sb-title" id="sbTitle"></div><div class="sb-grid" id="sbGrid"></div>`;
  const scroll = el.querySelector('#sbScroll');
  function draw() {
    scroll.innerHTML = order.map((id) => {
      const p = PACKS.find((x) => x.id === id);
      const face = p.icon ? `<span class="em">${p.icon}</span>` : `<img src="${stSrc(p.items[0])}" alt="">`;
      return `<button class="sb-tab${id === cur ? ' on' : ''}" data-id="${id}" aria-label="${p.name}">${face}</button>`;
    }).join('') + `<button class="sb-tab" onclick="location.href='V2StickerManage.dc.html'" aria-label="스티커 묶음 관리"><span class="em">⚙️</span></button>`;
    scroll.querySelectorAll('[data-id]').forEach((b) => b.onclick = () => { cur = b.dataset.id; draw(); });
    const p = PACKS.find((x) => x.id === cur);
    const owned = p.items.filter((i) => !(p.lock || {})[i]).length;
    el.querySelector('#sbTitle').innerHTML = `${p.name} <span>${owned}/${p.items.length}</span>`;
    el.querySelector('#sbGrid').innerHTML = p.items.map((i) => {
      const l = (p.lock || {})[i];
      return l ? `<div class="sb-it lock"><img src="${stSrc(i)}" alt=""><i>🔒</i><small>${l}</small></div>`
               : `<div class="sb-it${i === sel ? ' sel' : ''}" data-st="${i}"><img src="${stSrc(i)}" alt=""></div>`;
    }).join('');
    if (opts.onPick) el.querySelectorAll('[data-st]').forEach((d) => d.onclick = () => { sel = d.dataset.st; opts.onPick(sel); draw(); });
  }
  draw();
};
