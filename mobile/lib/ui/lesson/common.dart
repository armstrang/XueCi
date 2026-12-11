/// The guided lesson's shared pieces (ui/lesson.dart): the scene picture (art, else the scroll's ink drawing), the
/// cast, a dialogue bubble whose words can be tapped, the answer box (type, or speak where the phone listens), the
/// pieces to put in order, a list of options, the verdict card and the one main button.
library;

export 'answers.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/haptics.dart';
import '../../app/lesson.dart';
import '../../app/me.dart';
import '../../app/native.dart';
import '../../app/syllabus_content.dart';
import '../../app/voice_pack.dart';
import '../../data/words.dart';
import '../art_img.dart';
import '../glass.dart';
import '../icons.dart';
import '../kit.dart';
import '../motion.dart';
import '../peek.dart';
import '../syllabus_scroll.dart' show ScrollPal, drawScene;
import '../theme.dart';
import '../word_ui.dart' show speak;

/// buttons and options keep this height even on small phones
const lessonTap = 48.0;

/// a phone this short gets the compact layout (smaller picture, tighter gaps)
const lessonSmallH = 560.0;

bool lessonSmall(BuildContext c) => MediaQuery.sizeOf(c).height < lessonSmallH;

/// a Chinese voice: the downloaded voice pack or the phone's own voice
bool lessonCanHear() => app.canSpeak() && app.ttsOK;

/// the microphone with the offline recognizer (Android); elsewhere answers are typed
bool lessonCanTalk() => Native.I.isAndroid || app.canListen;

/// plays a dialogue line: the voice pack's recording when there is one, else the phone's voice
Future<void> lessonSay(String zh, {String? py, String? talkId, int turn = 0, String part = 'zh'}) async {
  if (zh.isEmpty) return;
  if (talkId != null && await VoicePack.instance.play(talkId, turn, part: part)) return;
  await speak(zh, pinyin: py);
}

/// a step's title: its seal in brush, the name, a line under it
class StepHead extends StatelessWidget {
  final String seal, title;
  final String? sub;
  const StepHead(this.seal, this.title, {super.key, this.sub});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(seal, style: F.s(36, family: F.brush, c: th.acc, h: 1)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: F.s(18, w: FontWeight.w800, c: p.fg)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: F.s(13.5, c: p.soft, h: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// the scene: its picture, or the ink drawing of the chapter's place on silk when the art isn't there
class LessonPic extends StatelessWidget {
  final String sceneId;
  final Scene place;
  final double height;
  final List<LSpot> spots;
  final void Function(String h)? onSpot;
  const LessonPic({super.key, required this.sceneId, required this.place, this.height = 150, this.spots = const [], this.onSpot});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final sp = ScrollPal.of(p);
    final art = ArtImg.hasScene(sceneId);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (c, box) => Stack(
            children: [
              Positioned.fill(
                child: art
                    ? ArtImg.scene(sceneId, width: box.maxWidth, height: height)
                    : DecoratedBox(
                        decoration: BoxDecoration(color: sp.silk, border: Border.all(color: p.line)),
                        child: CustomPaint(painter: _ScenePaint(place, sp)),
                      ),
              ),
              if (art)
                for (final s in spots)
                  Positioned(
                    left: s.x * box.maxWidth - lessonTap / 2,
                    top: s.y * height - lessonTap / 2,
                    child: Press(
                      onTap: () => onSpot?.call(s.h),
                      label: s.h,
                      child: SizedBox(
                        width: lessonTap,
                        height: lessonTap,
                        child: Center(
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: sp.seal,
                              border: Border.all(color: sp.silk, width: 2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScenePaint extends CustomPainter {
  final Scene s;
  final ScrollPal sp;
  _ScenePaint(this.s, this.sp);

  /// the scroll draws its places about 60 wide; here one fills most of the frame
  static const _drawn = 64.0;
  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width * .6, size.height * 1.1) / _drawn;
    canvas.save();
    canvas.translate(size.width / 2, size.height * .86);
    canvas.scale(k);
    drawScene(canvas, s, Offset.zero, sp);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePaint o) => o.s != s || o.sp.dark != sp.dark;
}

/// the two people of the chapter: picture (when there is one) over the first character of the name, and the name
class CastRow extends StatelessWidget {
  final List<String> cast;
  const CastRow(this.cast, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final id in cast)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Avatar(id),
              const SizedBox(width: 8),
              Text(castLabel(app, id), style: F.s(16, family: F.hz, w: FontWeight.w600, c: p.fg)),
            ],
          ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  final String id;
  final double size;
  const Avatar(this.id, {super.key, this.size = 40});

  /// 你 has their own look; the flatmate (室友) is drawn with 你's gender
  static String _art(String id) => switch (id) {
        'ni' => Me.filler(app).art,
        'shiyou' => 'shiyou-${Me.filler(app).g}',
        _ => id,
      };
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final name = castLabel(app, id);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(color: p.sky.pc, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(name.isEmpty ? '' : name.substring(0, 1), style: F.s(size * .45, family: F.hz, c: p.sky.onPc)),
          ),
          // an unnamed stranger (a doctor, a clerk) has no picture: the first hanzi of the role shows
          if (roleName(id) == null) ClipOval(child: ArtImg.person(_art(id), size: size)),
        ],
      ),
    );
  }
}

/// a Chinese line whose words can be tapped (the word's card opens; [onWord] tells the lesson)
class TapText extends StatelessWidget {
  final String zh;
  final double size;
  final Color? color;
  final void Function(Word w)? onWord;
  const TapText(this.zh, {super.key, this.size = 21, this.color, this.onWord});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    final st = F.s(size, family: F.hz, w: FontWeight.w500, c: color ?? p.fg, h: 1.35);
    final toks = LessonLex.of(app).cut(zh);
    return Wrap(
      children: [
        for (final (t, w) in toks)
          if (w == null || onWord == null)
            Text(t, style: st)
          else
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Hx.tick();
                onWord!(w);
                Peek.show(context, w);
              },
              child: Text(t, style: st),
            ),
      ],
    );
  }
}

/// one line of the dialogue: who says it, the line (words tappable), pinyin and translation, a play button
class Bubble extends StatelessWidget {
  final String who, zh, py, tr;
  final bool mine, showPy, showTr;
  final VoidCallback? onPlay;
  final void Function(Word w)? onWord;
  final Widget? below;
  const Bubble({
    super.key,
    required this.who,
    required this.zh,
    this.py = '',
    this.tr = '',
    this.mine = false,
    this.showPy = true,
    this.showTr = true,
    this.onPlay,
    this.onWord,
    this.below,
  });
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final bg = mine ? Color.alphaBlend(th.acc.withValues(alpha: p.dark ? .22 : .12), p.cardC) : p.cardC;
    final body = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(mine ? 18 : 6),
          topRight: Radius.circular(mine ? 6 : 18),
          bottomLeft: const Radius.circular(18),
          bottomRight: const Radius.circular(18),
        ),
        border: Border.all(color: p.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TapText(zh, onWord: onWord),
                if (showPy && py.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(py, style: F.s(13, c: p.soft, h: 1.3)),
                ],
                if (showTr && tr.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(tr, style: F.s(13.5, c: p.fg.withValues(alpha: .8), h: 1.35)),
                ],
                ?below,
              ],
            ),
          ),
          if (onPlay != null)
            Press(
              onTap: onPlay!,
              label: zh,
              child: SizedBox(
                width: lessonTap,
                height: lessonTap,
                child: Center(child: Icon2(I.speaker, size: 20, color: th.acc)),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!mine) ...[Avatar(who, size: 34), const SizedBox(width: 8)],
          Flexible(child: body),
          if (mine) ...[const SizedBox(width: 8), Avatar(who, size: 34)],
        ],
      ),
    );
  }
}

/// the verdict after an answer: right or not, and what fits (a model line), springing in
class Verdict extends StatelessWidget {
  final bool ok;
  final String title;
  final String? zh, py, tr, note;
  const Verdict({super.key, required this.ok, required this.title, this.zh, this.py, this.tr, this.note});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return SpringIn(
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: Color.alphaBlend((ok ? p.good : p.gold).withValues(alpha: .12), p.cardC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ok ? p.good : p.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: F.s(15, w: FontWeight.w800, c: ok ? p.good : p.fg)),
            if (zh != null && zh!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(zh!, style: F.s(20, family: F.hz, c: p.fg, h: 1.35)),
            ],
            if (py != null && py!.isNotEmpty) Text(py!, style: F.s(13, c: p.soft)),
            if (tr != null && tr!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(tr!, style: F.s(13.5, c: p.soft, h: 1.35)),
            ],
            if (note != null && note!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(note!, style: F.s(13.5, c: p.fg, h: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}

/// a card rising into place on the sheet spring (still when animations are off)
class SpringIn extends StatefulWidget {
  final Widget child;
  const SpringIn({super.key, required this.child});
  @override
  State<SpringIn> createState() => _SpringInState();
}

class _SpringInState extends State<SpringIn> {
  final _v = SpringValue(0);

  /// how far the card rises, in dp
  static const _rise = 18.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_v.value == 0 && !_v.moving) _v.to(1, Spr.sheet, calm: calmOf(context));
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _v,
    child: widget.child,
    builder: (c, child) => Opacity(
      opacity: _v.value.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, (1 - _v.value) * _rise), child: child),
    ),
  );
}

/// the screen's one main button (full width, at least 48 dp high)
class LMain extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const LMain({super.key, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Opacity(
      opacity: onTap == null ? .45 : 1,
      child: IgnorePointer(ignoring: onTap == null, child: GoBtn(label: label, wide: true, onTap: onTap ?? () {})),
    ),
  );
}

/// a soft card around a step's content
class LCard extends StatelessWidget {
  final Widget child;
  const LCard({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Paper(child: child));
}

/// one answer to pick (the role-play's choices): its meaning, and its Chinese when the help shows it
class LChoice extends StatelessWidget {
  final String tr;
  final String? zh;
  final VoidCallback onTap;
  const LChoice({super.key, required this.tr, this.zh, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Th.of(context).p;
    return Press(
      onTap: onTap,
      label: tr,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: p.cardC,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr, style: F.s(15.5, w: FontWeight.w600, c: p.fg, h: 1.35)),
            if (zh != null) Text(zh!, style: F.s(19, family: F.hz, c: p.soft, h: 1.3)),
          ],
        ),
      ),
    );
  }
}
