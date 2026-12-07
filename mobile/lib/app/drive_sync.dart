/// Opt-in, zero-server Google Drive (`drive.appdata`) synchronization controller.
///
/// - Stores backups inside the user's hidden personal Google Drive appDataFolder (`huhulingo-sync.huhulingo`
///   plus 1 rolling previous copy `huhulingo-prev.huhulingo`).
/// - Uses [applyRestore] with [RestoreMode.merge] when merging cross-device progress so neither phone's
///   study session is overwritten.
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
    _dirty = true;
    if (!_st.pendingUpload) _emit(_st.copyWith(pendingUpload: true));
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

      // 2. Smart-Merge cloud snapshot into local state (or clean replace if phone is brand-new)
      final rawBytes = dl['bytes'];
      if (rawBytes is Uint8List && rawBytes.isNotEmpty) {
        final cloud = await readBackupBytes(a, rawBytes);
        if (cloud != null) {
          final mode = a.isNewbie() ? RestoreMode.replace : RestoreMode.merge;
          await applyRestore(a, cloud, mode: mode, saveUndo: manual && !a.isNewbie());
        }
      }

      // 3. Upload merged snapshot (native side rotates previous copy to huhulingo-prev.huhulingo)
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
      _dirty = false;
      a.bkNoted();
      _emit(
        _st.copyWith(
          syncing: false,
          lastSyncMs: now,
          pendingUpload: false,
          clearError: true,
        ),
      );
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
