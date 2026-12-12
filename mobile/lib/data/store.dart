/// The progress store. Same keys and values as the earlier version (up to 1.17): JSON text under the old key names,
/// which must never be renamed (a backup code, the Android backup and the move from v1.x all rely on them).
///
/// Everything is kept in memory; file writes are coalesced and dispatched off the main UI isolate via a background
/// isolate (tmp + rename atomically) so answers never stall animations with synchronous fsync(). When the app goes
/// to the background ([flushSync]), everything waiting is written immediately.
///
/// Schema versions (xc_schema), as in store.js:
///   1  up to v1.7   mm_stats {id: [right, wrong] or [right, wrong, level]}, hsk16_known, mm_lang, hsk16_ui, hsk16_theme
///   2  v1.8–v1.11   + xc_mem, xc_log, xc_logA, xc_goal, xc_w, xc_fit, xc_onb, xc_lvl, xc_rem, xc_tests, xc_rest,
///                   xc_game, xc_amb, xc_note
///   3  v1.12        everything in IndexedDB; new: xc_days, xc_bk (later versions only added keys)
/// Migrations run in order, once, on the data in memory, and never delete a key.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../engine/js.dart';

abstract class KvBackend {
  Map<String, String> loadAll();
  void write(Map<String, String?> changes);
  Future<void> writeAsync(Map<String, String?> changes) async => write(changes);
  bool get prefersAsync => false;
}

/// in memory only (tests)
class MemoryBackend implements KvBackend {
  final Map<String, String> box;
  MemoryBackend([Map<String, String>? init]) : box = init ?? {};
  @override
  Map<String, String> loadAll() => Map.of(box);
  @override
  void write(Map<String, String?> changes) {
    changes.forEach((k, v) => v == null ? box.remove(k) : box[k] = v);
  }

  @override
  Future<void> writeAsync(Map<String, String?> changes) async => write(changes);
  @override
  bool get prefersAsync => false;
}

final _keyOk = RegExp(r'^[A-Za-z0-9_.-]+$');

void _writeBatchSync(String dirPath, Map<String, String?> changes) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  changes.forEach((k, v) {
    if (!_keyOk.hasMatch(k)) return;
    final f = File('$dirPath/$k.json');
    if (v == null) {
      if (f.existsSync()) f.deleteSync();
      return;
    }
    final tmp = File('$dirPath/$k.json.tmp');
    tmp.writeAsStringSync(v, flush: true);
    tmp.renameSync(f.path);
  });
}

/// one file per key: `<dir>/<key>.json` (keys are plain names like xc_mem)
class FileBackend implements KvBackend {
  final Directory dir;
  FileBackend(this.dir);

  @override
  bool get prefersAsync => true;

  @override
  Map<String, String> loadAll() {
    final out = <String, String>{};
    if (!dir.existsSync()) dir.createSync(recursive: true);
    for (final f in dir.listSync()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      final name = f.uri.pathSegments.last;
      final k = name.substring(0, name.length - 5);
      try {
        out[k] = f.readAsStringSync();
      } catch (_) {}
    }
    return out;
  }

  @override
  void write(Map<String, String?> changes) => _writeBatchSync(dir.path, changes);

  @override
  Future<void> writeAsync(Map<String, String?> changes) {
    final path = dir.path;
    final copy = Map<String, String?>.of(changes);
    return Isolate.run(() => _writeBatchSync(path, copy));
  }
}

class Store {
  static const schema = 3;
  final KvBackend backend;
  final Map<String, String> _mem = {};
  final Set<String> _dirty = {};
  Timer? _flushTimer;
  bool _writing = false;
  bool _queued = false;
  int from = schema;
  String mode = 'file';
  int _fails = 0;

  /// Optional callback invoked when disk persistence fails repeatedly so UI can alert the learner.
  void Function()? onPersistError;

  /// bumped by every write: what the screens computed from the data stays valid while it is unchanged
  int ver = 0;

  /// bumped only on learning-progress keys (excludes ephemeral UI/note writes)
  int progressVer = 0;

  static const _uiOnlyKeys = {'hsk16_ui', 'hsk16_theme', 'xc_note', 'xc_fx', 'xc_fxd', 'xc_bk', 'xc_onb', 'mm_lang'};

  Store(this.backend);

  /// load everything; [preloaded] avoids reading the disk twice during boot.
  void open({Map<String, String>? legacy, bool adopt = false, Map<String, String>? preloaded}) {
    Map<String, String> saved;
    if (preloaded != null) {
      saved = preloaded;
    } else {
      try {
        saved = backend.loadAll();
      } catch (_) {
        saved = {};
        mode = 'memory';
      }
    }
    _mem.addAll(saved);
    if (legacy == null || legacy.isEmpty) return;
    if (saved.containsKey('xc_schema') && !adopt) return;
    if (adopt) {
      _dirty.addAll(_mem.keys);
      _mem.clear();
    }
    legacy.forEach((k, v) {
      _mem[k] = v;
      _dirty.add(k);
    });
  }

  Object? _j(String k) => jsonOrNull(_mem[k]);

  int version() {
    final v = _j('xc_schema');
    final n = v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
    if (n != 0) return n;
    if (_mem.keys.any((k) => k.startsWith('xc_'))) return 2;
    if (_mem.containsKey('mm_stats') || _mem.containsKey('hsk16_known')) return 1;
    return schema;
  }

  void _m1(Set<String> ids) {
    var st = _j('mm_stats');
    if (st is! Map) {
      st = <String, dynamic>{};
      final known = _j('hsk16_known');
      if (known is List) {
        for (final id in known) {
          if (id is String && ids.contains(id)) st[id] = [1, 0];
        }
      }
    }
    final out = <String, dynamic>{};
    st.forEach((k, e) {
      if (e is! List) return;
      final l = List<dynamic>.of(e);
      if (l.length < 3) {
        while (l.length < 2) {
          l.add(null);
        }
        l.add(cli(i32(l[0]) - i32(l[1]), 0, 20));
      }
      out['$k'] = l;
    });
    put('mm_stats', jsJson(out));
  }

  void migrate(Set<String> ids) {
    from = version();
    for (var v = from; v < schema; v++) {
      if (v == 1) _m1(ids);
    }
    if (_j('xc_schema') != schema) put('xc_schema', '$schema');
    flush();
  }

  void put(String k, String? v) {
    if (v == null ? !_mem.containsKey(k) : _mem[k] == v) return;
    ver++;
    if (!_uiOnlyKeys.contains(k)) progressVer++;
    if (v == null) {
      _mem.remove(k);
    } else {
      _mem[k] = v;
    }
    _dirty.add(k);
    _scheduleFlush();
  }

  void _scheduleFlush() {
    if (backend.prefersAsync) {
      if (_flushTimer != null || _writing) return;
      // Coalesce burst writes (xc_log + mm_stats + xc_mem) into a single background isolate batch.
      _flushTimer = Timer(const Duration(milliseconds: 450), _flushAsync);
    } else if (!_queued) {
      _queued = true;
      scheduleMicrotask(() => Timer.run(flush));
    }
  }

  Future<void> _flushAsync() async {
    _flushTimer = null;
    if (_writing || _dirty.isEmpty || mode == 'memory') return;
    _writing = true;
    final ch = {for (final k in _dirty) k: _mem[k]};
    _dirty.clear();
    try {
      await backend.writeAsync(ch);
      _fails = 0;
    } catch (_) {
      _dirty.addAll(ch.keys);
      if (++_fails >= 3) {
        mode = 'memory';
        onPersistError?.call();
      } else {
        _flushTimer = Timer(const Duration(milliseconds: 1500), _flushAsync);
      }
    } finally {
      _writing = false;
      if (_dirty.isNotEmpty && mode != 'memory' && _flushTimer == null) {
        _scheduleFlush();
      }
    }
  }

  /// Immediate synchronous flush (used on lifecycle pause/background, migration, and tests).
  void flush() {
    _flushTimer?.cancel();
    _flushTimer = null;
    _queued = false;
    if (_dirty.isEmpty || mode == 'memory') return;
    final ch = {for (final k in _dirty) k: _mem[k]};
    _dirty.clear();
    try {
      backend.write(ch);
      _fails = 0;
    } catch (_) {
      _dirty.addAll(ch.keys);
      if (++_fails >= 3) {
        mode = 'memory';
        onPersistError?.call();
        return;
      }
      Timer(const Duration(milliseconds: 1500), flush);
    }
  }

  String? raw(String k) => _mem[k];
  Iterable<String> get keys => _mem.keys;
  Map<String, Object> info() => {'mode': mode, 'from': from, 'schema': schema, 'keys': _mem.length};

  /// v2.0.7: big progress values decoded in the background during boot ([predecode]); each is handed out once, by
  /// the first [get] of its key, and only while the stored text is still the one that was decoded
  final Map<String, (String, Object?)> _pre = {};

  /// Decodes the values of [keys] on a background isolate, so the first [get] of each (the engine's start) does not
  /// parse them on the screen's thread. Values that fail to parse are left to [get], which treats them as before.
  Future<void> predecode(Iterable<String> keys) async {
    final raw = <String, String>{
      for (final k in keys)
        if (_mem[k] case final v? when v.length > 4096) k: v,
    };
    if (raw.isEmpty) return;
    try {
      final out = await Isolate.run(() {
        final m = <String, Object?>{};
        raw.forEach((k, v) {
          try {
            m[k] = jsonOrNullStrict(v);
          } on FormatException {
            // left to get(), which falls back the same way it always did
          }
        });
        return m;
      });
      out.forEach((k, v) {
        final r = raw[k];
        if (r != null && identical(_mem[k], r)) _pre[k] = (r, v);
      });
    } catch (_) {
      // no isolate (tests on some hosts): get() decodes as before
    }
  }

  Object? get(String k, [Object? fallback]) {
    final v = _mem[k];
    if (v == null) return fallback;
    final pre = _pre.remove(k);
    if (pre != null && identical(pre.$1, v)) return pre.$2;
    try {
      return jsonOrNullStrict(v);
    } on FormatException {
      return fallback;
    }
  }

  void set(String k, Object? v) => put(k, jsJson(v));

  void remove(String k) => put(k, null);
}

Object? jsonOrNullStrict(String s) {
  final v = jsonOrNull(s);
  if (v == null && s.trim() != 'null') throw const FormatException();
  return v;
}
