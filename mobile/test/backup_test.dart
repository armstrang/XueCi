// Backup codes: this app's codes restore, and codes made by the earlier version (deflate-raw + base64url) read the same.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/app.dart';
import 'package:xueci/app/backup.dart';
import 'package:xueci/app/native.dart';
import 'package:xueci/app/speaking_i18n.dart';
import 'package:xueci/app/syllabus.dart' show SyllabusEngine;
import 'package:xueci/data/store.dart';
import 'package:xueci/engine/fsrs.dart' as fsrs;
import 'package:xueci/engine/js.dart';
import 'package:xueci/engine/model.dart';
import 'package:xueci/ui/backup_sheet.dart';
import 'package:xueci/ui/shell.dart';

final clockMin = jsRound((DateTime.utc(2026, 10, 19, 9).millisecondsSinceEpoch - fsrs.epochMs) / 6e4);

Future<App> boot(Map<String, String> saved) async {
  Native.off = true;
  return App.boot(backend: MemoryBackend(Map.of(saved)), random: LcgRandom(3), clock: () => clockMin, tzOffset: -420, sysLang: 'en');
}

/// made by Node's CompressionStream('deflate-raw'), as backup.js does
const jsCode =
    'XUECI1:bZCxTsNADIbf5Z9d6XxtqPDIa5xuODVHiZq0obkUquhGJBZ2Bh4ACTGw8UBEvAYyQQikerJ-2_9ne0BoWwhu-7iqQDhALCEkCC_PzG8QuhRSBxnA8nn_BnEFMbH1BJbx7gXiLBmae8K5fLw_jK-P49MzxLG2-UxoYvNnfMANxC1obqiwSvCE5r9Cc1L7y5Nqd1KtIMXPvhvIVMqZsN6FWpkJgjoeYg1CPZ1ahhQhsMYuZ4ZnhkFow0q10KcdMmEfuwRxumKKnX7BeR08asbGEBv2hL5SxGQvTOi3Vbo4ft8MsZlwrfhGHeuwXUNQlSCkq9gorQz7DfIX';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a code from the earlier version reads and applies', () async {
    app = await boot({});
    final b = await readCode(app, 'Backup XueCi:\n$jsCode\n— thanks');
    expect(b, isNotNull);
    expect(b!.stats.keys.toSet(), {'1:爱', '1:八'}); // unknown ids are dropped
    expect(b.stats['1:爱'], [5, 1, 12]);
    expect(b.mem!.keys, ['1:爱']);
    expect(await applyCode(app, b), isTrue);
    expect(app.lm.stats['1:爱']!.sublist(0, 2), [5, 1]);
    expect(app.lm.stats['1:八'], [2, 0, 3]);
    expect(app.lm.mem['1:爱']!.w[1], 30);
    expect(app.lm.goal!['lv'], 2);
    expect(app.lm.rest, [0]);
    expect(app.level, 1);
    expect(app.unitBy[1], 2);
    expect(app.qType, 'm');
    expect(app.langPref, 'id');
    expect(app.theme, 'dark');
  });

  test('this app\'s code round-trips', () async {
    app = await boot({});
    await applyCode(app, (await readCode(app, jsCode))!);
    final code = makeCode(app);
    expect(code, startsWith('XUECI1:'));
    // the JSON inside is what backup.js writes
    final raw = utf8.decode(ZLibCodec(raw: true).decode(base64Url.decode(base64Url.normalize(code.substring(7)))));
    final o = json.decode(raw) as Map;
    expect(o['app'], 'xueci');
    expect(o['v'], 2);
    expect((o['ui'] as Map)['unitBy'], containsPair('1', 2));
    final other = await boot({});
    app = other;
    final b = await readCode(other, code);
    expect(b, isNotNull);
    await applyCode(other, b!);
    expect(other.lm.stats['1:爱']!.sublist(0, 2), [5, 1]); // the level comes from the memory state
    expect(other.lm.mem['1:爱']!.w[1], 30);
  });

  test('an edited code that only adds the gate loses it', () async {
    app = await boot({});
    final o = {
      'app': 'xueci',
      'v': 2,
      'at': 1760000000000,
      'stats': {'1:爱': [1, 0, 1]},
      'lvl': {'lv': 6, 'src': 'bt', 'at': 1000, 'r': 7, 'gate': 2000, 'hist': [[7, 2000, 'bt', 3]]},
    };
    final code = 'XUECI0:${base64Url.encode(utf8.encode(json.encode(o))).replaceAll('=', '')}';
    final b = await readCode(app, code);
    expect(b, isNotNull);
    expect(b!.gate, isFalse);
  });

  test('broken codes are refused', () async {
    app = await boot({});
    expect(await readCode(app, 'nothing here'), isNull);
    expect(await readCode(app, 'XUECI1:AAAA'), isNull);
  });
  test('damaged codes never throw: cut, changed and wrongly typed', () async {
    app = await boot({});
    final good = makeCode(app);
    final r = LcgRandom(11);
    // cut at every few places, and single characters changed
    for (var n = 0; n < good.length; n += 7) {
      await readCode(app, good.substring(0, n));
    }
    for (var i = 0; i < 60; i++) {
      final k = 7 + (r.next() * (good.length - 7)).floor();
      final c = 'ABCxyz-_09'[(r.next() * 10).floor()];
      await readCode(app, good.substring(0, k) + c + good.substring(k + 1));
    }
    // right shape, wrong types in every field
    final fields = ['stats', 'mem', 'goal', 'w', 'lvl', 'rest', 'tests', 'mock', 'spk', 'days', 'ui', 'lang', 'theme', 'at', 'v'];
    for (final f in fields) {
      for (final bad in <Object?>[null, 'x', 7, -1, [], {}, [1, 'a', null], {'a': 'b'}, 1e99]) {
        final o = <String, Object?>{'app': 'xueci', 'v': 2, 'at': 1, 'stats': {}, 'mem': {}, 'days': [], 'ui': {}, f: bad};
        final code = 'XUECI0:${base64Url.encode(utf8.encode(json.encode(o))).replaceAll('=', '')}';
        final b = await readCode(app, code); // a refusal or a checked restore, never an exception
        if (b != null) {
          await applyCode(app, b);
          app.lm.baseLevel(); // the engine still works on what was applied
          app.lm.plan();
        }
      }
    }
  });

  test('HUHU2 binary backup preserves full answer logs and universal reader accepts legacy .txt files', () async {
    await clearUndoSnapshot();
    app = await boot({});
    await applyCode(app, (await readCode(app, jsCode))!);
    app.lm.restoreLogs([
      LogE(clockMin - 30, '1:爱', 'm', 3, 24, null, 0),
      LogE(clockMin - 10, '1:八', 'f', 4, 18, null, 0),
    ]);

    final bytes = makeBackupBytes(app, includeLogs: true);
    expect(utf8.decode(bytes.sublist(0, 6)), 'HUHU2\n');

    final fresh = await boot({});
    app = fresh;
    final parsed = await readBackupBytes(fresh, bytes);
    expect(parsed, isNotNull);
    expect(parsed!.logCount, 2);
    expect(await applyRestore(fresh, parsed, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect(fresh.lm.allLog().length, 2);
    expect(fresh.lm.allLog().first.id, '1:爱');

    // Universal reader also accepts raw UTF-8 .txt files containing legacy XUECI1 codes
    final legacyBytes = Uint8List.fromList(utf8.encode('My old backup:\n$jsCode'));
    final legacyParsed = await readBackupBytes(fresh, legacyBytes);
    expect(legacyParsed, isNotNull);
    expect(legacyParsed!.stats.containsKey('1:爱'), isTrue);

    // Rejects random/corrupt binary safely
    expect(await readBackupBytes(fresh, Uint8List.fromList([1, 2, 3, 4, 5, 6, 7])), isNull);
  });

  test('Smart Merge combines progress across 2 devices without losing newer reviews or logs', () async {
    await clearUndoSnapshot();
    // Device A: studied 1:爱 (earlier t=100) + 1:八 + log A
    final devA = await boot({});
    app = devA;
    devA.lm.stats = {'1:爱': [2, 0, 5], '1:八': [4, 0, 10]};
    devA.lm.saveStats();
    devA.lm.replace({
      '1:爱': Mem(w: [5.0, 4.0, 100.0], i: 90),
      '1:八': Mem(w: [4.2, 18.0, 120.0], i: 80),
    });
    devA.lm.restoreLogs([LogE(100, '1:爱', 'm', 3, 20, null, 0)]);

    // Device B: studied 1:爱 (newer t=250, stronger stability 25.0) + 1:爸爸 + donor seal + log B
    final devB = await boot({});
    app = devB;
    devB.lm.stats = {'1:爱': [6, 1, 14], '1:爸爸': [3, 0, 8]};
    devB.lm.saveStats();
    devB.lm.replace({
      '1:爱': Mem(w: [4.1, 25.0, 250.0], i: 150),
      '1:爸爸': Mem(w: [5.0, 9.0, 240.0], i: 200),
    });
    devB.lm.restoreLogs([
      LogE(100, '1:爱', 'm', 3, 20, null, 0), // duplicate of A -> should deduplicate
      LogE(250, '1:爸爸', 'm', 4, 15, null, 0),
    ]);
    devB.store.set('xc_dn', {'n': 2, 'r': [1, 2]});
    final bytesB = makeBackupBytes(devB, includeLogs: true);

    // Merge Device B into Device A
    app = devA;
    final snapB = (await readBackupBytes(devA, bytesB))!;
    expect(await applyRestore(devA, snapB, mode: RestoreMode.merge, saveUndo: true), isTrue);

    // All 3 words exist; 1:爱 picked Device B's newer stability (25.0) while keeping Device A's earlier firstSeen (90)!
    expect(devA.lm.mem.keys.toSet(), {'1:爱', '1:八', '1:爸爸'});
    expect(devA.lm.mem['1:爱']!.w[1], 25.0);
    expect(devA.lm.mem['1:爱']!.i, 90);
    expect(devA.lm.stats['1:八']!.sublist(0, 2), [4, 0]);
    expect(devA.lm.stats['1:爸爸']!.sublist(0, 2), [3, 0]);
    // Logs merged and deduplicated (2 unique entries, not 3)
    expect(devA.lm.allLog().length, 2);
    // Donor seal preserved
    expect((devA.store.get('xc_dn', null) as Map)['n'], 2);

    // Undo Snapshot reverts cleanly back to exact Device A state before merge!
    expect(await hasUndoSnapshot(), isTrue);
    expect(await restoreUndoSnapshot(devA), isTrue);
    expect(devA.lm.mem.keys.toSet(), {'1:爱', '1:八'});
    expect(devA.lm.mem['1:爱']!.w[1], 4.0);
    expect(devA.lm.allLog().length, 1);
    expect(await hasUndoSnapshot(), isFalse);
  });

  test('the Syllabus Map\'s marks travel with the backup: replace sets them, merge joins them, old backups keep them', () async {
    await clearUndoSnapshot();
    // Phone A finished Stage 0 lessons, a mission, a test-out, opened a culture note and jumped a realm
    final devA = await boot({});
    app = devA;
    devA.note['sy'] = {
      's0': ['0', '1'],
      'm': ['h1-01'],
      'to': ['h1-02'],
      'ch': ['h1-0'],
      'rj': 5000,
    };
    devA.saveNote();
    final bytesA = makeBackupBytes(devA, includeLogs: true);

    // A new phone: a full replace brings every mark over
    final fresh = await boot({});
    app = fresh;
    final snapA = (await readBackupBytes(fresh, bytesA))!;
    expect(snapA.sy, isNotNull);
    expect(await applyRestore(fresh, snapA, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect(fresh.note['sy'], {
      's0': ['0', '1'],
      'm': ['h1-01'],
      'to': ['h1-02'],
      'ch': ['h1-0'],
      'rj': 5000,
    });
    expect(SyllabusEngine.stage0Flags(fresh).take(3), [true, true, false]);

    // Phone C has marks of its own: a merge joins both, keeps the skip and the later realm jump
    final devC = await boot({});
    app = devC;
    devC.note['sy'] = {
      'm': ['h1-03'],
      'g': ['h1-05'],
      's0s': true,
      'rj': 9000,
    };
    devC.saveNote();
    final snapA2 = (await readBackupBytes(devC, bytesA))!;
    expect(await applyRestore(devC, snapA2, mode: RestoreMode.merge, saveUndo: true), isTrue);
    expect(devC.note['sy'], {
      's0': ['0', '1'],
      'g': ['h1-05'],
      'm': ['h1-01', 'h1-03'],
      'ch': ['h1-0'],
      'to': ['h1-02'],
      's0s': true,
      'rj': 9000,
    });
    // ... and the undo puts phone C's own marks back exactly
    expect(await restoreUndoSnapshot(devC), isTrue);
    expect(devC.note['sy'], {
      'g': ['h1-05'],
      'm': ['h1-03'],
      's0s': true,
      'rj': 9000,
    });

    // A backup made before the marks were backed up (no `sy`) leaves this phone's marks alone, also on a full replace
    app = devC;
    final old = (await readCode(devC, jsCode))!;
    expect(old.sy, isNull);
    expect(await applyRestore(devC, old, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect((devC.note['sy'] as Map)['m'], ['h1-03']);

    // Only the known marks with short ids survive a checked backup
    expect(
      cleanSyllabusMarks({
        'm': ['h1-01', 'h1-01', 7, '<script>', ''],
        'to': 'h1-02',
        'zz': [1],
        's0s': 'yes',
        'rj': -3,
      }),
      {
        'm': ['7', 'h1-01'],
      },
    );
    expect(cleanSyllabusMarks({'g': []}), isNull);
  });

  test('the guided lessons\' marks (sl, sp) travel with the backup; a backup without them keeps this phone\'s', () async {
    await clearUndoSnapshot();
    final devA = await boot({});
    app = devA;
    devA.note['sl'] = {
      'h1-01': {'st': 9, 'd': 300, 'rv': 303, 'q': 90, 'try': '你好'},
    };
    devA.note['sp'] = {
      '1-036': [300],
    };
    devA.saveNote();
    final bytes = makeBackupBytes(devA, includeLogs: true);
    final fresh = await boot({});
    app = fresh;
    final snap = (await readBackupBytes(fresh, bytes))!;
    expect(await applyRestore(fresh, snap, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect((fresh.note['sl'] as Map)['h1-01'], {'st': 9, 'd': 300, 'rv': 303, 'sp': 0, 'q': 90, 'rq': 0, 'try': '你好'});
    expect(fresh.note['sp'], {
      '1-036': [300],
    });
    final old = (await readCode(fresh, jsCode))!;
    expect(old.sl, isNull);
    expect(await applyRestore(fresh, old, mode: RestoreMode.replace, saveUndo: false), isTrue);
    expect((fresh.note['sl'] as Map).keys, ['h1-01']);
  });

  test('DriveSyncController performs 2-way Smart-Merge sync and handles offline errors gracefully', () async {
    await clearUndoSnapshot();
    // Prepare cloud snapshot with 1:爸爸
    final cloudApp = await boot({});
    app = cloudApp;
    cloudApp.lm.stats = {'1:爸爸': [3, 0, 8]};
    cloudApp.lm.saveStats();
    cloudApp.lm.replace({'1:爸爸': Mem(w: [4.5, 12.0, 200.0], i: 180)});
    final cloudBytes = makeBackupBytes(cloudApp, includeLogs: true);

    // Local device has 1:八
    final localApp = await boot({});
    app = localApp;
    localApp.lm.stats = {'1:八': [2, 0, 5]};
    localApp.lm.saveStats();
    localApp.lm.replace({'1:八': Mem(w: [5.0, 6.0, 150.0], i: 140)});

    Uint8List? uploadedBytes;
    var offlineMode = false;
    Native.callTest = (method, arg) async {
      switch (method) {
        case 'driveStatus':
          return {'available': true, 'connected': false, 'email': '', 'lastSyncMs': 0};
        case 'driveSignIn':
          return {'ok': true, 'email': 'tester@gmail.com'};
        case 'driveDownload':
          if (offlineMode) return {'error': 'offline'};
          return {'bytes': cloudBytes};
        case 'driveUpload':
          if (offlineMode) return {'ok': false, 'error': 'offline'};
          uploadedBytes = arg as Uint8List;
          return {'ok': true, 'syncedAt': localApp.nowMs()};
        case 'driveSignOut':
          return null;
      }
      return null;
    };
    addTearDown(() => Native.callTest = null);

    expect(await localApp.driveSync.connect(localApp), isTrue);
    expect(localApp.driveSync.state.connected, isTrue);
    expect(localApp.driveSync.state.email, 'tester@gmail.com');
    // Local now has BOTH 1:八 and cloud's 1:爸爸
    expect(localApp.lm.mem.keys.toSet(), {'1:八', '1:爸爸'});
    // Uploaded bytes also contain both merged words
    expect(uploadedBytes, isNotNull);
    final checkUp = await readBackupBytes(localApp, uploadedBytes!);
    expect(checkUp!.mem!.keys.toSet(), {'1:八', '1:爸爸'});

    // Offline sync fails gracefully without disconnecting
    offlineMode = true;
    expect(await localApp.driveSync.syncNow(localApp, manual: true), isFalse);
    expect(localApp.driveSync.state.connected, isTrue);
    expect(localApp.driveSync.state.errorCode, 'offline');
  });

  test('Drive sync merges a grammar-only learner, never uploads over a backup it cannot read, and notes every practice', () async {
    await clearUndoSnapshot();
    // the backup in Drive: another phone's words
    final cloudApp = await boot({});
    app = cloudApp;
    cloudApp.lm.stats = {'1:爸爸': [3, 0, 8]};
    cloudApp.lm.saveStats();
    cloudApp.lm.replace({'1:爸爸': Mem(w: [4.5, 12.0, 200.0], i: 180)});
    final cloudBytes = makeBackupBytes(cloudApp, includeLogs: true);

    // this phone: grammar and Stage 0 only, no word yet (Home still calls it new), but something to keep
    final local = await boot({});
    app = local;
    const gid = '1-001';
    local.gprog.answer(gid, true);
    local.note['sy'] = {
      's0': ['0', '1'],
    };
    local.saveNote();
    expect(local.isNewbie(), isTrue);
    expect(local.hasAnyProgress(), isTrue);

    Object? cloud = cloudBytes;
    var uploads = 0;
    void Function()? duringUpload;
    Native.callTest = (method, arg) async {
      switch (method) {
        case 'driveStatus':
          return {'available': true, 'connected': false, 'email': '', 'lastSyncMs': 0};
        case 'driveSignIn':
          return {'ok': true, 'email': 'tester@gmail.com'};
        case 'driveDownload':
          return {'bytes': cloud};
        case 'driveUpload':
          uploads++;
          duringUpload?.call();
          return {'ok': true, 'syncedAt': local.nowMs()};
        case 'driveSignOut':
          return null;
      }
      return null;
    };
    addTearDown(() => Native.callTest = null);

    // the first sync merges: Drive's words come in, the grammar and Stage 0 stay, and the restore can be undone
    expect(await local.driveSync.connect(local), isTrue);
    expect(local.lm.mem.keys, contains('1:爸爸'));
    expect(local.gprog.j.containsKey(gid), isTrue);
    expect((local.note['sy'] as Map)['s0'], ['0', '1']);
    expect(await hasUndoSnapshot(), isTrue);
    expect(local.driveSync.state.pendingUpload, isFalse);
    expect(uploads, 1);

    // practising the same grammar point again marks the phone as waiting for Drive
    local.gprog.answer(gid, true);
    local.noteDriveDirty();
    expect(local.driveSync.state.pendingUpload, isTrue);

    // progress made while an upload travels is not in it: the phone keeps waiting, and the next sync clears it
    duringUpload = () {
      local.gprog.answer(gid, false);
      local.noteDriveDirty();
    };
    expect(await local.driveSync.syncNow(local), isTrue);
    expect(local.driveSync.state.pendingUpload, isTrue);
    duringUpload = null;
    expect(await local.driveSync.syncNow(local), isTrue);
    expect(local.driveSync.state.pendingUpload, isFalse);

    // a Drive backup this version cannot read is never replaced by this phone's
    final before = uploads;
    cloud = Uint8List.fromList([...utf8.encode('HUHU2\n'), 1, 2, 3, 4, 5]);
    expect(await local.driveSync.syncNow(local, manual: true), isFalse);
    expect(uploads, before);
    expect(local.driveSync.state.errorCode, 'cloud_unreadable');
    expect(local.driveSync.state.pendingUpload, isTrue);
    expect(local.gprog.j.containsKey(gid), isTrue);
    await local.driveSync.disconnect();
  });

  testWidgets('BackupSheet shows clean Google Drive + .huhulingo File UI without XUECI1 text field', (t) async {
    t.view.physicalSize = const Size(412, 892);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    await t.runAsync(() async {
      await clearUndoSnapshot();
      app = await boot({});
      await app.setLang('en', silent: true);
    });

    await t.pumpWidget(const XueCiApp());
    await t.pump(const Duration(milliseconds: 500));

    final ctx = navKey.currentContext!;
    openBackup(ctx);
    await t.pump(const Duration(milliseconds: 600));

    // Clean UI: Google Drive + File actions, zero XUECI1 TextField!
    expect(find.text('Google Drive Sync'), findsOneWidget);
    expect(find.text('Save to File'), findsOneWidget);
    expect(find.text('Restore from File'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('XUECI1'), findsNothing);

    // 4-language copy check
    for (final lang in ['id', 'en', 'th', 'vi']) {
      final c = SpeakingCopy(lang);
      expect(c.bkDriveTitle, isNotEmpty);
      expect(c.bkSaveFile, isNotEmpty);
      expect(c.bkMergeBtn, isNotEmpty);
      expect(c.bkUndoTitle, isNotEmpty);
    }

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });
}
