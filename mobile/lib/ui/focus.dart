/// The focused screens (List, Cards, Quiz, today's session, the placement test, the tribulation): one floating
/// glass capsule at the top (back · title · HSK · unit), then the task. The level and unit pickers open as glass
/// menus under the capsule.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/mastery.dart';
import '../data/pinyin.dart';
import '../data/words.dart';
import '../i18n/l10.dart';
import 'glass.dart';
import 'icons.dart';
import 'kit.dart';
import 'motion.dart' show calmOf;
import 'stage.dart' show NoPager;
import 'theme.dart';
import 'widgets.dart';
import 'word_ui.dart';

/// the capsule header shared by the focused screens, Stats and the Soul Sea
class Capsule extends StatelessWidget {
  final String title;
  final bool pickers;
  final List<Widget> trailing;
  final VoidCallback? onBack;

  /// pills before the level and unit pickers (the quiz type)
  final List<Widget> lead;

  /// at the right end of the pill row (a run's count)
  final Widget? pillTrail;

  /// v14: a short line under the title (what this page is)
  final String? sub;
  const Capsule({
    super.key,
    required this.title,
    this.sub,
    this.pickers = false,
    this.trailing = const [],
    this.onBack,
    this.lead = const [],
    this.pillTrail,
  });

  /// where the picker menus drop from (under the pill row)
  static double menuTop(BuildContext c) => MediaQuery.paddingOf(c).top + 10 + 48 + 4 + 8 + 44 + 8;

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final u = app.unit;
    final pills = [
      ...lead,
      if (pickers) ...[
        HeadPill(
          label: '${t.pickLv}: HSK ${app.level}',
          onTap: () => openLevelMenu(context),
          child: Text(
            'HSK ${app.level}',
            style: F.s(15, w: FontWeight.w700, c: th.acc),
          ),
        ),
        HeadPill(
          label: '${t.pickU}: ${u != 0 ? '${t.unit} $u' : t.allU}',
          onTap: () => openUnitMenu(context),
          // beside the quiz type there is less room: the unit's number alone
          child: Text(
            u != 0
                ? (lead.isNotEmpty ? u.toString().padLeft(2, '0') : '${t.unit} ${u.toString().padLeft(2, '0')}')
                : t.allShort,
            style: F.s(15, w: FontWeight.w700, c: p.fg),
          ),
        ),
      ],
    ];
    // v14 (prototype): a round mist back button, the Newsreader title with its line, trailing buttons in one
    // frosted capsule; the pickers as glass pills under it. Written on the painting
    final pk = p.skyInk();
    return SkyZone(
      child: Compact(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  RoundBtn(icon: I.back, onTap: onBack ?? () => backFrom(context), label: t.back),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: FoldTitle(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                title,
                                maxLines: 1,
                                style: F.s(24, family: F.news, w: FontWeight.w500, c: pk.fg, ls: -.2, h: 1.15),
                              ),
                            ),
                            if (sub != null)
                              Text(
                                sub!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: F.s(12.5, c: pk.soft),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (trailing.isNotEmpty)
                    Glass(
                      radius: 999,
                      frost: true,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(mainAxisSize: MainAxisSize.min, children: trailing),
                    ),
                ],
              ),
            ),
            if (pills.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: pillTrail == null ? Clip.none : Clip.hardEdge,
                        // room for the pills' shadows inside the clip
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            for (var i = 0; i < pills.length; i++) ...[if (i > 0) const SizedBox(width: 8), pills[i]],
                          ],
                        ),
                      ),
                    ),
                    ?pillTrail,
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// a glass pill with a chevron that opens a menu (level, unit, quiz type)
class HeadPill extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final String label;
  final Widget? icon;
  const HeadPill({super.key, required this.child, required this.onTap, required this.label, this.icon});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    return Press(
      onTap: onTap,
      scale: .95,
      label: label,
      child: Glass(
        radius: 999,
        height: 44,
        padding: EdgeInsets.fromLTRB(icon != null ? 6 : 16, 0, 12, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 8)],
            child,
            const SizedBox(width: 5),
            Icon2(I.chev, size: 14, color: p.mute),
          ],
        ),
      ),
    );
  }
}

/// the back arrow of a focused screen (a running HSK simulation warns first)
void backFrom(BuildContext context) {
  if (app.backHook != null && app.backHook!()) return;
  app.go(app.screen == 'stats' ? app.prevScreen : 'home');
}

class CapBtn extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final String label;
  const CapBtn({super.key, required this.child, required this.onTap, required this.label});
  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: .95,
    label: label,
    child: Container(
      height: 44,
      constraints: const BoxConstraints(minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      child: child,
    ),
  );
}

/// a glass menu that drops from under the capsule
Future<T?> openMenu<T>(BuildContext context, Widget Function(BuildContext) body, {double width = 440}) {
  final th = Th.of(context);
  final top = Capsule.menuTop(context);
  final dur = motion(context, 240);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: app.t.close,
    barrierColor: Colors.transparent,
    transitionDuration: dur,
    pageBuilder: (c, a1, a2) {
      final sw = MediaQuery.sizeOf(c).width;
      final leftPad = sw > 680 ? ((sw - 640) / 2).clamp(16.0, sw / 3) : 16.0;
      return Th(
        p: th.p,
        acc: th.acc,
        rc: th.rc,
        low: th.low,
        full: th.full,
        fs: th.fs,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.fromLTRB(leftPad, top, 16, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width, maxHeight: MediaQuery.sizeOf(c).height - top - 24),
              child: Material(
                type: MaterialType.transparency,
                child: _MenuBox(child: Builder(builder: body)),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (c, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        alignment: Alignment.topLeft,
        scale: Tween(
          begin: .9,
          end: 1.0,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
        child: child,
      ),
    ),
  );
}

class _MenuBox extends StatelessWidget {
  final Widget child;
  const _MenuBox({required this.child});
  @override
  Widget build(BuildContext context) {
    final th = Th.themeOf(context);
    final r = BorderRadius.circular(22);
    return Glass(
      frost: true,
      borderRadius: r,
      radius: 22,
      padding: const EdgeInsets.all(6),
      shadow: th.low
          ? const []
          : (sh(const [BoxShadow(color: Color.fromRGBO(22, 26, 34, .28), offset: Offset(0, 18), blurRadius: 50)]) ??
                const []),
      child: child,
    );
  }
}

/// a small bar of a level's or unit's mastery (bands from deep green to red)
class MiniBar extends StatelessWidget {
  final MSum s;
  final double width;
  const MiniBar(this.s, {super.key, this.width = 76});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    return SizedBox(
      width: width,
      height: 6,
      child: StackBar(
        [
          for (var k = maxL; k >= 0; k--)
            if (s.lv[k] > 0) (s.lv[k] / s.n, levelColor(p, k)),
        ],
        height: 6,
        gap: 0,
        track: p.sNone,
      ),
    );
  }
}

void openLevelMenu(BuildContext context) {
  openMenu(context, (c) {
    final p = Th.pal(c);
    final t = app.t;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Rich(t.allLv(app.fmt(app.masteredAll()), app.fmt(app.vocab.data.length)), style: F.s(12, c: p.soft)),
          ),
          for (final l in app.vocab.levels)
            Builder(
              builder: (c) {
                final s = app.summary(app.by(l));
                final on = app.level == l;
                return Press(
                  onTap: () {
                    Navigator.pop(c);
                    if (!on) app.setLevel(l);
                  },
                  scale: .97,
                  selected: on,
                  label: 'HSK $l, ${t.words(app.fmt(s.n))}, ${app.pctTxt(s.p)}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: on ? p.l(l).withValues(alpha: .12) : null,
                    ),
                    child: Row(
                      children: [
                        Dot(p.l(l), size: 10),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HSK $l',
                                style: F.s(14.5, w: FontWeight.w700, c: p.fg),
                              ),
                              Text(t.words(app.fmt(s.n)), style: F.s(11.5, c: p.soft)),
                            ],
                          ),
                        ),
                        MiniBar(s),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 44,
                          child: Text(
                            app.pctTxt(s.p),
                            textAlign: TextAlign.right,
                            style: F.s(12.5, w: FontWeight.w700, c: p.fg, feat: F.tab),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          Container(height: 1, color: p.line, margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
          Press(
            onTap: () {
              Navigator.pop(c);
              app.go('stats');
            },
            scale: .97,
            label: t.fullStats,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t.fullStats,
                      style: F.s(14, w: FontWeight.w700, c: Th.of(c).acc),
                    ),
                  ),
                  Icon2(I.chevRight, size: 14, color: Th.of(c).acc),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  });
}

void openUnitMenu(BuildContext context) {
  openMenu(context, (c) {
    final p = Th.pal(c);
    final t = app.t;
    final L = app.level;
    final sa = app.summary(app.by(L));
    final units = app.vocab.units[L] ?? 1;
    final scale = MediaQuery.textScalerOf(c).scale(1).clamp(1.0, 1.8);
    final cols = scale >= 1.3 ? 3 : 4;
    Widget cell(int u, {bool all = false}) {
      final s = all ? sa : app.summary(app.unitItems(u));
      final on = app.unit == u;
      return Press(
        onTap: () {
          Navigator.pop(c);
          app.setUnit(u);
        },
        scale: .95,
        selected: on,
        label: all ? t.allU : '${t.unit} $u, ${app.pctTxt(s.p)}',
        child: Glass(
          solid: true,
          radius: 15,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          color: on ? Th.of(c).acc.withValues(alpha: .16) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  all ? t.allU : '${t.uS}${u.toString().padLeft(2, '0')}',
                  maxLines: 1,
                  style: F.s(14, w: FontWeight.w800, c: p.fg),
                ),
              ),
              Text(
                all
                    ? '${t.words(app.fmt(s.n))} · ${app.pctTxt(s.p)} · ${plainText(t.matureOf(app.fmt(s.mature), app.fmt(s.n)))}'
                    : app.pctTxt(s.p),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: F.s(11, c: p.soft),
              ),
              const SizedBox(height: 5),
              MiniBar(s, width: double.infinity),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cell(0, all: true),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: (1.25 / scale).clamp(.72, 1.25),
            children: [for (var u = 1; u <= units; u++) cell(u)],
          ),
        ],
      ),
    );
  });
}

// ---------------------------------------------------------------- the word list
class ListScreen extends StatefulWidget {
  const ListScreen({super.key});
  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  final _q = TextEditingController(text: app.q);
  final _scroll = ScrollController();
  final _heads = <int, GlobalKey>{};
  final _inView = ValueNotifier<int?>(null);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_whichUnit);
  }

  /// where each unit's divider sits in the list (scroll offset at which it reaches the floating title), noted while
  /// it is on screen: the list drops rows that scrolled far away, so their positions are kept here
  final _at = <int, double>{};
  String _atFor = '';

  /// the unit whose divider has passed under the floating title (the one before the first divider still below it)
  void _whichUnit() {
    if (!mounted) return;
    if (app.unit != 0 || app.q.isNotEmpty || !_scroll.hasClients) {
      _inView.value = null;
      return;
    }
    final sig = '${app.level}|${app.weak}|${app.vocab.levels.length}';
    if (sig != _atFor) {
      _atFor = sig;
      _at.clear();
    }
    final top = MediaQuery.paddingOf(context).top + 64;
    final off = _scroll.offset;
    for (final e in _heads.entries) {
      final b = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.attached || !b.hasSize) continue;
      _at[e.key] = off + b.localToGlobal(Offset.zero).dy - top;
    }
    int? above, below;
    for (final e in _at.entries) {
      if (e.value <= off) {
        if (above == null || e.key > above) above = e.key;
      } else if (below == null || e.key < below) {
        below = e.key;
      }
    }
    _inView.value = above ?? (below != null && below > 1 ? below - 1 : null);
  }

  Timer? _debounce;
  int _top = app.scrollTop;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    _scroll.dispose();
    _inView.dispose();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    if (v.isEmpty) {
      app.q = '';
      app.shown = 60;
      app.changed();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 60), () {
      _debounce = null;
      if (!mounted) return;
      app.q = v;
      app.shown = 60;
      app.changed();
    });
  }

  static final _latinOnly = RegExp(r'^[\u0000-ɏḀ-ỿ\s]*$');

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    if (_debounce == null && _q.text != app.q) {
      _q.value = TextEditingValue(
        text: app.q,
        selection: TextSelection.collapsed(offset: app.q.length),
      );
    }
    if (_top != app.scrollTop) {
      _top = app.scrollTop;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(0, duration: motion(context, 300), curve: Curves.easeOut);
      });
    }
    // a search or one unit: the title says only the screen's name again
    if (_inView.value != null && (app.unit != 0 || app.q.isNotEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _whichUnit());
    }
    final q = app.q.trim().toLowerCase();
    final qp = _latinOnly.hasMatch(app.q) ? plain(app.q) : '';
    var list = q.isNotEmpty
        ? app.vocab.data.where((d) => d.key.contains(q) || (qp.isNotEmpty && d.key.contains(qp))).toList()
        : app.pool();
    if (app.weak) list = list.where((d) => app.lvl(d) < maxL).toList();
    final total = list.length;
    final shown = list.take(app.shown).toList();
    final L = app.level, u = app.unit;
    final label = q.isNotEmpty
        ? t.results(app.fmt(total), app.q)
        : '${u != 0 ? 'No. ${(u - 1) * 50 + 1}–${(u * 50).clamp(0, app.by(L).length)} · ' : ''}${t.words(app.fmt(total))}';
    final bottom = MediaQuery.paddingOf(context).bottom + 90;
    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top + 10)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // v14 · hidup: the level stays one pill; the units are a rail of one-tap chips (no menu), and with
                    // every unit shown the list carries a divider per unit
                    Capsule(
                      title: t.list,
                      lead: [
                        HeadPill(
                          label: '${t.pickLv}: HSK ${app.level}',
                          onTap: () => openLevelMenu(context),
                          child: Text(
                            'HSK ${app.level}',
                            style: F.s(15, w: FontWeight.w700, c: th.acc),
                          ),
                        ),
                      ],
                    ),
                    if (q.isEmpty) ...[const SizedBox(height: 2), const _UnitRail(), const SizedBox(height: 10)],
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: 42,
                            maxWidth: MediaQuery.sizeOf(context).width > 520 ? 320 : double.infinity,
                          ),
                          child: Glass(
                            radius: 999,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(left: 14, right: 6),
                                  child: Icon2(I.search, size: 15, color: p.mute),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _q,
                                    onChanged: _onSearchChanged,
                                    style: F.s(14, c: p.fg),
                                    textInputAction: TextInputAction.search,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      hintText: t.search,
                                      hintStyle: F.s(14, c: p.mute),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                                    ),
                                  ),
                                ),
                                if (_q.text.isNotEmpty || app.q.isNotEmpty)
                                  Press(
                                    label: t.close,
                                    onTap: () {
                                      _debounce?.cancel();
                                      _debounce = null;
                                      _q.clear();
                                      app.q = '';
                                      app.shown = 60;
                                      app.changed();
                                    },
                                    child: SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: Center(child: Icon2(I.close, size: 15, color: p.soft)),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 12),
                              ],
                            ),
                          ),
                        ),
                        _ToggleChip(
                          on: app.hide,
                          label: t.hide_,
                          icon: Icon2(I.eyeOff, size: 14, color: app.hide ? th.acc : p.soft),
                          onTap: () {
                            app.hide = !app.hide;
                            app.changed();
                          },
                        ),
                        _ToggleChip(
                          on: app.weak,
                          label: t.weak,
                          icon: Dot(p.sYellow),
                          onTap: () {
                            app.weak = !app.weak;
                            app.shown = 60;
                            app.changed();
                          },
                        ),
                      ],
                    ),
                    // with no search the rail and the dividers say it; a search names its results
                    if (q.isNotEmpty || u != 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 10, 4, 6),
                        child: SkyNote(label, style: F.s(12.5, w: FontWeight.w600)),
                      )
                    else
                      const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
            if (total == 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    t.empty,
                    textAlign: TextAlign.center,
                    style: F.s(14, c: p.soft),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverLayoutBuilder(
                  builder: (c, sc) {
                    final cols = sc.crossAxisExtent >= 1100 ? 3 : (sc.crossAxisExtent >= 700 ? 2 : 1);
                    if (cols == 1) {
                      // every unit at once: a divider where a unit begins
                      final rows = <Object>[];
                      int? last;
                      for (final d in shown) {
                        if (q.isEmpty && u == 0 && d.u != last) rows.add(d.u);
                        last = d.u;
                        rows.add(d);
                      }
                      return SliverList.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (c, i) => switch (rows[i]) {
                          final Word d => WordCard(d, showLevel: q.isNotEmpty, hide: app.hide),
                          final int unit => _UnitHead(unit, key: _heads.putIfAbsent(unit, GlobalKey.new)),
                          _ => const SizedBox.shrink(),
                        },
                      );
                    }
                    final rows = (shown.length / cols).ceil();
                    return SliverList.builder(
                      itemCount: rows,
                      itemBuilder: (c, r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var k = 0; k < cols; k++) ...[
                                if (k > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: r * cols + k < shown.length
                                      ? RepaintBoundary(
                                          child: WordCard(shown[r * cols + k], showLevel: q.isNotEmpty, hide: app.hide),
                                        )
                                      : const SizedBox(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (total > app.shown)
              SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: GhostBtn(
                      t.more((total - app.shown).clamp(0, 60)),
                      onTap: () {
                        app.shown += 60;
                        app.changed();
                      },
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(child: _Foot(bottom: bottom)),
          ],
        ),
        // the floating title names the unit in view while every unit shows
        ValueListenableBuilder<int?>(
          valueListenable: _inView,
          builder: (c, iu, _) => FloatTitle(
            controller: _scroll,
            title: iu == null ? t.list : '${t.list} · ${t.unit} ${iu.toString().padLeft(2, '0')}',
          ),
        ),
      ],
    );
  }
}

/// the units of the level as one row of chips: every unit, or one of them, in one tap
class _UnitRail extends StatelessWidget {
  const _UnitRail();
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final L = app.level;
    final units = app.vocab.units[L] ?? 1;
    Widget chip(int u) {
      final on = app.unit == u;
      final s = app.summary(u == 0 ? app.by(L) : app.unitItems(u));
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Press(
          onTap: () {
            if (!on) app.setUnit(u);
          },
          scale: .94,
          selected: on,
          label: u == 0 ? '${t.allU}, ${app.pctTxt(s.p)}' : '${t.unit} $u, ${app.pctTxt(s.p)}',
          child: AnimatedContainer(
            duration: motion(context, 200),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            decoration: BoxDecoration(
              color: on ? th.acc : p.cardC.withValues(alpha: .9),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? th.acc : p.line),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  u == 0 ? t.allShort : u.toString().padLeft(2, '0'),
                  style: F.s(13, w: FontWeight.w700, c: on ? onAccOf(th) : p.fg, feat: F.tab, h: 1.1),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  width: 22,
                  child: FillBar(
                    value: s.p / 100,
                    color: on ? onAccOf(th) : th.acc,
                    track: on ? onAccOf(th).withValues(alpha: .3) : null,
                    height: 2.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return NoPager(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [for (var u = 0; u <= units; u++) chip(u)]),
      ),
    );
  }
}

/// where a unit begins in a list of every unit: its number, how much of it is learned
class _UnitHead extends StatelessWidget {
  final int u;
  const _UnitHead(this.u, {super.key});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final s = app.summary(app.unitItems(u));
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
      child: Row(
        children: [
          Text(
            '${t.unit} ${u.toString().padLeft(2, '0')}',
            style: F.s(18, family: F.news, w: FontWeight.w500, c: p.fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FillBar(value: s.p / 100, color: th.acc, height: 4),
          ),
          const SizedBox(width: 10),
          Text(
            app.pctTxt(s.p),
            style: F.s(12.5, w: FontWeight.w600, c: p.soft, feat: F.tab),
          ),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final bool on;
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  const _ToggleChip({required this.on, required this.label, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    return Press(
      onTap: onTap,
      scale: 1.06,
      selected: on,
      label: label,
      child: Glass(
        radius: 999,
        height: 38,
        color: on ? th.acc.withValues(alpha: .12) : null,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 6),
            Text(
              label,
              style: F.s(12.5, w: FontWeight.w700, c: on ? th.acc : th.p.soft),
            ),
          ],
        ),
      ),
    );
  }
}

/// the tone legend and the data note under the list
class _Foot extends StatelessWidget {
  final double bottom;
  const _Foot({required this.bottom});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    final t = app.t;
    const tones = [('妈', 'mā'), ('麻', 'má'), ('马', 'mǎ'), ('骂', 'mà'), ('吗', 'ma')];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 26, 16, bottom),
      child: Column(
        children: [
          Semantics(
            label: t.toneL,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                for (var i = 0; i < 5; i++)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: tones[i].$1,
                          style: F.s(14, w: FontWeight.w900, family: F.hz, c: p.t(i + 1)),
                        ),
                        TextSpan(text: ' ${tones[i].$2} ${i < 4 ? t.tone(i + 1) : t.neutral}'),
                      ],
                    ),
                    style: F.s(12, c: p.soft),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t.foot.replaceAll('{src}', 'hsk30'),
            textAlign: TextAlign.center,
            style: F.s(12, c: p.mute, h: 1.45),
          ),
        ],
      ),
    );
  }
}

/// a run of word chips (summary, test results)
class WordChips extends StatelessWidget {
  final List<Word> words;
  const WordChips(this.words, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final d in words)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(color: p.fgA(.06), borderRadius: BorderRadius.circular(999)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Hz(d, size: 16, weight: FontWeight.w900, family: F.hz),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    app.m1(d),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: F.s(12.5, c: p.fg),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String langLabel(String l) => L10.text(app.texts[l]!.name);

/// iOS: once the large title has scrolled away, a small title fades in on a bar at the top (with the back
/// chevron); avoids Opacity over BackdropFilter by only engaging blur once fully opaque
/// v14 folding title: the large title folds away as its page scrolls (a little smaller, fading, sinking into the
/// top edge), while [FloatTitle] brings the small one in. Transform and opacity only, driven by the scroll position
/// itself (no animation of its own, so it follows the finger exactly). Outside a vertical scroll it stays as it is.
class FoldTitle extends StatefulWidget {
  final Widget child;
  const FoldTitle({super.key, required this.child});
  @override
  State<FoldTitle> createState() => _FoldTitleState();
}

class _FoldTitleState extends State<FoldTitle> {
  ScrollPosition? _pos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Scrollable.maybeOf(context);
    _pos = s != null && s.axisDirection == AxisDirection.down ? s.position : null;
  }

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    if (pos == null || calmOf(context)) return widget.child;
    return ListenableBuilder(
      listenable: pos,
      child: widget.child,
      builder: (c, child) {
        final px = pos.hasPixels ? pos.pixels : 0.0;
        final k = (px / 64).clamp(0.0, 1.0);
        if (k <= 0) return child!;
        return Opacity(
          opacity: 1 - k * .85,
          child: Transform.scale(scale: 1 - .1 * k, alignment: Alignment.centerLeft, child: child),
        );
      },
    );
  }
}

class FloatTitle extends StatelessWidget {
  final ScrollController controller;
  final String title;
  final VoidCallback? onBack;
  const FloatTitle({super.key, required this.controller, required this.title, this.onBack});
  @override
  Widget build(BuildContext context) {
    final p = Th.themePal(context);
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: RepaintBoundary(
        child: ListenableBuilder(
          listenable: controller,
          builder: (c, _) {
            final off = controller.hasClients && controller.positions.length == 1 ? controller.offset : 0.0;
            final k = ((off - 40) / 24).clamp(0.0, 1.0);
            if (k <= 0.01) return const SizedBox.shrink();
            final fg = p.fg.withValues(alpha: k);
            final row = SizedBox(
              height: top + 48,
              child: Padding(
                padding: EdgeInsets.only(top: top),
                child: Row(
                  children: [
                    Press(
                      onTap: onBack ?? () => backFrom(context),
                      scale: .9,
                      label: app.t.back,
                      child: SizedBox(
                        width: 52,
                        height: 48,
                        child: Center(child: Icon2(I.back, size: 22, color: fg, width: 2.4)),
                      ),
                    ),
                    Expanded(
                      child: Transform.translate(
                        offset: Offset(0, 8 * (1 - k)),
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: F.s(18, family: F.news, w: FontWeight.w500, c: fg),
                        ),
                      ),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
            );
            return IgnorePointer(
              ignoring: k < .5,
              child: k >= .99
                  ? Glass(
                      frost: true,
                      radius: 0,
                      borderRadius: BorderRadius.zero,
                      rim: false,
                      shadow: const [],
                      child: row,
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(color: p.surface.withValues(alpha: (p.dark ? .86 : .9) * k)),
                      child: row,
                    ),
            );
          },
        ),
      ),
    );
  }
}
