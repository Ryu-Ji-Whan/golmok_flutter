"""행정동 경계 → 추억 앨범용 도 단위 칠하기 자료 (assets/data/regions.json.gz)
권역: 서울 / 경기(+인천) / 강원 / 충북 / 충남(+대전·세종) / 전북 / 전남(+광주) / 경북(+대구) / 경남(+부산·울산) / 제주
동 모양을 크게 단순화해서 도마다 모아 둔다 (앱 지도가 같은 색으로 칠하면 도 하나처럼 보인다)
쓰는 법: python3 -I tool/build_regions.py HangJeongDong_verYYYYMMDD.geojson assets/data/regions.json.gz
"""
import gzip, json, sys

SIDO = {'11': 'seoul', '41': 'gyeonggi', '28': 'gyeonggi', '51': 'gangwon', '42': 'gangwon', '43': 'chungbuk',
        '44': 'chungnam', '30': 'chungnam', '36': 'chungnam', '52': 'jeonbuk', '45': 'jeonbuk',
        '12': 'jeonnam', '46': 'jeonnam', '29': 'jeonnam', '47': 'gbuk', '27': 'gbuk',
        '48': 'gnam', '26': 'gnam', '31': 'gnam', '50': 'jeju'}
TOL = 0.003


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
    rings = {}
    n = 0
    for f in fs:
        rid = SIDO.get(f['properties']['adm_cd2'][:2])
        if rid is None:
            print('권역 없음', f['properties']['sidonm']); continue
        g = f['geometry']
        for poly in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
            s = dp(poly[0], TOL)
            if len(s) < 4:
                continue
            q = []
            for x, y in s:
                t = [round(x, 3), round(y, 3)]
                if not q or q[-1] != t: q.append(t)
            if len(q) >= 4:
                rings.setdefault(rid, []).append(q); n += len(q)
    raw = json.dumps({'src': '통계청 SGIS 행정동 경계(공공누리 제1유형), vuski/admdongkor 가공(CC BY 4.0)', 'rings': rings}, separators=(',', ':')).encode()
    open(out, 'wb').write(gzip.compress(raw, 9))
    print(n, '점', len(raw) // 1024, 'KB →', len(gzip.compress(raw, 9)) // 1024, 'KB')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
