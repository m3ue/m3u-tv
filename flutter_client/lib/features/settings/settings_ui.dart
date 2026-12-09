import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/desktop_fullscreen_service.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/app_page_route.dart';
import 'package:m3u_tv/shared/app_switch.dart';
import 'package:m3u_tv/shared/app_top_bar.dart';
import 'package:m3u_tv/shared/desktop_back_key.dart';
import 'package:m3u_tv/shared/dpad_ink_well.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Mirrors `item_detail_scaffold.dart`/`dvr_series_rule_options_screen.dart`'s
/// identical constant/getter, duplicated narrowly here rather than shared:
/// settings sub-pages are pushed on the root Navigator (see
/// [pushSettingsSubpage]'s doc comment) so their leading back button needs
/// the same macOS traffic-light clearance.
bool get _isMacDesktopWindow => HostPlatform.isMacOS;
const double _kMacTrafficLightInset = 72;
const double _kSubpagePadding = 24;
const double _kCompactSubpagePadding = 16;

/// Phones in portrait (and narrow desktop windows): settings pages trade
/// padding and fixed-width columns for room to wrap text instead of
/// truncating it. TVs are always wider than this.
const double kSettingsCompactWidth = 600;

bool isCompactSettingsLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width < kSettingsCompactWidth;

/// The outer padding of a settings page: 24 on wide screens, 16 on phones.
/// Includes the bottom system inset (navigation bar, home indicator), so the
/// last row can scroll clear of it.
EdgeInsets settingsPagePadding(BuildContext context) {
  final padding = isCompactSettingsLayout(context)
      ? _kCompactSubpagePadding
      : _kSubpagePadding;
  return EdgeInsets.fromLTRB(
    padding,
    padding,
    padding,
    padding + MediaQuery.paddingOf(context).bottom,
  );
}

/// tvOS reports its overscan-safe area as real MediaQuery padding on every
/// edge. Settings sub-pages are pushed on the root Navigator, outside
/// AppShell's own TV/sidebar layout, which otherwise strips that padding, and
/// without the same treatment here, a pushed sub-page renders shrunk inward
/// on tvOS only. Mirrors `go_router_config.dart`'s `_topLevelSafeArea`,
/// duplicated here for the same reason this file can't import that one
/// (cycle risk / the value is trivial to redeclare).
bool get _isTvOS => HostPlatform.isTvOS;

Widget _topLevelSafeArea(Widget screen) => Builder(
  builder: (context) => _isTvOS
      ? MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          removeLeft: true,
          removeRight: true,
          child: screen,
        )
      : screen,
);

class _SettingsSubpagePopIntent extends Intent {
  const _SettingsSubpagePopIntent();
}

/// Rebinds Escape/GoBack to [onBack] (falling back to a plain root pop when
/// absent), scoped to just the wrapped subtree. A settings sub-page pushed
/// on the root Navigator is a sibling of AppShell, not a descendant, so
/// AppShell's own `Shortcuts`/`Actions` binding for hardware Back can't
/// reach it. Mirrors `go_router_config.dart`'s `_withTopLevelBackHandling`
/// and `dvr_series_rule_options_screen.dart`'s function of the same name.
Widget _withTopLevelBackHandling(bool Function()? onBack, Widget child) {
  return Shortcuts(
    shortcuts: <ShortcutActivator, Intent>{
      LogicalKeySet(LogicalKeyboardKey.escape):
          const _SettingsSubpagePopIntent(),
      const DesktopBackspaceActivator(): const _SettingsSubpagePopIntent(),
      LogicalKeySet(LogicalKeyboardKey.goBack):
          const _SettingsSubpagePopIntent(),
    },
    child: Builder(
      builder: (context) => Actions(
        actions: <Type, Action<Intent>>{
          _SettingsSubpagePopIntent: CallbackAction<_SettingsSubpagePopIntent>(
            onInvoke: (_) {
              if (onBack != null) {
                onBack();
              } else {
                Navigator.of(context, rootNavigator: true).maybePop();
              }
              return null;
            },
          ),
        },
        child: child,
      ),
    ),
  );
}

/// Corner radius shared by [SettingsGroup]/[SettingsCard] and every
/// [SettingsRow]'s own focus border, so a focused row's rounded corners
/// never mismatch (and get visibly clipped by) the group's outer
/// [ClipRRect].
const double kSettingsGroupRadius = 14;

/// Tells a [SettingsRow] which corners of its own focus border to round,
/// based on its position within an enclosing [SettingsGroup] (top row: top
/// corners only, bottom row: bottom corners only, middle rows: square).
///
/// A [ClipRRect] around a row can only ever remove pixels, never add them
/// back - a rounded-rect stroke already stops short of a corner's literal
/// point, so clipping a middle row down to "square" has no visible effect on
/// a border painted with a rounded radius. The radius has to be varied at
/// the paint site itself, which this scope carries down to each row.
class _RowBorderRadiusScope extends InheritedWidget {
  const _RowBorderRadiusScope({required this.radius, required super.child});

  final BorderRadius radius;

  static BorderRadius? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_RowBorderRadiusScope>()
        ?.radius;
  }

  @override
  bool updateShouldNotify(_RowBorderRadiusScope oldWidget) =>
      radius != oldWidget.radius;
}

/// A single-line, icon + title/subtitle settings entry with a trailing
/// chevron, switch, or value (the grouped-list style used by most desktop
/// settings apps, and Plezy's), replacing this screen's old
/// title-plus-`Wrap`-of-pill-chips sections.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.titleTrailing,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.autofocus = false,
    this.locked = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// The server enforces this setting (Settings Profile): the row shows a lock,
  /// drops its chevron, and selecting it explains why it can't change.
  final bool locked;

  /// Custom leading visual (e.g. a service logo) shown in place of [icon].
  final Widget? leading;

  /// A small marker (e.g. the active item's check) shown right after [title].
  final Widget? titleTrailing;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final compact = isCompactSettingsLayout(context);
    final titleColor = destructive ? theme.colorScheme.error : null;
    final titleTrailing = locked
        ? AppIcon(
            Icons.lock_outline,
            size: 16 * scale,
            color: theme.colorScheme.onSurfaceVariant,
          )
        : this.titleTrailing;
    final trailing = locked && this.trailing is SettingsChevron
        ? null
        : this.trailing;
    final onTap = locked ? () => _explainLocked(context) : this.onTap;
    final titleText = Text(
      title,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: titleColor,
        fontWeight: FontWeight.w500,
      ),
    );
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: (compact ? 12 : 16) * scale,
        vertical: 12 * scale,
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            SizedBox(width: (compact ? 12 : 16) * scale),
          ] else if (icon != null) ...[
            AppIcon(
              icon,
              size: 22 * scale,
              color: titleColor ?? theme.colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: (compact ? 12 : 16) * scale),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (titleTrailing == null)
                  titleText
                else
                  Row(
                    children: [
                      Flexible(child: titleText),
                      SizedBox(width: 8 * scale),
                      titleTrailing,
                    ],
                  ),
                if (subtitle != null) ...[
                  SizedBox(height: 2 * scale),
                  Text(
                    subtitle!,
                    // A phone wraps the whole description rather than
                    // cutting it off mid-sentence.
                    maxLines: compact ? null : 2,
                    overflow: compact ? null : TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            SizedBox(width: (compact ? 8 : 12) * scale),
            trailing,
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    final borderRadius =
        _RowBorderRadiusScope.maybeOf(context) ??
        BorderRadius.circular(kSettingsGroupRadius);
    return DpadInkWell(
      autofocus: autofocus,
      onTap: onTap,
      borderRadius: borderRadius,
      child: content,
    );
  }

  static void _explainLocked(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).settingsManagedByServer),
        ),
      );
  }
}

/// The trailing chevron for a [SettingsRow] that navigates to a sub-page.
class SettingsChevron extends StatelessWidget {
  const SettingsChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return AppIcon(
      Icons.chevron_right,
      size: 24 * FontSizeScope.scaleOf(context),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

/// A boolean setting rendered as a real [Switch], replacing the old on/off
/// pill-pair (`_BooleanSetting`).
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    required this.value,
    required this.onChanged,
    this.locked = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// See [SettingsRow.locked]; the switch shows the enforced value, disabled.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      title: title,
      subtitle: subtitle,
      icon: icon,
      leading: leading,
      locked: locked,
      trailing: AppSwitch(value: value, onChanged: locked ? null : onChanged),
      onTap: () => onChanged(!value),
    );
  }
}

/// Groups related [SettingsRow]s into a single rounded card with hairline
/// dividers between rows, matching Plezy's settings-list grouping.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const radius = Radius.circular(kSettingsGroupRadius);
    return ClipRRect(
      borderRadius: const BorderRadius.all(radius),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) _settingsGroupDivider(theme),
              // Tells this row's own focus border (see [SettingsRow] /
              // [_RowBorderRadiusScope]) which corners to round: top row's
              // top corners, bottom row's bottom corners, square in between
              // - the attached-list look, landing exactly on the group's
              // own rounded corners at the ends.
              _RowBorderRadiusScope(
                radius: _settingsGroupCornerRadius(i, children.length, radius),
                child: children[i],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _settingsGroupDivider(ThemeData theme) => Divider(
  height: 1,
  thickness: 1,
  indent: 16,
  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
);

BorderRadius _settingsGroupCornerRadius(int index, int length, Radius radius) {
  if (length == 1) return BorderRadius.all(radius);
  if (index == 0) return BorderRadius.vertical(top: radius);
  if (index == length - 1) return BorderRadius.vertical(bottom: radius);
  return BorderRadius.zero;
}

/// A [SettingsGroup] for lists that can run to hundreds of rows (a
/// playlist's categories): a scrolling list that builds only the rows on
/// screen. Push it with [pushSettingsSubpageFullHeight] and `padBody: false`,
/// as it scrolls itself.
class SettingsGroupListView extends StatelessWidget {
  const SettingsGroupListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const radius = Radius.circular(kSettingsGroupRadius);
    return ListView.builder(
      padding: settingsPagePadding(context),
      itemCount: itemCount,
      itemBuilder: (context, i) {
        final corners = _settingsGroupCornerRadius(i, itemCount, radius);
        return ClipRRect(
          borderRadius: corners,
          child: Material(
            color: theme.colorScheme.surfaceContainerHigh,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (i > 0) _settingsGroupDivider(theme),
                _RowBorderRadiusScope(
                  radius: corners,
                  child: itemBuilder(context, i),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The logo and name at the top of an integration's [SettingsCard].
class IntegrationCardHeader extends StatelessWidget {
  const IntegrationCardHeader({
    super.key,
    required this.logo,
    required this.title,
  });

  final Widget logo;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        logo,
        SizedBox(width: 12 * FontSizeScope.scaleOf(context)),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// A plain rounded card for settings content that doesn't fit the
/// row-per-line [SettingsGroup] shape (status readouts, the app version
/// card, the Trakt integration panel).
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

/// A small muted label above a [SettingsGroup], e.g. "Connections" or
/// "Downloads" in Plezy's settings list.
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A [SingleChildScrollView] that a remote can see all of. Focus only stops on
/// focusable items and each only scrolls itself into view, so a card or heading
/// above the first one or below the last one would otherwise stay cut off.
/// Focus reaching either end scrolls the page to that end.
class SettingsScrollView extends StatefulWidget {
  const SettingsScrollView({super.key, this.padding, required this.child});

  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  State<SettingsScrollView> createState() => _SettingsScrollViewState();
}

class _SettingsScrollViewState extends State<SettingsScrollView> {
  final ScrollController _controller = ScrollController();
  final FocusNode _contentFocusNode = FocusNode(
    debugLabel: 'settingsScrollContent',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onPrimaryFocusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onPrimaryFocusChanged);
    _contentFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onPrimaryFocusChanged() {
    if (!_contentFocusNode.hasFocus ||
        FocusManager.instance.highlightMode == FocusHighlightMode.touch) {
      return;
    }
    // The manager notifies after the focus nodes, so this callback runs after
    // the one DpadFocusable just queued for its own reveal, and overrides it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealPageEnd());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _revealPageEnd() {
    final focused = FocusManager.instance.primaryFocus;
    if (!mounted ||
        focused == null ||
        !_contentFocusNode.hasFocus ||
        !_controller.hasClients) {
      return;
    }
    final focusedRect = focused.rect;
    final items = _contentFocusNode.traversalDescendants;
    // With a little tolerance, for a row of side by side buttons
    final isFirst = !items.any((n) => n.rect.top < focusedRect.top - 1);
    final isLast = !items.any((n) => n.rect.bottom > focusedRect.bottom + 1);
    // The only item on the page stays wherever its own reveal puts it.
    if (isFirst == isLast) return;

    // Stops early if the page's end is too far away to keep the item on screen.
    final viewport = context.findRenderObject()! as RenderBox;
    final viewportRect = viewport.localToGlobal(Offset.zero) & viewport.size;
    final position = _controller.position;
    final target = isFirst
        ? position.pixels - (viewportRect.bottom - focusedRect.bottom)
        : position.pixels + (focusedRect.top - viewportRect.top);
    _controller.animateTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _contentFocusNode,
      child: SingleChildScrollView(
        controller: _controller,
        padding: widget.padding,
        child: widget.child,
      ),
    );
  }
}

/// A `Scaffold` + `AppBar` matching the app's other immersive top-level
/// pages byte-for-byte (`show_detail_screen.dart`,
/// `dvr_series_rule_options_screen.dart`): same `AppIconButton` back button,
/// `toolbarHeight`/`leadingWidth`/padding math, and macOS traffic-light
/// inset, so a pushed settings sub-page reads as the same kind of page
/// instead of a bespoke one-off header.
Widget _settingsSubpageScaffold(
  BuildContext context, {
  required String Function(BuildContext) title,
  required Widget body,
  bool padBody = true,
}) {
  final scale = FontSizeScope.scaleOf(context);
  final macInset =
      _isMacDesktopWindow && !DesktopFullscreenScope.isFullscreenOf(context)
      ? _kMacTrafficLightInset
      : 0.0;
  return Scaffold(
    appBar: AppTopBar(
      title: Text(title(context)),
      scale: scale,
      leadingInset: macInset,
      onBack: () => Navigator.of(context, rootNavigator: true).pop(),
    ),
    // A [padBody] body is fixed inside the insets; otherwise its scroll views
    // run behind the navigation bar (see [settingsPagePadding]).
    body: SafeArea(
      top: false,
      bottom: padBody,
      child: padBody
          ? Builder(
              builder: (context) => Padding(
                padding: settingsPagePadding(context),
                child: body,
              ),
            )
          : body,
    ),
  );
}

/// Pushes [content] on the root Navigator as a full-screen, "immersive"
/// settings sub-page, covering AppShell's sidebar entirely, the same
/// top-level-route treatment applied to VOD/Series/AIOStreams detail and the
/// DVR series-rule-options screen (see `go_router_config.dart`'s top-level
/// routes and the `project_vod_series_toplevel_routes` memory for why): the
/// user has to explicitly back out of a nested settings page rather than
/// landing back on the plain settings list mid-navigation. [onBack] should
/// be the caller's `onHandleTopLevelBack` (from `AppShellState`, threaded
/// down through `SettingsScreen`) so Android TV's hardware Back dedupes
/// correctly instead of risking the spurious-second-back-press bug described
/// on `_withTopLevelBackHandling`.
Future<T?> _pushImmersive<T>(
  BuildContext context, {
  required bool Function()? onBack,
  required WidgetBuilder content,
}) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    appPageRoute<T>(
      builder: (context) => _topLevelSafeArea(
        _withTopLevelBackHandling(onBack, Builder(builder: content)),
      ),
    ),
  );
}

/// Pushes [builder] as a scrolling, immersive settings sub-page with the
/// app's standard back-button-and-title AppBar. [title] is a builder rather
/// than a plain `String` so the AppBar heading re-resolves against the
/// current locale on every rebuild - a fixed `String` gets baked in with
/// whatever language was active at the moment the row was tapped, and stays
/// stuck in that language until the page is popped and re-pushed even though
/// the body (which reads `AppLocalizations.of(context)` fresh each build)
/// updates immediately. See [_pushImmersive].
Future<T?> pushSettingsSubpage<T>(
  BuildContext context, {
  required String Function(BuildContext) title,
  required WidgetBuilder builder,
  bool Function()? onBack,
}) {
  return _pushImmersive<T>(
    context,
    onBack: onBack,
    content: (context) => _settingsSubpageScaffold(
      context,
      title: title,
      // Padding goes inside the scroll view, not around it, so rows scroll
      // all the way to the top bar and the window bottom instead of clipping
      // 24px short of both edges.
      padBody: false,
      body: SettingsScrollView(
        padding: settingsPagePadding(context),
        child: builder(context),
      ),
    ),
  );
}

/// Like [pushSettingsSubpage], but gives [builder] the full remaining height
/// instead of wrapping it in a [SettingsScrollView], for sub-pages that
/// manage their own scrolling/layout (e.g. the Release Notes master/detail
/// view). [padBody] false hands [builder] the page edge to edge, for a body
/// that pads its own content (e.g. a tab bar whose tabs each scroll).
Future<T?> pushSettingsSubpageFullHeight<T>(
  BuildContext context, {
  required String Function(BuildContext) title,
  required WidgetBuilder builder,
  bool Function()? onBack,
  bool padBody = true,
}) {
  return _pushImmersive<T>(
    context,
    onBack: onBack,
    content: (context) => _settingsSubpageScaffold(
      context,
      title: title,
      padBody: padBody,
      body: builder(context),
    ),
  );
}

/// One choice in a [pushSettingsPicker] list.
class SettingsPickerOption<T> {
  const SettingsPickerOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Pushes a single-select list picker sub-page (a row per option with a
/// checkmark on the current selection), replacing a `Wrap` of pill chips for
/// settings with more than a couple of options (language, layouts, EPG
/// refresh interval, transcoding profile, etc).
Future<void> pushSettingsPicker<T>(
  BuildContext context, {
  required String Function(BuildContext) title,
  required List<SettingsPickerOption<T>> options,
  required T selected,
  required ValueChanged<T> onSelected,
  bool Function()? onBack,
}) {
  return pushSettingsSubpage<void>(
    context,
    title: title,
    onBack: onBack,
    builder: (pageContext) => SettingsGroup(
      children: [
        for (final option in options)
          SettingsRow(
            title: option.label,
            icon: option.icon,
            trailing: option.value == selected
                ? AppIcon(
                    Icons.check,
                    color: Theme.of(pageContext).colorScheme.primary,
                  )
                : null,
            onTap: () {
              onSelected(option.value);
              Navigator.of(pageContext).pop();
            },
          ),
      ],
    ),
  );
}

/// A title/message/confirm dialog for settings actions. Resolves true only
/// when [confirmLabel] is chosen.
Future<bool> showSettingsConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool isDestructive = false,
}) async {
  final theme = Theme.of(context);
  final result = await showAppDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      child: SizedBox(
        width: 480 * FontSizeScope.scaleOf(ctx),
        child: DpadRegion(
          memoryKey: 'confirm-dialog',
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(message, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton(
                      label: AppLocalizations.of(ctx).cancel,
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      autofocus: true,
                      variant: isDestructive
                          ? AppButtonVariant.destructive
                          : AppButtonVariant.primary,
                      label: confirmLabel,
                      onPressed: () => Navigator.pop(ctx, true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return result ?? false;
}
