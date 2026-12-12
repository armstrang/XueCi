/// Modern flexible backup & Google Drive sync sheet:
/// 1. Opt-in Google Drive Sync (`drive.appdata`, free, private, automatic cross-device Smart Merge).
/// 2. `.huhulingo` File Backup & Restore (Save via SAF, Share document via FileProvider, Restore from file —
///    also automatically reads legacy `.txt` files containing `XUECI1:`/`XUECI0:` codes with zero text-wall UI).
/// 3. Restore Preview with choice of **Merge Progress (Recommended)** or **Full Replace**, plus 1-tap Pre-Restore Undo.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app/app.dart';
import '../app/backup.dart';
import '../app/native.dart';
import '../app/speaking_i18n.dart';
import 'glass.dart';
import 'icons.dart';
import 'settings.dart' show bkDate, bkLastLine;
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

void openBackup(BuildContext context) {
  openSheet(context, name: 'backup', (c) => const _Backup());
}

// ---------------------------------------------------------------- the cloud (Home's capsule, Settings' first row)

/// the cloud for the current state: syncing = arrow, synced to Drive = check, else plain
Ic bkCloudIc() {
  final ds = app.driveSync.state;
  if (ds.syncing) return I.cloudUp;
  return ds.connected && ds.lastSyncMs > 0 && !ds.pendingUpload ? I.cloudOk : I.cloud;
}

/// what TalkBack reads for the cloud button: `Backup, state`
String bkCloudLabel() {
  final ds = app.driveSync.state;
  final c = SpeakingCopy(app.lang);
  final st = ds.syncing
      ? c.bkDriveSyncing
      : ds.connected && ds.pendingUpload
      ? c.bkDrivePending
      : ds.connected && ds.lastSyncMs > 0
      ? c.bkDriveSynced
      : app.bkDue()
      ? c.bkDueAria
      : '';
  return st.isEmpty ? app.t.bkBtn : '${app.t.bkBtn}, $st';
}

/// Settings' row under the cloud: the Drive state while connected, else the last file backup
String bkCloudSub() {
  final ds = app.driveSync.state;
  final c = SpeakingCopy(app.lang);
  if (!ds.connected) return bkLastLine();
  if (ds.syncing) return c.bkDriveSyncing;
  if (ds.pendingUpload) return c.bkDrivePending;
  if (ds.lastSyncMs <= 0) return ds.email;
  final min = ((app.nowMs() - ds.lastSyncMs) / 60000).floor();
  final ago = c.bkAgo(min < 0 ? 0 : min, bkDate(ds.lastSyncMs));
  return ds.email.isEmpty ? ago : '$ago · ${ds.email}';
}

/// the cloud icon with the quiet yellow dot when a backup is due
class BkCloud extends StatelessWidget {
  final double size;
  final Color color;
  const BkCloud({super.key, this.size = 21, required this.color});
  @override
  Widget build(BuildContext context) {
    final p = Th.pal(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon2(bkCloudIc(), size: size, color: color),
        if (app.bkDue())
          Positioned(
            top: -1,
            right: -3,
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: p.sYellow, shape: BoxShape.circle),
            ),
          ),
      ],
    );
  }
}

/// Opens the Backup sheet directly on the Restore Preview for an incoming `.huhulingo` file (e.g. "Open with Huhu Chinese").
void openBackupWithBytes(BuildContext context, Uint8List bytes) {
  openSheet(context, name: 'backup', (c) => _Backup(initialBytes: bytes));
}

class _Backup extends StatefulWidget {
  final Uint8List? initialBytes;
  const _Backup({this.initialBytes});
  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  Restore? _pending;
  String _msg = '';
  bool _bad = false;
  bool _busy = false;
  int? _undoAt;

  @override
  void initState() {
    super.initState();
    app.driveSync.addListener(_onDrive);
    if (!App.underTest) {
      app.driveSync.refreshStatus();
    }
    _refreshUndo();
    if (widget.initialBytes != null) {
      _inspectBytes(widget.initialBytes!);
    }
  }

  @override
  void dispose() {
    app.driveSync.removeListener(_onDrive);
    super.dispose();
  }

  void _onDrive() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshUndo() async {
    final at = await undoSnapshotAt();
    if (mounted) setState(() => _undoAt = at);
  }

  void _say(String m, [bool bad = false]) {
    if (!mounted) return;
    setState(() {
      _msg = m;
      _bad = bad;
    });
  }

  Future<void> _inspectBytes(Uint8List bytes) async {
    final c = SpeakingCopy(app.lang);
    setState(() {
      _busy = true;
      _msg = '';
      _bad = false;
    });
    final parsed = await readBackupBytes(app, bytes);
    if (!mounted) return;
    setState(() => _busy = false);
    if (parsed == null) {
      _say(c.bkBadFile, true);
      return;
    }
    setState(() {
      _pending = parsed;
      _msg = '';
      _bad = false;
    });
  }

  Future<void> _saveFile() async {
    if (_busy) return;
    final c = SpeakingCopy(app.lang);
    setState(() => _busy = true);
    final bytes = makeBackupBytes(app, includeLogs: true);
    final name = backupFilename(app.nowMs());
    final ok = await Native.I.saveBackupFile(name, bytes);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      app.bkNoted();
      app.toast(c.bkSavedOk);
      _say(c.bkSavedOk, false);
    } else {
      _say(c.bkSaveFail, true);
    }
  }

  Future<void> _shareFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    final bytes = makeBackupBytes(app, includeLogs: true);
    final name = backupFilename(app.nowMs());
    final subject = app.t.bkShareText(bkDate(app.nowMs()));
    final ok = await Native.I.shareBackupFile(name, bytes, subject);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) app.bkNoted();
  }

  Future<void> _pickFile() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _msg = '';
      _bad = false;
    });
    final bytes = await Native.I.pickBackupFile();
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      setState(() => _busy = false);
      return;
    }
    await _inspectBytes(bytes);
  }

  Future<void> _apply(RestoreMode mode) async {
    final b = _pending;
    if (b == null || _busy) return;
    final c = SpeakingCopy(app.lang);
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await applyRestore(app, b, mode: mode, saveUndo: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      nav.pop();
      final done = mode == RestoreMode.merge ? c.bkMergedOk : app.t.bkDone;
      // v2.0.8: a failed Undo copy is said, not swallowed
      if (undoNotSaved) {
        app.toast('$done${done.endsWith('.') ? '' : '.'} ${c.bkUndoNotSaved}', 6000);
      } else {
        app.toast(done);
      }
    }
  }

  Future<void> _undo() async {
    if (_busy) return;
    final c = SpeakingCopy(app.lang);
    setState(() => _busy = true);
    final ok = await restoreUndoSnapshot(app);
    if (!mounted) return;
    setState(() => _busy = false);
    await _refreshUndo();
    if (ok) app.toast(c.bkUndoDone);
  }

  Future<void> _driveConnect() async {
    final c = SpeakingCopy(app.lang);
    final ok = await app.driveSync.connect(app);
    if (!mounted) return;
    if (ok) {
      app.toast(c.bkDriveSynced);
      await _refreshUndo();
    }
  }

  Future<void> _driveSyncNow() async {
    final c = SpeakingCopy(app.lang);
    final ok = await app.driveSync.syncNow(app, manual: true);
    if (!mounted) return;
    if (ok) {
      app.toast(c.bkDriveSynced);
      await _refreshUndo();
    }
  }

  Future<void> _driveDisconnect() async {
    final c = SpeakingCopy(app.lang);
    await app.driveSync.disconnect();
    if (!mounted) return;
    app.toast(c.bkDriveDisconnected);
  }

  @override
  Widget build(BuildContext context) {
    final th = Th.of(context);
    final p = th.p;
    final t = app.t;
    final c = SpeakingCopy(app.lang);
    final detailColor = p.dark ? p.fg : p.soft;
    final pending = _pending;

    if (pending != null) {
      return _buildPreview(context, th, p, t, c, detailColor, pending);
    }

    final ds = app.driveSync.state;
    final due = app.bkDue();

    Widget actionRow(Ic ic, String label, String sub, VoidCallback onTap) => Press(
      onTap: _busy ? null : onTap,
      scale: .98,
      label: '$label, $sub',
      child: Glass(
        solid: true,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: th.acc.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
              child: Icon2(ic, size: 20, color: th.acc),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: F.s(15, w: FontWeight.w800, c: p.fg)),
                  Text(sub, style: F.s(12.5, c: detailColor, h: 1.35)),
                ],
              ),
            ),
            Icon2(I.chevRight, size: 15, color: p.mute),
          ],
        ),
      ),
    );

    return SheetBody(
      titleW: Text(
        t.bkT,
        style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.2, ls: -.2),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(c.bkIntro, style: F.s(13.5, c: detailColor, h: 1.45)),
        ),

        // 1. Google Drive Sync Card (Opt-in, 100% Free)
        Glass(
          solid: true,
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (ds.connected ? p.sGreen : th.acc).withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon2(I.sync, size: 20, color: ds.connected ? p.sGreen : th.acc),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.bkDriveTitle, style: F.s(15.5, w: FontWeight.w800, c: p.fg)),
                        if (ds.connected && ds.email.isNotEmpty)
                          Text(ds.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: F.s(12.5, w: FontWeight.w600, c: detailColor)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!ds.connected) ...[
                Text(c.bkDriveSub, style: F.s(12.5, c: detailColor, h: 1.4)),
                if (ds.errorCode != null) ...[
                  const SizedBox(height: 8),
                  Text(c.bkDriveErr(ds.errorCode!), style: F.s(12.5, c: p.bad, h: 1.4)),
                ],
                const SizedBox(height: 10),
                MainBtn(
                  ds.syncing ? c.bkDriveSyncing : c.bkDriveConnect,
                  wide: true,
                  radius: 14,
                  onTap: ds.syncing ? null : _driveConnect,
                ),
              ] else ...[
                Row(
                  children: [
                    Dot(ds.syncing || ds.pendingUpload ? p.sYellow : p.sGreen, size: 8),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        ds.syncing
                            ? c.bkDriveSyncing
                            : ds.pendingUpload
                            ? c.bkDrivePending
                            : ds.lastSyncMs > 0
                            ? '${c.bkDriveSynced} · ${bkDate(ds.lastSyncMs)}'
                            : c.bkDriveSynced,
                        style: F.s(12.5, w: FontWeight.w600, c: detailColor, h: 1.35),
                      ),
                    ),
                  ],
                ),
                if (ds.errorCode != null) ...[
                  const SizedBox(height: 6),
                  Text(c.bkDriveErr(ds.errorCode!), style: F.s(12.5, c: p.bad, h: 1.4)),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    GhostBtn(
                      ds.syncing ? c.bkDriveSyncing : c.bkDriveSyncNow,
                      pri: true,
                      onTap: ds.syncing ? null : _driveSyncNow,
                    ),
                    GhostBtn(c.bkDriveDisconnect, onTap: ds.syncing ? null : _driveDisconnect),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(c.bkFileSection.toUpperCase(), style: F.s(11.5, w: FontWeight.w800, c: detailColor, ls: .9)),
        ),

        // 2. Local .huhulingo File Actions (Save / Share / Restore)
        actionRow(I.upload, c.bkSaveFile, c.bkSaveFileSub, _saveFile),
        const SizedBox(height: 8),
        if (Native.I.isAndroid) ...[
          actionRow(I.share, c.bkShareFile, c.bkShareFileSub, _shareFile),
          const SizedBox(height: 8),
        ],
        actionRow(I.download, c.bkRestoreFile, c.bkRestoreFileSub, _pickFile),

        if (_msg.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_msg, style: F.s(13, c: _bad ? p.bad : detailColor, h: 1.4)),
            ),
          ),

        // 3. One-tap Pre-Restore Undo Snapshot Card (visible when available)
        if (_undoAt != null) ...[
          const SizedBox(height: 12),
          actionRow(I.replay, c.bkUndoTitle, c.bkUndoSub(bkDate(_undoAt!)), _undo),
        ],

        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
          child: Row(
            children: [
              if (due) ...[Dot(p.sYellow, size: 7), const SizedBox(width: 7)],
              Expanded(
                child: Text(
                  bkLastLine(),
                  style: F.s(12.5, w: due ? FontWeight.w700 : FontWeight.w400, c: detailColor, h: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreview(
    BuildContext context,
    Th th,
    Pal p,
    dynamic t,
    SpeakingCopy c,
    Color detailColor,
    Restore b,
  ) {
    final realmName = b.realm >= 0 && b.realm < app.rn.length ? app.rn[b.realm] : app.rn.first;
    final words = app.fmt(app.practisedN(b.stats));
    final logs = app.fmt(b.logCount);
    final curWords = app.fmt(app.practisedN());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) setState(() => _pending = null);
      },
      child: SheetBody(
        titleW: Text(
          c.bkPreviewTitle,
          style: F.s(24, family: F.news, w: FontWeight.w500, c: p.fg, h: 1.2, ls: -.2),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(c.bkPreviewLead, style: F.s(13.5, c: detailColor, h: 1.45)),
          ),
          Glass(
            solid: true,
            radius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(realmName, style: F.s(18, w: FontWeight.w800, c: p.fg, family: F.hz)),
                const SizedBox(height: 4),
                Text(c.bkPreviewMeta(words, logs, bkDate(b.at)), style: F.s(13.5, w: FontWeight.w600, c: p.fg, h: 1.4)),
                const SizedBox(height: 6),
                Text(c.bkCurrentMeta(curWords), style: F.s(12.5, c: detailColor, h: 1.35)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          MainBtn(
            c.bkMergeBtn,
            wide: true,
            radius: 16,
            onTap: _busy ? null : () => _apply(RestoreMode.merge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 5, 4, 12),
            child: Text(c.bkMergeSub, style: F.s(12, c: detailColor, h: 1.35)),
          ),
          MainBtn(
            c.bkReplaceBtn,
            wide: true,
            radius: 16,
            color: p.bad,
            onTap: _busy ? null : () => _apply(RestoreMode.replace),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 5, 4, 12),
            child: Text(c.bkReplaceSub, style: F.s(12, c: detailColor, h: 1.35)),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: GhostBtn(t.cancel, onTap: _busy ? null : () => setState(() => _pending = null)),
          ),
        ],
      ),
    );
  }
}
