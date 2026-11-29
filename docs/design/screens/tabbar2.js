// 2판 아래 탭 줄: 동네 지도 · 추억 앨범 (앱 lib/screens/home.dart 와 같은 2칸)
// 쓰는 법: <nav class="tabbar" data-on="local"></nav> + <script src="tabbar2.js"></script>
(function () {
  const tabs = [
    ['local', '동네 지도', 'V2Map', '<path d="m20.5 3-.2.1L15 5.1 9 3 3.4 4.9c-.2.1-.4.3-.4.5V20.5c0 .3.2.5.5.5l.2-.1L9 18.9l6 2.1 5.6-1.9c.2-.1.4-.3.4-.5V3.5c0-.3-.2-.5-.5-.5zM15 19l-6-2.1V5l6 2.1V19z"/>'],
    ['album', '추억 앨범', 'V2Album', '<path d="M18 2H6c-1.1 0-2 .9-2 2v16c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2zM9 4h2v5l-1-.75L9 9V4zm9 16H6V4h1v9l3-2.25L13 13V4h5v16zm-11-3h10l-3.2-4.2-2.3 3-1.6-2.1L7 17z"/>'],
  ];
  document.querySelectorAll('nav.tabbar').forEach((nav) => {
    const on = nav.dataset.on;
    nav.innerHTML = tabs.map(([id, label, page, d]) =>
      `<a href="${page}.dc.html" class="${id === on ? 'on' : ''}"><span class="ic"><svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">${d}</svg></span>${label}</a>`).join('');
  });
})();
