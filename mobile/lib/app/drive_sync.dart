/// Opt-in, zero-server Google Drive (`drive.appdata`) synchronization controller.
///
/// - Stores backups inside the user's hidden personal Google Drive appDataFolder (`huhulingo-sync.huhulingo`
///   plus 1 rolling previous copy `huhulingo-prev.huhulingo`).
/// - Always uses [applyRestore] with [RestoreMode.merge], so neither phone's study is overwritten; a Drive backup this
///   version cannot read, or cannot apply, is left as it is (nothing is uploaded over it).
/// - Smart, battery-friendly triggers: syncs quietly on startup/resume (if connected & >15 min elapsed)
///   and after study sessions / backgrounding when local data is dirty — zero background wake-locks.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'app.dart';
import 'backup.dart';
import 'native.dart';

class DriveSyncStatus {
  final bool available;
  final bool connected;
  final String email;
  final bool syncing;
  final int lastSyncMs;
  final bool pendingUpload;
  final String? errorCode; // null, 'no_gms', 'oauth_unconfigured', 'cancelled', 'offline', 'auth_needed', 'error'

  const DriveSyncStatus({
    this.available = false,
    this.connected = false,
    this.email = '',
    this.syncing = false,
    this.lastSyncMs = 0,
    this.pendingUpload = false,
    this.errorCode,
  });

  DriveSyncStatus copyWith({
    bool? available,
    bool? connected,
    String? email,
    bool? syncing,
    int? lastSyncMs,
    bool? pendingUpload,
    String? errorCode,
    bool clearError = false,
  }) => DriveSyncStatus(
    available: available ?? this.available,
    connected: connected ?? this.connected,
    email: email ?? this.email,
    syncing: syncing ?? this.syncing,
    lastSyncMs: lastSyncMs ?? this.lastSyncMs,
    pendingUpload: pendingUpload ?? this.pendingUpload,
    errorCode: clearError ? null : (errorCode ?? this.errorCode),
  );
}

class DriveSyncController extends ChangeNotifier {
  DriveSyncStatus _st = const DriveSyncStatus();
  DriveSyncStatus get state => _st;

  bool _inFlight = false;
  bool _dirty = false;
  int _gen = 0; // counts markDirty: a change while an upload runs is not covered by that upload
  Timer? _debounce;
  static const _minResumeIntervalMs = 15 * 60 * 1000; // 15 minutes

  /// tests: show a sync state without the native side
  @visibleForTesting
  void debugState(DriveSyncStatus s) => _emit(s);

  void _emit(DriveSyncStatus next) {
    _st = next;
    notifyListeners();
  }

  /// Probes Google Play Services availability and existing signed-in Google Drive session.
  Future<void> refreshStatus() async {
    final res = await Native.I.driveStatus();
    if (res == null) {
      _emit(_st.copyWith(available: false, connected: false, email: ''));
      return;
    }
    _emit(
      _st.copyWith(
        available: res['available'] == true,
        connected: res['connected'] == true,
        email: '${res['email'] ?? ''}',
        lastSyncMs: (res['lastSyncMs'] as num?)?.toInt() ?? _st.lastSyncMs,
        clearError: true,
      ),
    );
  }

  /// Connects the user's Google account with `drive.appdata` scope and performs an initial Smart-Merge sync.
  Future<bool> connect(App a) async {
    if (_inFlight) return false;
    _emit(_st.copyWith(syncing: true, clearError: true));
    final res = await Native.I.driveSignIn();
    if (res == null) {
      _emit(_st.copyWith(syncing: false, errorCode: 'no_gms'));
      return false;
    }
    final err = res['error'] as String?;
    if (res['ok'] != true) {
      _emit(
        _st.copyWith(
          syncing: false,
          connected: false,
          errorCode: err == 'cancelled' ? null : (err ?? 'error'),
          clearError: err == 'cancelled',
        ),
      );
      return false;
    }
    _emit(
      _st.copyWith(
        available: true,
        connected: true,
        email: '${res['email'] ?? ''}',
        syncing: false,
        clearError: true,
      ),
    );
    return syncNow(a, manual: true);
  }

  /// Disconnects Google Drive sync on this phone without deleting the cloud backup.
  Future<void> disconnect() async {
    _debounce?.cancel();
    _dirty = false;
    await Native.I.driveSignOut();
    _emit(
      DriveSyncStatus(
        available: _st.available,
        connected: false,
        email: '',
        syncing: false,
        lastSyncMs: 0,
        pendingUpload: false,
      ),
    );
  }

  /// Marks local progress dirty so the next debounced/background sync uploads cleanly.
  void markDirty(App a) {
    if (!_st.connected) return;
    _gen++;
    _dirty = true;
    if (!_st.pendingUpload) _emit(_st.copyWith(pendingUpload: true));
    _later(a);
  }

  void _later(App a) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 25), () {
      if (_dirty && _st.connected && !_inFlight) {
        unawaited(syncNow(a, manual: false));
      }
    });
  }

  /// Called on app startup/resume: pulls & merges quietly if connected and due (or if local changes are pending).
  Future<void> syncIfDue(App a, {bool onBackground = false}) async {
    if (!_st.connected || _inFlight) return;
    if (onBackground) {
      if (_dirty) await syncNow(a, manual: false);
      return;
    }
    final elapsed = a.nowMs() - _st.lastSyncMs;
    if (_dirty || _st.lastSyncMs == 0 || elapsed >= _minResumeIntervalMs) {
      await syncNow(a, manual: false);
    }
  }

  /// Performs a full 2-way Smart-Merge sync with Google Drive `appDataFolder`.
  Future<bool> syncNow(App a, {bool manual = false}) async {
    if (_inFlight || !_st.connected) return false;
    _inFlight = true;
    _debounce?.cancel();
    _emit(_st.copyWith(syncing: true, clearError: manual));
    try {
      // 1. Download existing cloud backup (if any)
      final dl = await Native.I.driveDownload();
      if (dl == null) {
        _emit(_st.copyWith(syncing: false, errorCode: 'error'));
        return false;
      }
      final dlErr = dl['error'] as String?;
      if (dlErr != null && dlErr.isNotEmpty) {
        _emit(
          _st.copyWith(
            syncing: false,
            pendingUpload: _dirty,
            errorCode: dlErr,
            connected: dlErr == 'auth_needed' ? false : _st.connected,
          ),
        );
        return false;
      }

      // 2. Smart-Merge the cloud snapshot into this phone. Always a merge: on an empty phone it gives the same as a
      // replace, and a learner with only grammar, BCT, HSKK or Stage 0 behind them keeps it. A backup this version
      // cannot read (a newer app's, or damaged), or one that could not be applied, is never replaced by this phone's.
      final rawBytes = dl['bytes'];
      if (rawBytes is Uint8List && rawBytes.isNotEmpty) {
        final cloud = await readBackupBytes(a, rawBytes);
        if (cloud == null) {
          _emit(_st.copyWith(syncing: false, pendingUpload: true, errorCode: 'cloud_unreadable'));
          return false;
        }
        final ok = await applyRestore(a, cloud, mode: RestoreMode.merge, saveUndo: manual && a.hasAnyProgress());
        if (!ok) {
          _emit(_st.copyWith(syncing: false, pendingUpload: true, errorCode: 'error'));
          return false;
        }
      }

      // 3. Upload merged snapshot (native side rotates previous copy to huhulingo-prev.huhulingo). What is noted here
      // is what the upload holds: progress made while it travels stays pending.
      final gen = _gen;
      final sig = a.driveSig();
      final mergedBytes = makeBackupBytes(a, includeLogs: true);
      final up = await Native.I.driveUpload(mergedBytes);
      if (up == null || up['ok'] != true) {
        final upErr = (up?['error'] as String?) ?? 'error';
        _emit(
          _st.copyWith(
            syncing: false,
            pendingUpload: true,
            errorCode: upErr,
            connected: upErr == 'auth_needed' ? false : _st.connected,
          ),
        );
        return false;
      }

      final now = (up['syncedAt'] as num?)?.toInt() ?? a.nowMs();
      a.driveSynced(sig);
      final again = _gen != gen || a.driveSig() != sig;
      _dirty = again;
      a.bkNoted();
      _emit(
        _st.copyWith(
          syncing: false,
          lastSyncMs: now,
          pendingUpload: again,
          clearError: true,
        ),
      );
      if (again) _later(a);
      return true;
    } catch (_) {
      _emit(_st.copyWith(syncing: false, errorCode: 'error'));
      return false;
    } finally {
      _inFlight = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
