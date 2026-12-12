// v14 · cepat (Josh: "back from inside BCT A/B lands on Home"): back returns to the screen a page was opened from.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/syllabus.dart';
import 'package:xueci/ui/shell.dart';

import 'screens_test.dart' show bootApp, sample;

/// what Android's back does, without the widgets (ui/shell.dart `back`)
void pressBack() => app.go(app.backTarget());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('back returns where the page was opened from', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    app.go('exam');
    app.go('quiz'); // a BCT A/B practice paper opened from the Tests tab
    expect(app.backTarget(), 'exam');
    app.go('talk');
    app.go('bctshadow');
    expect(app.backTarget(), 'talk');
    app.go('home');
    app.go('grammar');
    expect(app.backTarget(), 'home');
    app.go('hskk');
    app.go('shadowing');
    expect(app.backTarget(), 'hskk');
    // Soul Sea still goes back to where it was opened
    app.go('exam');
    app.go('stats');
    expect(app.backTarget(), 'exam');
  });

  // Josh, Dec 2026: Peta Bab → change-level test → back, and back then ran between the two for ever
  testWidgets('back from a page two deep walks home and never runs in a circle', (t) async {
    await t.runAsync(() => bootApp(sample(), lang: 'id'));
    app.go('home');
    app.go('syllabus');
    app.go('placement');
    pressBack();
    expect(app.screen, 'syllabus');
    expect(app.backTarget(), 'home');
    pressBack();
    expect(app.screen, 'home');

    // a chapter's lesson, left by back and by its own "to the map" button
    app.go('syllabus');
    app.go('lesson');
    pressBack();
    expect(app.backTarget(), 'home');
    app.go('lesson');
    app.go('syllabus'); // the lesson's button back to the map
    expect(app.backTarget(), 'home');

    // three deep: each back goes one step up, and the map opens the test again as a new page
    app.go('grammar');
    app.go('list');
    pressBack();
    expect(app.screen, 'grammar');
    pressBack();
    expect(app.screen, 'syllabus');
    app.go('placement');
    expect(app.backTarget(), 'syllabus');
    pressBack();
    pressBack();
    expect(app.screen, 'home');
  });

  testWidgets('the change-level test waits 14 days only once it really begins', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    t.view.physicalSize = const Size(412, 892) * 2.625;
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    app.go('home');
    app.go('syllabus');
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));

    // asked for from the map, then left before it began: no wait
    app.realmJumpPending = true;
    app.go('placement');
    await t.pump(const Duration(milliseconds: 600));
    pressBack();
    await t.pump(const Duration(milliseconds: 600));
    expect(app.screen, 'syllabus');
    expect(app.realmJumpPending, isFalse);
    expect(SyllabusEngine.canRealmJump(app), isTrue);

    // asked for again and begun: the 14 days start now
    app.realmJumpPending = true;
    app.go('placement');
    await t.pump(const Duration(milliseconds: 600));
    expect(SyllabusEngine.canRealmJump(app), isTrue);
    // the page's opening move starts after its first frame and ends before its button takes a tap
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.tap(find.text(app.t.ptBegin));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(app.t.ptBegin), findsNothing);
    expect(SyllabusEngine.realmJumpDaysLeft(app), 14);
    expect(app.realmJumpPending, isFalse);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });

  testWidgets('a placement test opened without the map\'s change-level sheet starts no wait', (t) async {
    await t.runAsync(() => bootApp({'xc_onb': '1'}));
    t.view.physicalSize = const Size(412, 892) * 2.625;
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    app.go('home');
    app.go('syllabus');
    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 600));
    app.go('placement');
    // the page's opening move starts after its first frame and ends before its button takes a tap
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.tap(find.text(app.t.ptBegin));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(app.t.ptBegin), findsNothing);
    expect(SyllabusEngine.canRealmJump(app), isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
  });
}
