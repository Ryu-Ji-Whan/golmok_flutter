import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/stickers.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'photo_edit.dart';

/// 한 기록에 넣을 수 있는 사진 수
const maxPhotos = 10;

/// 스티커 붙여 기록 (새 기록 / 고치기). 사진은 여러 장
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, this.edit, this.at});
  final Spot? edit;

  /// 지도에서 고른 자리 (해금한 동네 안). 없으면 지금 있는 자리
  final LatLng? at;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late final _title = TextEditingController(text: widget.edit?.title ?? '');
  late final _memo = TextEditingController(text: widget.edit?.memo ?? '');
  late String _sticker = widget.edit?.stickerId ?? 'a18';
  late final List<String> _photos = [...?widget.edit?.photos];
  StickerCategory? _cat;
  bool _saving = false;
  bool _saved = false;
  // 이 화면에서 새로 찍거나 고른 사진들 (저장하지 않고 나가면 지운다)
  final List<String> _picked = [];

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    if (!_saved) {
      for (final f in _picked) {
        Photos.delete(f);
      }
    }
    super.dispose();
  }

  Future<void> _save() async {
    final s = StoreScope.read(context);
    final e = widget.edit;
    final at = widget.at ?? s.center;
    if (e == null && !s.canStickAt(at)) {
      toast(context, '해금한 동네 안에서만 스티커를 붙일 수 있어요');
      return;
    }
    setState(() => _saving = true);
    final nav = Navigator.of(context);
    final title = _title.text.trim().isEmpty ? stickerOf(_sticker).name : _title.text.trim();
    if (e == null) {
      await s.addSpot(stickerId: _sticker, title: title, memo: _memo.text.trim(), photos: _photos, at: widget.at);
    } else {
      await s.updateSpot(e.copyWith(stickerId: _sticker, title: title, memo: _memo.text.trim(), photos: List.of(_photos)));
      // 뺀 예전 사진 파일 정리
      for (final f in e.photos) {
        if (!_photos.contains(f)) await Photos.delete(f);
      }
    }
    _saved = true;
    // 쓰지 않게 된 새 사진 정리 (넣었다가 뺀 경우)
    for (final f in _picked) {
      if (!_photos.contains(f)) await Photos.delete(f);
    }
    nav.pop(true);
  }

  Future<void> _take(ImageSource source) async {
    try {
      final path = await Photos.pick(source);
      if (path == null || !mounted) return;
      setState(() {
        _picked.add(path);
        _photos.add(path);
      });
    } on PhotoError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  // 사진 꾸미기: 꾸민 사진은 새 파일로 저장되고, 저장하지 않고 나가면 지운다
  Future<void> _decorate(int i) async {
    final photo = _photos[i];
    final out = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => PhotoEditScreen(photo: photo, date: widget.edit?.createdAt)),
    );
    if (out == null || !mounted) return;
    setState(() {
      _picked.add(out);
      _photos[i] = out;
    });
  }

  void _addPhoto() {
    if (_photos.length >= maxPhotos) {
      toast(context, '사진은 한 곳에 $maxPhotos장까지 넣을 수 있어요');
      return;
    }
    _sheet('사진 넣기', [
      (Icons.photo_camera_outlined, '사진 찍기', () => _take(ImageSource.camera), false),
      (Icons.photo_library_outlined, '앨범에서 고르기', () => _take(ImageSource.gallery), false),
    ]);
  }

  void _photoMenu(int i) => _sheet('사진 ${i + 1}', [
        (Icons.auto_awesome_outlined, '스티커로 꾸미기', () => _decorate(i), false),
        if (i > 0)
          (Icons.star_outline, '대표 사진으로', () => setState(() => _photos.insert(0, _photos.removeAt(i))), false),
        (Icons.delete_outline, '사진 빼기', () => setState(() => _photos.removeAt(i)), true),
      ]);

  void _sheet(String title, List<(IconData, String, VoidCallback, bool)> items) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: C.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final (icon, label, onTap, danger) in items)
                ListTile(
                  leading: Icon(icon, color: danger ? C.danger : C.forest),
                  title: Text(label, style: danger ? const TextStyle(color: C.danger) : null),
                  onTap: () {
                    Navigator.pop(c);
                    onTap();
                  },
                ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final all = stickers.values.where((x) => _cat == null || x.category == _cat).toList()
      ..sort((a, b) {
        final oa = s.owned.contains(a.id) ? 0 : 1, ob = s.owned.contains(b.id) ? 0 : 1;
        return oa != ob ? oa - ob : a.id.compareTo(b.id);
      });
    final e = widget.edit;
    final where = Dongs.byCode(e?.dong) ?? Dongs.at(widget.at ?? s.center);
    return Scaffold(
      appBar: AppBar(title: Text(e == null ? '스티커 붙이기' : '기록 고치기')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        // 미리보기
        CardBox(
          child: Row(children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(R.card)),
              alignment: Alignment.center,
              child: StickerImg(_sticker, size: 80),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(stickerOf(_sticker).name, style: jua(20)),
                const SizedBox(height: 4),
                Text(
                  e != null ? '붙인 자리는 그대로예요' : (where != null ? '${where.name}에 붙여요' : '지금 있는 곳에 붙여요'),
                  style: TextStyle(fontSize: 13, color: C.muted),
                ),
              ]),
            ),
          ]),
        ),
        SectionTitle('스티커 고르기', trailing: Text('${s.owned.length}/${stickers.length}', style: TextStyle(fontSize: 12, color: C.muted))),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _catChip(null, '전체'),
            for (final c in StickerCategory.values) _catChip(c, categoryLabel[c]!),
          ]),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final st in all)
              s.owned.contains(st.id)
                  ? Material(
                      color: st.id == _sticker ? C.peach : C.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: st.id == _sticker ? C.orange : C.lineSoft, width: st.id == _sticker ? 2 : 1),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _sticker = st.id),
                        child: Padding(padding: const EdgeInsets.all(6), child: StickerImg(st.id)),
                      ),
                    )
                  : InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => toast(context, '아직 잠긴 스티커예요. 동네를 해금하거나 칭호를 올리면 열려요'),
                      child: Container(
                        decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(14)),
                        child: Stack(alignment: Alignment.center, children: [
                          Opacity(opacity: 0.15, child: Padding(padding: const EdgeInsets.all(6), child: StickerImg(st.id))),
                          Icon(Icons.lock_rounded, size: 18, color: C.muted),
                        ]),
                      ),
                    ),
          ],
        ),
        const SectionTitle('어떤 곳인가요?'),
        TextField(controller: _title, maxLength: 30, decoration: const InputDecoration(hintText: '예: 저녁마다 고양이가 모이는 벤치')),
        const SizedBox(height: 6),
        TextField(controller: _memo, maxLines: 3, maxLength: 200, decoration: const InputDecoration(hintText: '메모 (선택)')),
        SectionTitle('사진 ${_photos.length}/$maxPhotos', trailing: Text('누르면 꾸미기·대표·빼기', style: TextStyle(fontSize: 12, color: C.muted))),
        SizedBox(
          height: 112,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < _photos.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => _photoMenu(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(children: [
                      SpotPhoto(_photos[i], width: 104, height: 112),
                      if (i == 0)
                        Positioned(left: 6, top: 6, child: Pill('대표', bg: C.orange, fg: C.white)),
                    ]),
                  ),
                ),
              ),
            if (_photos.length < maxPhotos)
              GestureDetector(
                onTap: _addPhoto,
                child: Container(
                  width: 104,
                  decoration: BoxDecoration(
                    color: C.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: C.line, width: 1.5),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_a_photo_outlined, color: C.forest),
                    const SizedBox(height: 4),
                    Text('사진 넣기', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.forest)),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 28),
        PrimaryButton(_saving ? '저장 중…' : '저장하기', onPressed: _saving ? null : _save),
      ]),
    );
  }

  Widget _catChip(StickerCategory? c, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _cat == c,
          selectedColor: C.mint,
          backgroundColor: C.white,
          onSelected: (_) => setState(() => _cat = c),
        ),
      );
}
