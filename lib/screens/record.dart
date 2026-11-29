import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/stickers.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/photo.dart';
import '../widgets/sticker_box.dart';
import '../widgets/ui.dart';
import 'photo_edit.dart';

/// 한 기록에 넣을 수 있는 사진 수
const maxPhotos = 10;

/// 스티커 붙여 기록 (새 기록 / 고치기). 사진은 여러 장
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, this.edit, this.at, this.title, this.via});
  final Spot? edit;

  /// 처음 채워 둘 장소 이름 (친구 추천으로 만들 때)
  final String? title;

  /// 친구 추천으로 직접 가서 만드는 스티커면 그 친구 닉네임
  final String? via;

  /// 지도에서 고른 자리 (해금한 동네 안). 없으면 지금 있는 자리
  final LatLng? at;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late final _title = TextEditingController(text: widget.edit?.title ?? widget.title ?? '');
  late final _memo = TextEditingController(text: widget.edit?.memo ?? '');
  late String _sticker = widget.edit?.stickerId ?? 'a18';
  late final List<String> _photos = [...?widget.edit?.photos];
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
      await s.addSpot(stickerId: _sticker, title: title, memo: _memo.text.trim(), photos: _photos, at: widget.at, via: widget.via);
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
    final e = widget.edit;
    final where = Dongs.byCode(e?.dong) ?? Dongs.at(widget.at ?? s.center);
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? '스티커 붙이기' : '기록 고치기'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(backgroundColor: C.forest, shape: const StadiumBorder()),
              child: Text(_saving ? '저장 중…' : '저장'),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            Row(children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(R.card)),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.elasticOut)), child: c),
                  child: StickerImg(_sticker, key: ValueKey(_sticker), size: 82),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(stickerOf(_sticker).name, style: jua(20)),
                  const SizedBox(height: 4),
                  Text(
                    e != null ? '붙인 자리는 그대로예요' : (where != null ? '${where.name}에 붙여요 · ${where.name} 점수 +1' : '지금 있는 곳에 붙여요'),
                    style: TextStyle(fontSize: 13, color: C.muted),
                  ),
                  if (widget.via != null) ...[
                    const SizedBox(height: 4),
                    Pill('🎁 추천: ${widget.via}', bg: C.peach, fg: C.orangeText),
                  ],
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _title, maxLength: 30, decoration: const InputDecoration(hintText: '어떤 곳인가요? 예: 골목 끝 작은 카페')),
            TextField(controller: _memo, maxLines: 2, maxLength: 200, decoration: const InputDecoration(hintText: '메모 (선택)')),
            const SizedBox(height: 4),
            Row(children: [
              Text('사진 ${_photos.length}/$maxPhotos', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('누르면 꾸미기·대표·빼기', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              height: 84,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (var i = 0; i < _photos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => _photoMenu(i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(children: [
                          SpotPhoto(_photos[i], width: 84, height: 84),
                          if (i == 0) Positioned(left: 4, top: 4, child: Pill('대표', bg: C.orange, fg: C.white)),
                        ]),
                      ),
                    ),
                  ),
                if (_photos.length < maxPhotos)
                  GestureDetector(
                    onTap: _addPhoto,
                    child: Container(
                      width: 84,
                      decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line, width: 1.5)),
                      child: Icon(Icons.add_a_photo_outlined, color: C.forest),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        // 아래: 스티커 보관함 (카톡 이모티콘 창처럼)
        Container(
          height: 330,
          decoration: BoxDecoration(
            color: C.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: [BoxShadow(color: C.shadow, blurRadius: 18, offset: const Offset(0, -4))],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(child: StickerBox(selected: _sticker, onPick: (id) => setState(() => _sticker = id))),
          ),
        ),
      ]),
    );
  }
}
