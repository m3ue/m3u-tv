import 'dart:async';

import 'package:m3u_tv/features/settings/sections/settings_status_row.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/app_version_service.dart';
import 'package:m3u_tv/services/mac_update_service.dart';
import 'package:m3u_tv/shared/apk_update_dialog.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// App version card
// ---------------------------------------------------------------------------

class AppVersionCard extends StatefulWidget {
  const AppVersionCard({super.key});

  @override
  State<AppVersionCard> createState() => _AppVersionCardState();
}

class _AppVersionCardState extends State<AppVersionCard> {
  final _service = AppVersionService();
  AppVersionCheck? _check;
  final _macUpdates = const MacUpdateService();
  ({String version, bool automatic})? _macInfo;
  String? _macError;

  @override
  void initState() {
    super.initState();
    unawaited(_runCheck());
  }

  Future<void> _runCheck() async {
    if (HostPlatform.isMacOS) {
      try {
        final info = await _macUpdates.info();
        if (mounted) {
          setState(() {
            _macInfo = info;
            _macError = null;
          });
        }
      } on Exception {
        if (mounted) {
          setState(() => _macError = 'Could not contact the updater');
        }
      }
      return;
    }
    final check = await _service.check();
    if (!mounted) return;
    setState(() => _check = check);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final check = _check;

    if (HostPlatform.isMacOS) {
      return Column(
        children: [
          SettingsStatusRow(
            label: l.settingsAppVersion,
            value: _macInfo?.version ?? l.unknown,
          ),
          SwitchListTile(
            title: Text(l.settingsAutomaticUpdates),
            subtitle: Text(_macError ?? l.settingsAutomaticUpdatesHint),
            value: _macInfo?.automatic ?? true,
            onChanged: _macInfo == null
                ? null
                : (enabled) async {
                    try {
                      await _macUpdates.setAutomatic(enabled);
                      await _runCheck();
                    } on Exception {
                      if (mounted) {
                        setState(
                          () => _macError = 'Could not change update settings',
                        );
                      }
                    }
                  },
          ),
          AppButton(
            icon: Icons.system_update,
            label: l.settingsCheckForUpdates,
            onPressed: () async {
              try {
                await _macUpdates.checkForUpdates();
              } on Exception {
                if (mounted) {
                  setState(() => _macError = 'Could not contact the updater');
                }
              }
            },
          ),
        ],
      );
    }

    final String statusValue;
    Color? statusColor;
    if (check == null) {
      statusValue = l.settingsAppVersionChecking;
    } else if (check.latestVersion == null || !check.updateAvailable) {
      statusValue = l.settingsAppUpToDate;
      statusColor = Colors.green;
    } else {
      statusValue = l.settingsAppUpdateAvailable(check.latestVersion!);
      statusColor = Colors.orange;
    }

    return Column(
      children: [
        SettingsStatusRow(
          label: l.settingsAppVersion,
          value: (check?.currentVersion.isNotEmpty ?? false)
              ? check!.currentVersion
              : l.unknown,
        ),
        const Divider(),
        SettingsStatusRow(
          label: l.settingsAppUpdateStatus,
          value: statusValue,
          valueColor: statusColor,
        ),
        if (check?.installableRelease case final release?) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              icon: Icons.system_update,
              label: l.appUpdateInstall,
              onPressed: () => showApkUpdateDialog(context, release),
            ),
          ),
        ],
      ],
    );
  }
}
