/// 你's profile (app/me.dart): shown once before the first lesson, and from the chapter sheet to change it. Gender,
/// an optional Chinese name, home country, one of four ink looks. One main button.
library;

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/haptics.dart';
import '../app/me.dart';
import 'art_img.dart';
import 'kit.dart' show SegPill;
import '../app/own_voice.dart';
import 'lesson/common.dart' show LCard, LMain;
import 'glass.dart';
import 'sheet.dart';
import 'theme.dart';

class MeSetup extends StatefulWidget {
  /// called after the profile was saved
  final VoidCallback onDone;
  const MeSetup({super.key, required this.onDone});
  @override
  State<MeSetup> createState() => _MeSetupState();
}

class _MeSetupState extends State<MeSetup> {
  late Me me = Me.of(app) ?? Me.first(app.lang);
  late final TextEditingController name = TextEditingController(text: me.name);

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _save() {
    final n = name.text.trim();
    Hx.ok();
    Me.save(app, me.copyWith(name: n, py: n.isEmpty ? '' : Me.pinyinOf(app, n)));
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final lang = app.lang;
    Widget head(String s) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(s, style: F.s(14, w: FontWeight.w800, c: p.soft)),
    );
    return LCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('你', style: F.s(40, family: F.brush, c: th.acc, h: 1)),
          const SizedBox(height: 6),
          Text(t.meTitle, style: F.s(20, w: FontWeight.w800, c: p.fg)),
          const SizedBox(height: 4),
          Text(t.meSub, style: F.s(15, c: p.soft, h: 1.4)),
          head(t.meGender),
          SegPill(
            items: [t.meMale, t.meFemale],
            selected: me.female ? 1 : 0,
            onSelect: (i) => setState(() => me = me.copyWith(g: i == 1 ? 'f' : 'm')),
            label: t.meGender,
          ),
          head(t.meLook),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var k = 0; k < meLooks; k++)
                Press(
                  onTap: () => setState(() => me = me.copyWith(look: k)),
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.sky.pc,
                      border: Border.all(color: k == me.look ? th.acc : Colors.transparent, width: 3),
                    ),
                    alignment: Alignment.center,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text('${k + 1}', style: F.s(20, w: FontWeight.w700, c: p.sky.onPc)),
                        ClipOval(child: ArtImg.person('ni-${me.g}$k', size: 58)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          head(t.meName),
          TextField(
            controller: name,
            maxLength: Me.nameMost,
            style: F.s(20, family: F.hz, c: p.fg),
            decoration: InputDecoration(hintText: t.meNameHint, counterText: ''),
          ),
          Text(t.meNameNote, style: F.s(13, c: p.soft, h: 1.35)),
          head(t.meCountry),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in meCountries)
                Press(
                  onTap: () => setState(() => me = me.copyWith(country: c.code)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: c.code == me.country ? p.sky.primary : p.sky.pc,
                    ),
                    child: Text(
                      c.tr[lang] ?? c.tr['en']!,
                      style: F.s(14, w: FontWeight.w700, c: c.code == me.country ? p.sky.onPrimary : p.sky.onPc),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LMain(label: t.meSave, onTap: _save),
          // 你's lines recorded in the learner's own voice stay on the phone; one tap deletes them all
          FutureBuilder<Set<String>>(
            future: OwnVoice.instance.known(),
            builder: (context, snap) => (snap.data?.isNotEmpty ?? false)
                ? Center(
                    child: TextButton(
                      onPressed: () async {
                        await OwnVoice.instance.deleteAll();
                        if (!context.mounted) return;
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t.meDelVoiceDone)));
                        setState(() {});
                      },
                      child: Text(t.meDelVoice),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// the profile in a sheet (from the chapter sheet)
Future<void> openMeSheet(BuildContext context) => openSheet<void>(
  context,
  (ctx) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    child: MeSetup(onDone: () => Navigator.of(ctx).maybePop()),
  ),
);
