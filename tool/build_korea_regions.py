"""행정동 경계 → 전국 권역 지도 SVG (추억 앨범 시안용, 도 단위 10권역)
쓰는 법: python3 -I tool/build_korea_regions.py HangJeongDong_verYYYYMMDD.geojson docs/design/img/korea-regions.svg
권역 경계선은 SVG 필터(권역 채우기를 살짝 줄여 사이로 잉크색이 보이게)로 그린다.
"""
import json, math, sys

REGIONS = [  # (id, 이름, 색, 시도 이름 앞부분들) — 앱 lib/data/dongs.dart regions 와 같은 색
    ('seoul', '서울', '#F6B8A8', ['서울']),
    ('gyeonggi', '경기', '#FCE3A6', ['경기', '인천']),
    ('gangwon', '강원', '#BFE3C4', ['강원']),
    ('chungbuk', '충북', '#C9E4F0', ['충청북', '충북']),
    ('chungnam', '충남', '#CFD8F7', ['충청남', '충남', '대전', '세종']),
    ('jeonbuk', '전북', '#E9D3F2', ['전북', '전라북']),
    ('jeonnam', '전남', '#F8CFDF', ['전라남', '전남', '광주']),
    ('gbuk', '경북', '#FFD6B0', ['경상북', '대구']),
    ('gnam', '경남', '#C9EDE3', ['경상남', '부산', '울산']),
    ('jeju', '제주', '#FFF0B3', ['제주']),
]
LON0, LAT0, K = 124.5, 38.7, 191.0
COS = math.cos(math.radians(36.3))
TOL = 0.012
MIN_PX = 0.8  # 이보다 작은 조각은 뺀다 (이웃 테두리가 메움)


def proj(lon, lat):
    return ((lon - LON0) * K * COS, (LAT0 - lat) * K)


def dp(pts, tol):
    if len(pts) < 4:
        return pts
    keep = [False] * len(pts); keep[0] = keep[-1] = True
    st = [(0, len(pts) - 1)]
    while st:
        a, b = st.pop(); ax, ay = pts[a]; bx, by = pts[b]; dx, dy = bx - ax, by - ay; nn = dx * dx + dy * dy
        best, bi = -1, -1
        for i in range(a + 1, b):
            px, py = pts[i]
            t = 0 if nn == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / nn))
            d = (px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2
            if d > best: best, bi = d, i
        if bi > 0 and best > tol * tol:
            keep[bi] = True; st += [(a, bi), (bi, b)]
    return [p for p, k in zip(pts, keep) if k]


def main(src, out):
    fs = json.load(open(src, encoding='utf-8'))['features']
    paths = {r[0]: [] for r in REGIONS}
    for f in fs:
        sido = f['properties']['sidonm']
        rid = next((r[0] for r in REGIONS if any(sido.startswith(p) for p in r[3])), None)
        if rid is None:
            print('권역 없음:', sido); continue
        g = f['geometry']
        polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
        for poly in polys:
            s = dp(poly[0], TOL)
            if len(s) < 4: s = poly[0]
            pts = [proj(x, y) for x, y in s]
            xs = [x for x, _ in pts]; ys = [y for _, y in pts]
            if max(xs) - min(xs) < MIN_PX and max(ys) - min(ys) < MIN_PX: continue
            q = []
            for x, y in pts:
                t = (round(x), round(y))
                if not q or q[-1] != t: q.append(t)
            if len(q) < 3:  # 아주 작은 동(서울 등)은 네모로라도 칠해 구멍이 안 나게
                x0, y0 = math.floor(min(xs)), math.floor(min(ys)); x1, y1 = math.ceil(max(xs)), math.ceil(max(ys))
                q = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
            paths[rid].append('M' + 'L'.join(f'{x} {y}' for x, y in q) + 'Z')
    W, H = round(6.5 * K * COS), round((LAT0 - 33.0) * K)
    allp = ''.join(p for v in paths.values() for p in v)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">',
             '<!-- 행정동 경계: 통계청 SGIS(공공누리 제1유형), vuski/admdongkor 가공(CC BY 4.0) -->',
             '<defs><filter id="dil"><feMorphology operator="dilate" radius="2.2"/></filter>',
             '<filter id="ero"><feMorphology operator="erode" radius="4.2"/></filter></defs>',
             f'<path d="{allp}" fill="#24322C" stroke="#24322C" stroke-width="2" filter="url(#dil)"/>']
    for rid, name, col, _ in REGIONS:
        parts.append(f'<g id="{rid}" filter="url(#ero)"><path d="{"".join(paths[rid])}" fill="{col}" stroke="{col}" stroke-width="6"/></g>')
    parts.append('</svg>')
    open(out, 'w').write('\n'.join(parts))
    print(W, H, sum(len(p) for p in parts) // 1024, 'KB')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
