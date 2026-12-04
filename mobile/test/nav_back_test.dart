// v14 · cepat (Josh: "back from inside BCT A/B lands on Home"): back returns to the screen a page was opened from.
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';

import 'screens_test.dart' show bootApp, sample;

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
}
