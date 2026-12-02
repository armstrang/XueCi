library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../data/bct.dart';
import 'focus.dart';
import 'glass.dart';
import 'icons.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart' show PhraseMic, Spk;
import 'write_sheet.dart' show WriteBtn;

void openBctWords(BuildContext context, [String book = 'b']) =>
    openSheet(context, name: 'bctwords', (c) => BctWordsPage(book));

class BctWordsPage extends StatefulWidget {
  final String book;
  final VoidCallback? onBack;
  const BctWordsPage(this.book, {super.key, this.onBack});
  @override
  State<BctWordsPage> createState() => _WordsState();
}

class _WordsState extends State<BctWordsPage> {
  final q = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  String _query = '';
  String topic = '';
  late String book = widget.book;
  int _limit = 120;
  int _top = app.scrollTop;

  Widget _picker(
    Th th,
    String value,
    Map<String, String> choices,
    ValueChanged<String> change, {
    bool expand = false,
  }) {
    final p = th.p;
    final label = choices[value] ?? '';
    return Press(
      label: label,
      scale: .97,
      onTap: () async {
        app.menuOpen = true;
        app.changed();
        try {
          final picked = await openMenu<String>(
            context,
            (c) => SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in choices.entries)
                    Press(
                      label: entry.value,
                      selected: entry.key == value,
                      scale: .97,
                      onTap: () => Navigator.pop(c, entry.key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: entry.key == value ? Th.of(c).acc.withValues(alpha: .14) : null,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.value,
                                style: F.s(14.5, w: entry.key == value ? FontWeight.w800 : FontWeight.w600, c: p.fg),
                              ),
                            ),
                            if (entry.key == value) Icon2(I.check, size: 16, color: Th.of(c).acc),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
          if (mounted && picked != null && picked != value) change(picked);
        } finally {
          app.menuOpen = false;
          app.changed();
        }
      },
      child: Glass(
        radius: 999,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (expand)
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: F.s(14, w: FontWeight.w700, c: p.fg),
                ),
              )
            else
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: F.s(14, w: FontWeight.w700, c: p.fg),
              ),
            const SizedBox(width: 6),
            Icon2(I.chev, size: 12, color: p.soft),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.isEmpty) {
      setState(() {
        _query = '';
        _limit = 120;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 60), () {
      if (!mounted) return;
      setState(() {
        _query = value;
        _limit = 120;
      });
    });
  }

  String _m(BctW w) => w.t[app.lang] ?? w.t['en'] ?? w.t['id'] ?? '';

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(0, duration: motion(context, 280), curve: Curves.easeOutCubic);
        }
      });
    }
    final bank = app.lm.bct;
    final topics = bank?.topicsOf(book) ?? const <String>[];
    final shown = bank?.filterWords(book, topic, _query, app.lang) ?? const <BctW>[];
    final cap = shown.length > _limit ? _limit : shown.length;
    final onBack = widget.onBack;
    final title = '${t.exBctW} · BCT ${book.toUpperCase()}';
    final search = Row(
      children: [
        if (onBack != null)
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Icon2(I.search, size: 18, color: p.mute),
          ),
        Expanded(
          child: TextField(
            controller: q,
            autocorrect: false,
            enableSuggestions: false,
            style: F.s(15, c: p.fg),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: onBack != null ? 10 : 14,
                vertical: 12,
              ),
              hintText: t.bwSearch,
              hintStyle: F.s(15, c: p.mute),
            ),
            onChanged: _onQueryChanged,
          ),
        ),
        if (q.text.isNotEmpty)
          Press(
            label: t.close,
            onTap: () {
              _debounce?.cancel();
              q.clear();
              setState(() {
                _query = '';
                _limit = 120;
              });
            },
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(child: Icon2(I.close, size: 16, color: p.soft)),
            ),
          ),
      ],
    );
    final controls = <Widget>[
      if (onBack != null) ...[
        Capsule(title: t.list, onBack: onBack),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final bookPicker = _picker(
              th,
              book,
              {'a': 'BCT A', 'b': 'BCT B'},
              (next) => setState(() {
                book = next;
                topic = '';
                _limit = 120;
              }),
            );
            if (topics.isEmpty) {
              return Align(alignment: Alignment.centerLeft, child: bookPicker);
            }
            final categoryPicker = Tooltip(
              message: topic.isEmpty ? t.bwAll : topic,
              child: _picker(
                th,
                topic,
                {'': t.bwAll, for (final name in topics) name: name},
                (next) => setState(() {
                  topic = next;
                  _limit = 120;
                }),
                expand: true,
              ),
            );
            if (constraints.maxWidth /
                    MediaQuery.textScalerOf(context).scale(1) <
                245) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(alignment: Alignment.centerLeft, child: bookPicker),
                  const SizedBox(height: 8),
                  categoryPicker,
                ],
              );
            }
            return Row(
              children: [
                bookPicker,
                const SizedBox(width: 8),
                Expanded(child: categoryPicker),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
      ] else
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            t.exBctWD.replaceAll('BCT B', 'BCT ${book.toUpperCase()}'),
            style: F.s(13.5, c: p.soft, h: 1.45),
          ),
        ),
      if (onBack == null)
        Container(
          decoration: BoxDecoration(
            color: p.sunk,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.gEdge),
          ),
          child: search,
        )
      else
        Glass(radius: 999, child: search),
      const SizedBox(height: 10),
      if (onBack == null && topics.isNotEmpty)
        _picker(
          th,
          topic,
          {'': t.bwAll, for (final name in topics) name: name},
          (value) => setState(() {
            topic = value;
            _limit = 120;
          }),
          expand: true,
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
        child: Text(
          t.bwCount(app.fmt(shown.length)),
          style: F.s(12.5, c: p.mute),
        ),
      ),
    ];
    final empty = Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(t.bwNone, style: F.s(14, c: p.soft)),
    );
    Widget card(BctW word) => RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glass(
        radius: 22,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        word.h,
                        locale: const Locale('zh', 'CN'),
                        style: F.s(
                          24,
                          family: F.hz,
                          w: FontWeight.w800,
                          c: th.acc,
                        ),
                      ),
                      Text(
                        word.p,
                        style: F.s(14, w: FontWeight.w600, c: p.soft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Spk(word.h, pinyin: word.p, size: 30),
                PhraseMic(
                  target: word.h,
                  pinyin: word.p,
                  translation: _m(word),
                  sentence: false,
                  size: 30,
                ),
                WriteBtn(word.h, pinyin: word.p, meaning: _m(word), size: 30),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              _m(word),
              style: F.s(15, w: FontWeight.w700, c: p.fg),
            ),
            if (word.z != null) ...[
              const SizedBox(height: 8),
              Divider(height: 1, color: p.line),
              const SizedBox(height: 8),
              BctExample(word, small: true),
            ],
          ],
        ),
      ),
      ),
    );
    if (onBack == null) {
      return SheetBody(
        titleW: Text(
          title,
          style: F.s(19, w: FontWeight.w800, c: p.fg, h: 1.25),
        ),
        children: [
          ...controls,
          if (cap == 0)
            empty
          else ...[
            for (final word in shown.take(cap)) card(word),
            if (shown.length > cap)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: GhostBtn(
                  t.bsMore(app.fmt(shown.length - cap)),
                  wide: true,
                  onTap: () => setState(() => _limit += 120),
                ),
              ),
          ],
        ],
      );
    }
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView.builder(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            16,
            media.padding.top + 10,
            16,
            keyboard > 0 ? keyboard + 16 : media.padding.bottom + 98,
          ),
          itemCount: 1 + (shown.isEmpty ? 1 : shown.length),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: controls,
              );
            }
            return shown.isEmpty ? empty : card(shown[index - 1]);
          },
        ),
      ),
    );
  }
}

final _braceRe = RegExp('[{}]');

/// the example sentence of a BCT word: the sentence (the word in the accent colour), its pinyin and the
/// translation in the study language, with a speaker
class BctExample extends StatelessWidget {
  final BctW w;
  final bool small;
  const BctExample(this.w, {super.key, this.small = false});

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final z = w.z;
    if (z == null) return const SizedBox.shrink();
    final i = z.indexOf(w.h);
    final tr = w.x?[app.lang] ?? w.x?['en'] ?? w.x?['id'] ?? '';
    final zs = small ? 15.0 : 19.0;
    final base = F.s(zs, family: F.zh, w: FontWeight.w600, c: p.fg, h: 1.45);
    return Column(
      crossAxisAlignment: small
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: i < 0 ? z : z.substring(0, i)),
                    if (i >= 0)
                      TextSpan(
                        text: w.h,
                        style: TextStyle(
                          color: th.acc,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    if (i >= 0) TextSpan(text: z.substring(i + w.h.length)),
                  ],
                ),
                locale: const Locale('zh', 'CN'),
                textAlign: small ? TextAlign.start : TextAlign.center,
                style: base,
              ),
            ),
            const SizedBox(width: 6),
            Spk(z, size: small ? 26 : 32),
            PhraseMic(
              target: z,
              pinyin: w.zp?.replaceAll(_braceRe, ''),
              translation: tr,
              sentence: true,
              size: small ? 26 : 32,
            ),
          ],
        ),
        if (w.zp != null) ...[
          const SizedBox(height: 2),
          Text(
            w.zp!.replaceAll(_braceRe, ''),
            textAlign: small ? TextAlign.start : TextAlign.center,
            style: F.s(small ? 12 : 13.5, c: p.mute, h: 1.35),
          ),
        ],
        if (tr.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            tr,
            textAlign: small ? TextAlign.start : TextAlign.center,
            style: F.s(small ? 13 : 15, c: p.soft, h: 1.4),
          ),
        ],
      ],
    );
  }
}
