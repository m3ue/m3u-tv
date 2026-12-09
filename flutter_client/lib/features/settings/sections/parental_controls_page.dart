import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:m3u_tv/features/settings/settings_ui.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart'
    show kCatalogKindLive, kCatalogKindSeries, kCatalogKindVod;
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/parental_controls.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/app_switch.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// What Settings > Parental controls reads and changes.
class ParentalControlsManagement {
  const ParentalControlsManagement({
    required this.controls,
    required this.source,
    required this.categoriesOf,
  });

  final ParentalControls controls;

  /// The shown playlist's source, which its locks are kept under.
  final String Function() source;

  /// Every category of a catalog kind in the shown playlist, locked ones
  /// included.
  final List<Category> Function(String kind) categoriesOf;
}

/// Opens Settings > Parental controls, asking for the PIN first while they
/// are on. Entering it doesn't show locked content by itself.
Future<void> openParentalControlsPage(
  BuildContext context, {
  required ParentalControlsManagement management,
  bool Function()? onBack,
}) async {
  final controls = management.controls;
  String? pin;
  if (controls.enabled && controls.hasPin) {
    final l = AppLocalizations.of(context);
    pin = await showParentalPinDialog(
      context,
      title: l.settingsParentalPinEnter,
      verifying: controls,
    );
    if (pin == null || !context.mounted) return;
  }
  await pushSettingsSubpage<void>(
    context,
    title: (context) => AppLocalizations.of(context).settingsParentalControls,
    onBack: onBack,
    builder: (_) => ParentalControlsPage(
      management: management,
      pin: pin,
      onHandleTopLevelBack: onBack,
    ),
  );
}

/// Asks for a PIN of [ParentalControls.minPinLength] to
/// [ParentalControls.maxPinLength] digits. With [verifying], only its PIN is
/// accepted, and wrong ones count towards its lockout
/// ([ParentalControls.attemptPin]). Otherwise a PIN [isAccepted] rejects keeps
/// the dialog open with [rejectedMessage]. Returns the PIN, or null when
/// cancelled.
Future<String?> showParentalPinDialog(
  BuildContext context, {
  required String title,
  ParentalControls? verifying,
  bool Function(String pin)? isAccepted,
  String? rejectedMessage,
}) => showAppDialog<String>(
  context: context,
  builder: (_) => _ParentalPinDialog(
    title: title,
    verifying: verifying,
    isAccepted: isAccepted,
    rejectedMessage: rejectedMessage,
  ),
);

/// Asks for a new PIN, then for it again. Returns it, or null when cancelled.
Future<String?> chooseParentalPin(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final pin = await showParentalPinDialog(
    context,
    title: l.settingsParentalPinChoose,
  );
  if (pin == null || !context.mounted) return null;
  return showParentalPinDialog(
    context,
    title: l.settingsParentalPinRepeat,
    isAccepted: (repeated) => repeated == pin,
    rejectedMessage: l.settingsParentalPinMismatch,
  );
}

class ParentalControlsPage extends StatefulWidget {
  const ParentalControlsPage({
    super.key,
    required this.management,
    this.pin,
    this.onHandleTopLevelBack,
  });

  final ParentalControlsManagement management;

  /// The PIN entered to open the page, when parental controls were on.
  final String? pin;
  final bool Function()? onHandleTopLevelBack;

  @override
  State<ParentalControlsPage> createState() => _ParentalControlsPageState();
}

class _ParentalControlsPageState extends State<ParentalControlsPage> {
  late String? _pin = widget.pin;

  ParentalControls get _controls => widget.management.controls;

  Future<bool> _choosePin() async {
    final pin = await chooseParentalPin(context);
    if (pin == null || !mounted) return false;
    await _controls.setPin(pin);
    _pin = pin;
    return true;
  }

  Future<void> _setEnabled(bool enabled) async {
    if (enabled && !_controls.hasPin && !await _choosePin()) return;
    await _controls.setEnabled(enabled: enabled);
  }

  Future<void> _setShowLocked(bool show) async {
    if (!show) {
      _controls.lock();
      return;
    }
    var pin = _pin;
    if (pin == null) {
      final l = AppLocalizations.of(context);
      pin = await showParentalPinDialog(
        context,
        title: l.settingsParentalPinEnter,
        verifying: _controls,
      );
      if (pin == null) return;
      _pin = pin;
    }
    _controls.unlock(pin);
  }

  void _openKind(String kind, String title) {
    unawaited(
      pushSettingsSubpageFullHeight<void>(
        context,
        title: (_) => title,
        onBack: widget.onHandleTopLevelBack,
        padBody: false,
        builder: (_) => ParentalCategoriesPage(
          management: widget.management,
          kind: kind,
        ),
      ),
    );
  }

  int _lockedCount(String kind) => _controls
      .lockedCategoryIds(
        source: widget.management.source(),
        kind: kind,
        categories: widget.management.categoriesOf(kind),
      )
      .length;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final kinds = [
      (kCatalogKindLive, l.navLiveTv, Icons.live_tv_outlined),
      (kCatalogKindVod, l.navVod, Icons.movie_outlined),
      (kCatalogKindSeries, l.navSeries, Icons.video_library_outlined),
    ];
    return ListenableBuilder(
      listenable: _controls,
      builder: (context, _) {
        final controls = _controls;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsGroup(
              children: [
                SettingsSwitchRow(
                  title: l.settingsParentalControlsEnabled,
                  subtitle: l.settingsParentalControlsEnabledHint,
                  icon: Icons.lock_outline,
                  value: controls.enabled,
                  onChanged: (enabled) => unawaited(_setEnabled(enabled)),
                ),
                if (controls.hasPin)
                  SettingsRow(
                    title: l.settingsParentalControlsChangePin,
                    icon: Icons.tag,
                    trailing: const SettingsChevron(),
                    onTap: () => unawaited(_choosePin()),
                  ),
                if (controls.enabled)
                  SettingsSwitchRow(
                    title: l.settingsParentalControlsShowLocked,
                    subtitle: l.settingsParentalControlsShowLockedHint,
                    icon: Icons.visibility_off_outlined,
                    value: controls.isUnlocked,
                    onChanged: (show) => unawaited(_setShowLocked(show)),
                  ),
              ],
            ),
            SettingsSectionHeader(l.settingsParentalControlsLockedCategories),
            SettingsGroup(
              children: [
                SettingsSwitchRow(
                  title: l.settingsParentalControlsAutoLockAdult,
                  subtitle: l.settingsParentalControlsAutoLockAdultHint,
                  icon: Icons.shield_outlined,
                  value: controls.lockAdultCategories,
                  onChanged: (enabled) => unawaited(
                    controls.setLockAdultCategories(enabled: enabled),
                  ),
                ),
                for (final (kind, title, icon) in kinds)
                  SettingsRow(
                    title: title,
                    subtitle: l.settingsParentalControlsLockedCount(
                      _lockedCount(kind),
                    ),
                    icon: icon,
                    trailing: const SettingsChevron(),
                    onTap: () => _openKind(kind, title),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// One catalog kind's categories, each with a switch that locks it. Ones
/// locked as adult content show as locked without a switch to change.
class ParentalCategoriesPage extends StatelessWidget {
  const ParentalCategoriesPage({
    super.key,
    required this.management,
    required this.kind,
  });

  final ParentalControlsManagement management;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final controls = management.controls;
    return ListenableBuilder(
      listenable: controls,
      builder: (context, _) {
        final categories = management.categoriesOf(kind);
        if (categories.isEmpty) {
          return Padding(
            padding: settingsPagePadding(context),
            child: Text(
              l.settingsParentalControlsNoCategories,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          );
        }
        final source = management.source();
        // Built row by row as they scroll into view: a playlist can have
        // hundreds of categories.
        return SettingsGroupListView(
          itemCount: categories.length,
          itemBuilder: (context, i) {
            final category = categories[i];
            if (controls.isAutoLocked(category)) {
              return SettingsRow(
                title: category.name,
                subtitle: l.settingsParentalControlsAutoLocked,
                trailing: const AppSwitch(value: true, onChanged: null),
              );
            }
            return SettingsSwitchRow(
              title: category.name,
              value: controls.isManuallyLocked(
                source: source,
                kind: kind,
                categoryId: category.id,
              ),
              onChanged: (locked) => unawaited(
                controls.setCategoryLocked(
                  source: source,
                  kind: kind,
                  categoryId: category.id,
                  locked: locked,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ParentalPinDialog extends StatefulWidget {
  const _ParentalPinDialog({
    required this.title,
    this.verifying,
    this.isAccepted,
    this.rejectedMessage,
  });

  final String title;
  final ParentalControls? verifying;
  final bool Function(String pin)? isAccepted;
  final String? rejectedMessage;

  @override
  State<_ParentalPinDialog> createState() => _ParentalPinDialogState();
}

class _ParentalPinDialogState extends State<_ParentalPinDialog> {
  final _controller = TextEditingController();
  final _submitFocusNode = FocusNode(debugLabel: 'parentalPinSubmit');
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    _submitFocusNode.dispose();
    super.dispose();
  }

  String _lockedOutMessage(AppLocalizations l, Duration remaining) =>
      l.settingsParentalPinLockedOut(
        (remaining.inMilliseconds / Duration.millisecondsPerMinute).ceil(),
      );

  Future<void> _submit() async {
    if (_checking) return;
    final l = AppLocalizations.of(context);
    final pin = _controller.text;
    final verifying = widget.verifying;
    if (verifying != null && verifying.lockoutRemaining > Duration.zero) {
      _controller.clear();
      setState(
        () => _error = _lockedOutMessage(l, verifying.lockoutRemaining),
      );
      return;
    }
    if (!ParentalControls.isValidPin(pin)) {
      setState(() => _error = l.settingsParentalPinHint);
      return;
    }
    if (verifying != null) {
      _checking = true;
      final attempt = await verifying.attemptPin(pin);
      _checking = false;
      if (!mounted) return;
      if (attempt != ParentalPinAttempt.accepted) {
        _controller.clear();
        setState(
          () => _error = attempt == ParentalPinAttempt.lockedOut
              ? _lockedOutMessage(l, verifying.lockoutRemaining)
              : l.settingsParentalPinWrong,
        );
        return;
      }
    } else if (!(widget.isAccepted?.call(pin) ?? true)) {
      _controller.clear();
      setState(() => _error = widget.rejectedMessage);
      return;
    }
    Navigator.of(context).pop(pin);
  }

  /// A single-line field keeps Left/Right for its cursor but never claims
  /// Down, so Down is the remote's way from the field to the buttons. Sent
  /// to Submit directly rather than left to spatial traversal, which could
  /// land on either button depending on the dialog's width.
  KeyEventResult _onFieldKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _submitFocusNode.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scale = FontSizeScope.scaleOf(context);
    return Dialog(
      child: SizedBox(
        width: 420 * scale,
        child: DpadRegion(
          memoryKey: 'parental-pin-dialog',
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: _onFieldKey,
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(
                        ParentalControls.maxPinLength,
                      ),
                    ],
                    decoration: InputDecoration(
                      helperText: l.settingsParentalPinHint,
                      errorText: _error,
                      border: const OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12 * scale,
                        vertical: 16 * scale,
                      ),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_submit()),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton(
                      label: l.cancel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      variant: AppButtonVariant.primary,
                      focusNode: _submitFocusNode,
                      label: l.settingsParentalPinSubmit,
                      onPressed: () => unawaited(_submit()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
