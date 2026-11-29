"""새 스티커 24종 (간식·날씨·동네 친구·한마디) — 굵은 잉크 외곽선 + 흰 칼선 테두리 + 볼터치 얼굴
쓰는 법: python3 -I tool/make_stickers.py docs/design/img/st2
앱에 넣을 때는 PNG/WebP로 바꿔서 assets/map/stickers/ 에 (지금은 시안용 SVG)
"""
import os, sys

INK = '#24322C'
WRAP = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-10 -10 140 140">
<defs><filter id="cut" x="-20%" y="-20%" width="140%" height="140%">
<feMorphology in="SourceAlpha" operator="dilate" radius="6" result="d"/>
<feOffset in="d" dx="2" dy="3" result="o"/><feFlood flood-color="#24322C" flood-opacity=".18"/><feComposite in2="o" operator="in" result="sh"/>
<feFlood flood-color="#fff"/><feComposite in2="d" operator="in" result="w"/>
<feMerge><feMergeNode in="sh"/><feMergeNode in="w"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>
<g filter="url(#cut)" stroke="#24322C" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round">
{body}
</g></svg>'''


def face(cx, cy, s=1.0, mouth='smile', blush=True, eyes='dot'):
    e = 9 * s
    out = ''
    if eyes == 'dot':
        for dx in (-e, e):
            out += f'<ellipse cx="{cx+dx}" cy="{cy}" rx="{3.2*s}" ry="{4*s}" fill="{INK}" stroke="none"/><circle cx="{cx+dx+1.2*s}" cy="{cy-1.5*s}" r="{1.2*s}" fill="#fff" stroke="none"/>'
    elif eyes == 'happy':
        for dx in (-e, e):
            out += f'<path d="M{cx+dx-3.5*s} {cy+1*s} q{3.5*s} {-5*s} {7*s} 0" fill="none" stroke-width="{2.6*s}"/>'
    elif eyes == 'sleep':
        for dx in (-e, e):
            out += f'<path d="M{cx+dx-3.5*s} {cy} q{3.5*s} {4*s} {7*s} 0" fill="none" stroke-width="{2.6*s}"/>'
    if blush:
        for dx in (-e * 1.55, e * 1.55):
            out += f'<ellipse cx="{cx+dx}" cy="{cy+5*s}" rx="{4*s}" ry="{2.4*s}" fill="#FF9FAE" stroke="none" opacity=".85"/>'
    if mouth == 'smile':
        out += f'<path d="M{cx-3*s} {cy+4*s} q{3*s} {3.5*s} {6*s} 0" fill="none" stroke-width="{2.4*s}"/>'
    elif mouth == 'open':
        out += f'<path d="M{cx-4*s} {cy+4*s} q{4*s} {7*s} {8*s} 0 z" fill="#E4572E" stroke-width="{2.2*s}"/>'
    elif mouth == 'cat':
        out += f'<path d="M{cx-4*s} {cy+4*s} q{2*s} {3*s} {4*s} 0 q{2*s} {3*s} {4*s} 0" fill="none" stroke-width="{2.2*s}"/>'
    elif mouth == 'o':
        out += f'<ellipse cx="{cx}" cy="{cy+6*s}" rx="{2.2*s}" ry="{2.8*s}" fill="{INK}" stroke="none"/>'
    return out


def text(x, y, t, size=20, fill=INK):
    return f'<text x="{x}" y="{y}" text-anchor="middle" font-family="Jua, \'BM JUA\', sans-serif" font-size="{size}" fill="{fill}" stroke="none">{t}</text>'


S = {}
# ── 간식 ──
S['snack_bungeo'] = ('붕어빵', '''<path d="M14 60 Q30 28 70 32 Q92 34 98 48 L114 34 Q112 60 114 86 L98 72 Q92 88 70 90 Q30 92 14 60 Z" fill="#E9A85A"/>
<path d="M40 44 q6 8 0 16 M52 42 q6 9 0 18 M64 44 q6 8 0 16" fill="none" stroke="#B97830" stroke-width="2.4"/>''' + face(34, 62, 0.85, 'smile'))
S['snack_tteok'] = ('떡볶이', '''<path d="M22 56 L98 56 L90 104 L30 104 Z" fill="#FFFFFF"/><path d="M22 56 L98 56 L95 70 L25 70 Z" fill="#E4572E" stroke="none"/>
<rect x="30" y="34" width="16" height="30" rx="8" fill="#F26B4F" transform="rotate(-18 38 50)"/><rect x="52" y="28" width="16" height="34" rx="8" fill="#F26B4F"/><rect x="74" y="34" width="16" height="30" rx="8" fill="#F26B4F" transform="rotate(16 82 50)"/>
<path d="M60 20 L64 4" stroke-width="4"/><path d="M68 22 L74 8" stroke-width="4"/>''' + face(60, 84, 0.9, 'open'))
S['snack_hotteok'] = ('호떡', '''<ellipse cx="60" cy="66" rx="48" ry="38" fill="#D98E4A"/><ellipse cx="60" cy="62" rx="40" ry="30" fill="#E9A85A" stroke="none"/>
<path d="M44 40 q4 -4 8 0 M70 38 q4 -4 8 0" stroke="#B97830" stroke-width="2.4" fill="none"/>
<path d="M30 20 q4 -8 0 -14 M60 16 q4 -8 0 -14 M90 20 q4 -8 0 -14" stroke="#C9C1B5" stroke-width="3" fill="none"/>''' + face(60, 64, 1, 'cat'))
S['snack_icecream'] = ('아이스크림', '''<path d="M40 64 L60 112 L80 64 Z" fill="#E9B76A"/><path d="M46 72 L74 72 M50 84 L70 84 M54 96 L66 96" stroke="#B97830" stroke-width="2" fill="none"/>
<path d="M34 66 Q28 50 42 44 Q40 26 60 22 Q80 26 78 44 Q92 50 86 66 Z" fill="#FFD3E0"/><path d="M60 22 q4 -10 12 -12" fill="none"/><circle cx="74" cy="9" r="5" fill="#E4572E"/>''' + face(60, 50, 0.85, 'smile'))
S['snack_coffee'] = ('커피', '''<path d="M28 44 L92 44 L86 108 L34 108 Z" fill="#FFFFFF"/><path d="M24 36 L96 36 L94 46 L26 46 Z" fill="#8B5E3C"/>
<path d="M31 64 L89 64 L87 86 L33 86 Z" fill="#7FBF8E" stroke="none"/><path d="M92 58 q16 4 12 20 q-4 12 -16 8" fill="none" stroke-width="4"/>
<path d="M48 26 q4 -8 0 -14 M60 24 q4 -8 0 -14 M72 26 q4 -8 0 -14" stroke="#C9C1B5" stroke-width="3" fill="none"/>''' + face(60, 74, 0.85, 'smile', eyes='happy'))
S['snack_goguma'] = ('군고구마', '''<path d="M18 74 Q16 40 52 34 Q90 28 104 52 Q112 72 92 86 Q60 104 30 94 Q18 88 18 74 Z" fill="#8E4B7A"/>
<path d="M60 40 Q90 36 98 56 Q100 72 84 80 Q64 90 46 84 Q40 60 60 40 Z" fill="#F7C548" stroke-width="2.4"/>
<path d="M30 22 q4 -8 0 -14 M44 18 q4 -8 0 -14" stroke="#C9C1B5" stroke-width="3" fill="none"/>''' + face(72, 62, 0.8, 'smile'))
# ── 날씨 ──
S['wx_sun'] = ('해님', ''.join(f'<path d="M60 60 L{60+52*c} {60+52*s}" stroke="#F7A93B" stroke-width="7"/>' for c, s in [(1,0),(-1,0),(0,1),(0,-1),(.71,.71),(-.71,.71),(.71,-.71),(-.71,-.71)]) +
                   '<circle cx="60" cy="60" r="34" fill="#FFD45E"/>' + face(60, 58, 1.1, 'open'))
S['wx_cloud'] = ('구름', '''<path d="M24 86 Q8 84 10 68 Q12 52 30 54 Q30 30 54 30 Q74 30 80 48 Q102 44 108 64 Q112 86 92 88 Z" fill="#FFFFFF"/>''' + face(60, 66, 1, 'smile'))
S['wx_rain'] = ('비 오는 날', '''<path d="M14 58 Q60 6 106 58 Q96 52 86 58 Q76 50 60 58 Q44 50 34 58 Q24 52 14 58 Z" fill="#7FB3E8"/>
<path d="M60 58 V100 q0 10 -10 10 q-8 0 -8 -8" fill="none" stroke-width="4"/>
<path d="M22 76 l-4 10 M98 74 l-4 10 M30 98 l-4 10 M92 98 l-4 10" stroke="#7FB3E8" stroke-width="4"/>''' + face(60, 40, 0.75, 'smile'))
S['wx_snowman'] = ('눈사람', '''<circle cx="60" cy="84" r="30" fill="#FFFFFF"/><circle cx="60" cy="42" r="24" fill="#FFFFFF"/>
<path d="M40 30 Q60 6 80 30 Z" fill="#E4572E"/><circle cx="60" cy="12" r="6" fill="#FFFFFF"/>
<path d="M38 60 Q60 70 82 60 L84 70 Q60 78 36 70 Z" fill="#5FAE78"/><path d="M60 46 l12 3 l-12 3 z" fill="#F7A93B" stroke-width="2"/>
<circle cx="60" cy="84" r="3" fill="#24322C" stroke="none"/><circle cx="60" cy="96" r="3" fill="#24322C" stroke="none"/>''' + face(60, 40, 0.75, 'none'))
S['wx_rainbow'] = ('무지개', ''.join(f'<path d="M{14+i*7} 84 A{46-i*7} {46-i*7} 0 0 1 {106-i*7} 84" fill="none" stroke="{c}" stroke-width="8" />' for i, c in enumerate(['#F26B4F', '#F7A93B', '#FFD45E', '#7FBF8E', '#7FB3E8'])) +
                       '<path d="M2 92 Q2 76 16 78 Q22 66 34 74 Q44 72 42 88 Q40 98 26 96 Q10 100 2 92 Z" fill="#fff"/><path d="M78 92 Q78 76 92 78 Q98 66 110 74 Q120 72 118 88 Q116 98 102 96 Q86 100 78 92 Z" fill="#fff"/>' + face(60, 70, 0.7, 'smile', blush=True))
S['wx_moon'] = ('달님', '''<path d="M74 10 Q30 18 30 62 Q30 104 76 110 Q36 112 18 80 Q2 42 34 18 Q52 6 74 10 Z" fill="#FFE19A"/>
<path d="M88 30 l3 7 l7 1 l-5 5 l1 7 l-6 -3 l-6 3 l1 -7 l-5 -5 l7 -1 z" fill="#FFD45E" stroke-width="2.2"/>
<path d="M96 66 l2 4 l4 1 l-3 3 l1 4 l-4 -2 l-4 2 l1 -4 l-3 -3 l4 -1 z" fill="#FFD45E" stroke-width="2"/>''' + face(38, 60, 0.8, 'smile', eyes='sleep') + text(66, 92, 'zz', 18))
# ── 동네 친구 ──
S['ani_shiba'] = ('시바 강아지', '''<path d="M26 40 L30 12 L48 30 Z" fill="#E9A85A"/><path d="M94 40 L90 12 L72 30 Z" fill="#E9A85A"/>
<ellipse cx="60" cy="62" rx="44" ry="40" fill="#E9A85A"/><path d="M28 70 Q34 100 60 100 Q86 100 92 70 Q78 60 60 72 Q42 60 28 70 Z" fill="#FFF6E8" stroke="none"/>
<ellipse cx="60" cy="68" rx="6" ry="4.5" fill="#24322C" stroke="none"/>''' + face(60, 56, 1, 'none') + '<path d="M54 78 q6 6 12 0" fill="none" stroke-width="2.6"/>')
S['ani_loaf'] = ('식빵 고양이', '''<path d="M14 98 Q10 56 30 44 L34 22 L48 38 Q60 34 72 38 L86 22 L90 44 Q110 56 106 98 Z" fill="#FFFFFF"/>
<path d="M30 44 Q40 34 50 40 Q44 54 30 52 Z" fill="#F2A65A" stroke="none"/><path d="M70 60 Q86 50 96 66 Q90 80 74 76 Z" fill="#F2A65A" stroke="none"/>
<path d="M14 98 L106 98" />''' + face(60, 62, 0.95, 'cat'))
S['ani_duck'] = ('오리', '''<ellipse cx="62" cy="80" rx="44" ry="28" fill="#FFE070"/><circle cx="46" cy="46" r="26" fill="#FFE070"/>
<path d="M18 50 Q8 56 18 62 Q26 60 28 54 Z" fill="#F7A93B"/><path d="M76 72 Q96 66 100 80" fill="none" stroke-width="3"/>
<path d="M36 104 v8 M58 106 v8" stroke="#F7A93B" stroke-width="5"/>''' + face(50, 42, 0.8, 'none'))
S['ani_squirrel'] = ('다람쥐', '''<path d="M86 100 Q120 86 108 48 Q100 24 80 30 Q96 46 88 70 Q80 90 86 100 Z" fill="#C98850"/>
<ellipse cx="52" cy="76" rx="30" ry="32" fill="#D9995F"/><ellipse cx="52" cy="84" rx="16" ry="18" fill="#FFF1DC" stroke="none"/>
<circle cx="52" cy="44" r="24" fill="#D9995F"/><path d="M34 26 L32 12 L44 22 Z M70 26 L72 12 L60 22 Z" fill="#D9995F"/>
<ellipse cx="52" cy="86" rx="10" ry="12" fill="#B56B2E"/><path d="M42 80 Q52 70 62 80 Z" fill="#7A4A22"/>''' + face(52, 44, 0.85, 'cat'))
S['ani_hedgehog'] = ('고슴도치', '''<path d="M16 84 Q8 60 20 46 L18 34 L30 38 L32 24 L44 32 L50 18 L58 30 L68 18 L74 32 L86 24 L88 38 L100 36 L98 50 Q112 64 104 84 Z" fill="#9C7A5B"/>
<path d="M30 84 Q28 54 60 52 Q92 54 90 84 Z" fill="#FFE8CC"/><path d="M10 84 L110 84" />''' + face(60, 68, 0.9, 'smile'))
S['ani_pigeon'] = ('비둘기', '''<ellipse cx="60" cy="74" rx="40" ry="30" fill="#B8C2CC"/><circle cx="42" cy="44" r="22" fill="#B8C2CC"/>
<path d="M30 56 Q42 70 56 58" fill="#7FBF9E" stroke-width="2.6"/><path d="M20 44 L12 48 L20 50 Z" fill="#F7A93B" stroke-width="2.4"/>
<path d="M70 66 Q92 60 98 78 Q84 86 70 80 Z" fill="#98A4B0"/><path d="M42 102 v8 M60 102 v8" stroke="#F26B4F" stroke-width="4"/>''' + face(44, 40, 0.7, 'none'))
# ── 한마디 ──
def bubble(fill, t, sub='', size=24):
    return f'<path d="M14 26 Q14 12 28 12 L92 12 Q106 12 106 26 L106 70 Q106 84 92 84 L52 84 L34 104 L38 84 L28 84 Q14 84 14 70 Z" fill="{fill}"/>' + text(60, 56 if not sub else 50, t, size) + (text(60, 74, sub, 14) if sub else '')
S['say_good'] = ('여기 좋아!', bubble('#FFE19A', '여기 좋아!', size=21) + '<path d="M92 4 l3 7 l7 1 l-5 5 l1 7 l-6 -3 l-6 3 l1 -7 l-5 -5 l7 -1 z" fill="#FFD45E" stroke-width="2"/>')
S['say_again'] = ('또 올래', '''<path d="M60 108 Q8 72 12 40 Q16 14 40 16 Q54 18 60 32 Q66 18 80 16 Q104 14 108 40 Q112 72 60 108 Z" fill="#FF8FA3"/>''' + text(60, 64, '또 올래', 22, '#fff'))
S['say_matjip'] = ('맛집 인정', '''<path d="M40 104 L40 60 L56 60 Q58 40 64 24 Q72 14 78 24 Q80 36 74 54 L98 54 Q108 56 106 66 L102 96 Q100 106 88 106 Z" fill="#FFD45E"/><rect x="18" y="58" width="22" height="48" rx="4" fill="#7FB3E8"/>''' + text(70, 86, '맛집', 18))
S['say_photo'] = ('인생샷', '''<rect x="10" y="30" width="100" height="70" rx="14" fill="#7FB3E8"/><path d="M38 30 L44 18 L76 18 L82 30" fill="#7FB3E8"/>
<circle cx="60" cy="64" r="22" fill="#FFFFFF"/><circle cx="60" cy="64" r="13" fill="#24322C"/><circle cx="65" cy="59" r="4" fill="#fff" stroke="none"/>
<circle cx="94" cy="44" r="5" fill="#FFD45E" stroke-width="2"/>''' + '<rect x="18" y="104" width="84" height="22" rx="11" fill="#fff"/>' + text(60, 121, '인생샷 스팟', 15))
S['say_secret'] = ('쉿 비밀장소', bubble('#C9B8F0', '쉿!', '비밀 장소', 26))
S['say_sparkle'] = ('반짝반짝', '''<path d="M60 8 Q66 50 104 58 Q66 66 60 108 Q54 66 16 58 Q54 50 60 8 Z" fill="#FFD45E"/>
<path d="M98 14 Q100 26 110 28 Q100 30 98 42 Q96 30 86 28 Q96 26 98 14 Z" fill="#FFE9A8" stroke-width="2.4"/>
<path d="M22 84 Q24 94 32 96 Q24 98 22 108 Q20 98 12 96 Q20 94 22 84 Z" fill="#FFE9A8" stroke-width="2.4"/>''' + face(60, 56, 0.8, 'smile'))

PACKS = {
    '골목 간식': ['snack_bungeo', 'snack_tteok', 'snack_hotteok', 'snack_icecream', 'snack_coffee', 'snack_goguma'],
    '오늘 날씨': ['wx_sun', 'wx_cloud', 'wx_rain', 'wx_snowman', 'wx_rainbow', 'wx_moon'],
    '동네 친구들': ['ani_shiba', 'ani_loaf', 'ani_duck', 'ani_squirrel', 'ani_hedgehog', 'ani_pigeon'],
    '한마디': ['say_good', 'say_again', 'say_matjip', 'say_photo', 'say_secret', 'say_sparkle'],
}

if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k, (name, body) in S.items():
        open(os.path.join(out, k + '.svg'), 'w').write(WRAP.replace('{body}', body))
    print(len(S), '개')
