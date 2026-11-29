"""행정동 경계 GeoJSON → 앱에 넣을 작은 파일 (assets/data/dong.json.gz)

원자료: 통계청 SGIS 행정동 경계(공공누리 제1유형) 가공본 https://github.com/vuski/admdongkor (CC BY 4.0)
쓰는 법: python3 -I tool/build_dong.py HangJeongDong_verYYYYMMDD.geojson assets/data/dong.json.gz

출력 모양: {"src": 출처, "d": [[코드, 동 이름, 시, 구(없으면 ""), [[링 좌표 정수 델타...], ...]], ...]}
  - 좌표는 1e-5도(약 1m) 단위 정수, 링마다 [x0, y0, dx1, dy1, ...] (경도, 위도 순)
  - 선 모양은 약 12m 오차로 단순화(더글러스-포이커), 아주 작은 섬은 뺀다
"""
import gzip, json, sys

TOL = 0.00012
MIN_AREA = 2e-7  # 제곱도. 약 2,000㎡ 보다 작은 조각은 버림


def dp(pts, tol):
    if len(pts) < 3:
        return pts
    keep = [False] * len(pts)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        ax, ay = pts[a]; bx, by = pts[b]
        dx, dy = bx - ax, by - ay
        nn = dx * dx + dy * dy
        best, bi = -1.0, -1
        for i in range(a + 1, b):
            px, py = pts[i]
            if nn == 0:
                d = (px - ax) ** 2 + (py - ay) ** 2
            else:
                t = ((px - ax) * dx + (py - ay) * dy) / nn
                t = max(0, min(1, t))
                d = (px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2
            if d > best:
                best, bi = d, i
        if bi > 0 and best > tol * tol:
            keep[bi] = True
            stack += [(a, bi), (bi, b)]
    return [p for p, k in zip(pts, keep) if k]


def area(r):
    s = 0.0
    for i in range(len(r) - 1):
        s += r[i][0] * r[i + 1][1] - r[i + 1][0] * r[i][1]
    return abs(s) / 2


def city_of(sidonm, sggnm):
    # 2026년 전남·광주 통합(전남광주통합특별시): 광주의 구는 '광주', 나머지는 시·군 그대로
    if sidonm.startswith('전남광주'):
        return ('광주', sggnm) if sggnm.endswith('구') else (sggnm, '')
    if sidonm.endswith(('특별시', '광역시', '특별자치시')):
        return sidonm, sggnm if sggnm != '세종시' else ''
    for i, ch in enumerate(sggnm):
        if ch in '시군' and i > 0:
            return sggnm[: i + 1], sggnm[i + 1:]
    return sggnm, ''


def main(src, out):
    fs = json.load(open(src, encoding='utf-8'))['features']
    rows, npts = [], 0
    for f in fs:
        p = f['properties']
        g = f['geometry']
        polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
        rings = []
        for poly in polys:
            outer = poly[0]  # 구멍(안쪽 링)은 뺀다: 동 안에 다른 동이 박힌 경우는 그 동이 위에 그려진다
            if area(outer) < MIN_AREA and len(polys) > 1:
                continue
            s = dp(outer, TOL)
            if len(s) < 4:
                s = outer
            q = [(round(x * 1e5), round(y * 1e5)) for x, y in s]
            enc = [q[0][0], q[0][1]]
            for (x0, y0), (x1, y1) in zip(q, q[1:]):
                enc += [x1 - x0, y1 - y0]
            rings.append(enc)
            npts += len(q)
        if not rings:
            continue
        name = p['adm_nm'].split(' ')[-1]
        city, gu = city_of(p['sidonm'], p['sggnm'])
        rows.append([p['adm_cd2'], name, city, gu, rings])
    data = {'src': '통계청 SGIS 행정동 경계(공공누리 제1유형), vuski/admdongkor 가공(CC BY 4.0)', 'd': rows}
    raw = json.dumps(data, ensure_ascii=False, separators=(',', ':')).encode()
    with open(out, 'wb') as fh:
        fh.write(gzip.compress(raw, 9))
    print(len(rows), '동', npts, '점', len(raw) // 1024, 'KB →', len(gzip.compress(raw, 9)) // 1024, 'KB(gzip)')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
