/// The hidden review mode (v2.1, plan 5.5): seven taps on About's heading open it. Pick a level and a chapter, then
/// mark each row ✓ benar, ✎ perbaiki (with a note) or ✗ buang; "Salin hasil" / "Bagikan" hand everything marked so
/// far to a Claude session as one plain text (lib/app/review.dart, mobile/tool/apply_review.py).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app.dart';
import '../app/native.dart';
import '../app/review.dart';
import '../app/syllabus.dart';
import 'glass.dart';
import 'icons.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

void openReview(BuildContext context) {
  openSheet(context, name: 'review', (c) => const ReviewView());
}

/// the review's content (public for the screenshot test)
class ReviewView extends StatefulWidget {
  final int level;
  final int chapter;
  const ReviewView({super.key, this.level = Review.firstLevel, this.chapter = 0});
  @override
  State<ReviewView> createState() => _ReviewViewState();
}

class _ReviewViewState extends State<ReviewView> {
  late int lv = widget.level, chi = widget.chapter;
  bool ready = Review.loaded;

  static const _gap = 6.0, _section = 18.0;

  @override
  void initState() {
    super.initState();
    if (ready) return;
    Review.load(app).then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final chs = SyllabusEngine.chaptersFor(app, lv);
    if (chi >= chs.length) chi = 0;
    final rc = ready && chs.isNotEmpty ? Review.chapter(app, chs[chi]) : null;
    final rows = rc?.all.toList() ?? const <ReviewRow>[];
    Widget head(String s) => Padding(
      padding: const EdgeInsets.only(top: _section, bottom: _gap),
      child: Semantics(
        header: true,
        child: Text(
          s,
          style: F.s(15, w: FontWeight.w800, c: p.fg),
        ),
      ),
    );
    return SheetBody(
      title: t.rvTitle,
      children: [
        _Pills(
          n: Review.lastLevel - Review.firstLevel + 1,
          at: lv - Review.firstLevel,
          label: (i) => t.rvLevel(i + Review.firstLevel),
          even: true,
          onTap: (i) => setState(() {
            lv = i + Review.firstLevel;
            chi = 0;
          }),
        ),
        const SizedBox(height: _gap),
        _Pills(
          n: chs.length,
          at: chi,
          label: (i) => '${i + 1}',
          done: (i) => ready && _allMarked(chs[i]),
          onTap: (i) => setState(() => chi = i),
        ),
        if (rc == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          head('${t.rvCh(chi + 1)} · ${rc.ch.title[app.lang] ?? rc.ch.title['en'] ?? ''}'),
          Text(t.rvCount(Review.marked(app, rows), rows.length), style: F.s(13, c: p.soft)),
          const SizedBox(height: _gap),
          Row(
            children: [
              GhostBtn(t.rvCopy, fontSize: 13, onTap: _copy),
              const SizedBox(width: 8),
              if (Native.I.isAndroid) GhostBtn(t.rvShare, pri: true, fontSize: 13, onTap: _share),
            ],
          ),
          head(t.rvWords),
          for (final r in rc.words) _Row(r, key: ValueKey(r.key)),
          for (var i = 0; i < rc.talks.length; i++) ...[
            head('${t.rvTalk(i + 1)} · ${rc.talks[i].$1.titleIn(app.lang)}'),
            for (final r in rc.talks[i].$2) _Row(r, key: ValueKey(r.key)),
          ],
          head(t.rvGrammar),
          for (final r in rc.grammar) _Row(r, key: ValueKey(r.key)),
          if (rc.lesson.isNotEmpty) ...[head(t.rvLesson), for (final r in rc.lesson) _Row(r, key: ValueKey(r.key))],
          if (rc.story.isNotEmpty) ...[head(t.rvStory), for (final r in rc.story) _Row(r, key: ValueKey(r.key))],
        ],
      ],
    );
  }

  bool _allMarked(SyllabusChapter ch) {
    final rows = Review.chapter(app, ch).all.toList();
    return rows.isNotEmpty && Review.marked(app, rows) == rows.length;
  }

  String? _text() {
    final s = Review.export(app);
    if (s.trim() == Review.exportHead) {
      app.toast(app.t.rvNone);
      return null;
    }
    return s;
  }

  void _copy() {
    final s = _text();
    if (s == null) return;
    Clipboard.setData(ClipboardData(text: s));
    app.toast(app.t.rvCopied);
  }

  void _share() {
    final s = _text();
    if (s != null) Native.I.shareText(s);
  }
}

/// a row of small choices (levels, chapters); a finished chapter gets a tick
class _Pills extends StatelessWidget {
  final int n, at;
  final String Function(int) label;
  final bool Function(int)? done;
  final void Function(int) onTap;

  /// one line of equal cells (the six levels) instead of a wrapping row
  final bool even;
  const _Pills({
    required this.n,
    required this.at,
    required this.label,
    required this.onTap,
    this.done,
    this.even = false,
  });
  static const _min = 36.0, _space = 6.0;
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final cells = [
      for (var i = 0; i < n; i++)
        Press(
          onTap: () => onTap(i),
          scale: .95,
          label: label(i),
          child: Container(
            constraints: const BoxConstraints(minHeight: _min, minWidth: _min),
            padding: EdgeInsets.symmetric(horizontal: even ? 2 : 10, vertical: 8),
            decoration: BoxDecoration(color: i == at ? th.acc : p.sunk, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (done?.call(i) ?? false) ...[
                  Icon2(I.check, size: 12, color: i == at ? p.onAcc : p.good),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    label(i),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: F.s(13, w: FontWeight.w700, c: i == at ? p.onAcc : p.fg),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
    if (even) {
      return Row(
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: _space),
            Expanded(child: cells[i]),
          ],
        ],
      );
    }
    return Wrap(spacing: _space, runSpacing: _space, children: cells);
  }
}

/// one line to check, with its three verdicts and, for ✎, the note
class _Row extends StatefulWidget {
  final ReviewRow r;
  const _Row(this.r, {super.key});
  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  static const _langW = 26.0; // the ID / EN / TH / VI column
  late (ReviewMark, String) m = Review.markOf(app, widget.r.key);
  late final note = TextEditingController(text: m.$2);

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void _set(ReviewMark k) {
    final next = m.$1 == k ? ReviewMark.none : k;
    Review.setMark(app, widget.r.key, next, note: next == ReviewMark.fix ? note.text : '');
    setState(() => m = Review.markOf(app, widget.r.key));
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final r = widget.r;
    final small = F.s(12.5, c: p.soft, h: 1.35);
    final who = r.kind != 'd'
        ? null
        : r.id.endsWith(':t')
        ? t.rvTalkTitle
        : r.id.endsWith(':c')
        ? t.rvEnd
        : r.id.endsWith(':b')
        ? t.rvYou
        : t.rvThem;
    final tint = switch (m.$1) {
      ReviewMark.ok => p.good,
      ReviewMark.fix => p.gold,
      ReviewMark.drop => p.bad,
      ReviewMark.none => p.line,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: p.cardC,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint, width: m.$1 == ReviewMark.none ? 1 : 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (who != null)
            Text(
              who,
              style: F.s(11, w: FontWeight.w700, c: p.mute),
            ),
          if (r.zh.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: r.zh,
                    style: F.s(r.kind == 'w' ? 20 : 16, family: F.zh, w: FontWeight.w600, c: p.fg),
                  ),
                  // a word's pinyin sits beside it; a sentence's goes on its own line
                  if (r.py.isNotEmpty)
                    TextSpan(
                      text: r.kind == 'w' ? '  ${r.py}' : '\n${r.py}',
                      style: F.s(12.5, c: p.soft, h: 1.35),
                    ),
                ],
              ),
            ),
          if (r.extra.isNotEmpty && r.kind == 'g') Text(r.extra, style: F.s(12.5, c: th.acc, h: 1.35)),
          for (final l in Review.langs)
            if ((r.tr[l] ?? '').isNotEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _langW,
                    child: Text(
                      l.toUpperCase(),
                      style: F.s(11, w: FontWeight.w700, c: p.mute, h: 1.6),
                    ),
                  ),
                  Expanded(child: Text(r.tr[l]!, style: small)),
                ],
              ),
          if (r.extra.isNotEmpty && r.kind == 'w') ...[
            const SizedBox(height: 4),
            Text(
              r.extra,
              style: F.s(14, family: F.zh, c: p.fg),
            ),
            if (r.extraTr.isNotEmpty) Text(r.extraTr, style: small),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              _Verdict(I.check, t.rvOk, p.good, m.$1 == ReviewMark.ok, () => _set(ReviewMark.ok)),
              _Verdict(I.qWrite, t.rvFix, p.gold, m.$1 == ReviewMark.fix, () => _set(ReviewMark.fix)),
              _Verdict(I.close, t.rvDrop, p.bad, m.$1 == ReviewMark.drop, () => _set(ReviewMark.drop)),
            ],
          ),
          if (m.$1 == ReviewMark.fix)
            TextField(
              controller: note,
              minLines: 1,
              maxLines: 4,
              style: F.s(14, c: p.fg),
              decoration: InputDecoration(
                isDense: true,
                hintText: t.rvNote,
                hintStyle: F.s(14, c: p.mute),
              ),
              onChanged: (s) => Review.setMark(app, r.key, ReviewMark.fix, note: s),
            ),
        ],
      ),
    );
  }
}

class _Verdict extends StatelessWidget {
  final Ic icon;
  final String label;
  final Color c;
  final bool on;
  final VoidCallback onTap;
  const _Verdict(this.icon, this.label, this.c, this.on, this.onTap);
  static const _h = 40.0;
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Expanded(
      child: Press(
        onTap: onTap,
        scale: .95,
        label: label,
        child: Container(
          height: _h,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: on ? c.withValues(alpha: .18) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? c : p.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon2(icon, size: 14, color: on ? c : p.soft),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: F.s(12.5, w: FontWeight.w700, c: on ? c : p.soft),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
