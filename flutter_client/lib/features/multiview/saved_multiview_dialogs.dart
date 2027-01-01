import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/features/multiview/multiview_controller.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart'
    show kCatalogKindLive;
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';
import 'package:m3u_tv/shared/app_alert_dialog.dart';
import 'package:m3u_tv/shared/app_button.dart';
import 'package:m3u_tv/shared/app_menu_dialog.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

/// What to show in the Multiview grid: these channels, or the current
/// selection when null.
typedef MultiviewChoice = ({String? title, List<Channel>? channels});

/// The channels of a saved multiview, in its order. A channel that is gone
/// from the playlist or hidden by parental controls is left out.
Future<List<Channel>> resolveMultiviewChannels(
  WidgetRef ref,
  List<int> channelIds,
) async {
  final found = await ref
      .read(catalogRepositoryProvider)
      .activeItemsByIds<Channel>(
        kind: kCatalogKindLive,
        ids: channelIds.toSet(),
      );
  final byId = {for (final channel in found) channel.id: channel};
  return [for (final id in channelIds) ?byId[id]];
}

/// The Multiview button's action: straight to the current selection while
/// nothing is saved, else a choice between it and the saved multiviews. Null
/// when there is nothing to open.
Future<MultiviewChoice?> chooseMultiview(
  BuildContext context,
  WidgetRef ref,
) async {
  final saved = ref.read(savedMultiviewsProvider).value ?? const [];
  if (saved.isEmpty) return (title: null, channels: null);
  final picked = await showAppDialog<_Picked>(
    context: context,
    builder: (_) => const _MultiviewMenu(),
  );
  if (picked == null || !context.mounted) return null;
  final view = picked.view;
  if (view == null) return (title: null, channels: null);
  final channels = await resolveMultiviewChannels(ref, view.channelIds);
  if (!context.mounted) return null;
  if (channels.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).multiviewNoneAvailable),
      ),
    );
    return null;
  }
  return (title: view.name, channels: channels);
}

/// [view] is null for the current selection.
class _Picked {
  const _Picked(this.view);

  final SavedMultiview? view;
}

class _MultiviewMenu extends ConsumerWidget {
  const _MultiviewMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final selection = ref.watch(multiviewChannelsProvider);
    final saved = ref.watch(savedMultiviewsProvider).value ?? const [];
    return AppMenuDialog(
      width: 420,
      title: Text(l10n.multiviewTitle),
      children: [
        DpadRegion(
          memoryKey: 'multiview/menu',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selection.isNotEmpty) ...[
                AppMenuOption(
                  icon: Icons.grid_view,
                  label: l10n.multiviewCurrentSelection,
                  subtitle: l10n.multiviewChannelCount(selection.length),
                  autofocus: true,
                  onTap: () => Navigator.of(context).pop(const _Picked(null)),
                ),
                AppMenuOption(
                  icon: Icons.add,
                  label: l10n.multiviewSaveSelection,
                  onTap: () => unawaited(
                    createSavedMultiview(context, ref, [
                      for (final channel in selection) channel.id,
                    ]),
                  ),
                ),
              ],
              for (final (index, view) in saved.indexed)
                Row(
                  key: ValueKey(view.id),
                  children: [
                    Expanded(
                      child: AppMenuOption(
                        icon: Icons.grid_view,
                        label: view.name,
                        subtitle: l10n.multiviewChannelCount(
                          view.channelIds.length,
                        ),
                        autofocus: selection.isEmpty && index == 0,
                        onTap: () => Navigator.of(context).pop(_Picked(view)),
                      ),
                    ),
                    AppIconButton(
                      icon: Icons.edit,
                      dense: true,
                      tooltip: l10n.multiviewEdit(view.name),
                      onPressed: () => unawaited(
                        showEditMultiviewDialog(context, view.id),
                      ),
                    ),
                    SizedBox(width: 16 * scale),
                  ],
                ),
              AppMenuOption(
                icon: Icons.close,
                label: l10n.cancel,
                autofocus: selection.isEmpty && saved.isEmpty,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Puts [channel] in, or takes it out of, any of the saved multiviews, or
/// starts a new one with it.
Future<void> showSaveToMultiviewDialog(BuildContext context, Channel channel) =>
    showAppDialog<void>(
      context: context,
      builder: (_) => _SaveToMultiviewMenu(channel: channel),
    );

class _SaveToMultiviewMenu extends ConsumerWidget {
  const _SaveToMultiviewMenu({required this.channel});

  final Channel channel;

  void _toggle(BuildContext context, WidgetRef ref, SavedMultiview view) {
    final ids = view.channelIds;
    final holdsIt = ids.contains(channel.id);
    if (!holdsIt && ids.length >= MultiviewController.maxStreams) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).liveTvMultiviewFull),
        ),
      );
      return;
    }
    unawaited(
      ref
          .read(savedMultiviewsServiceProvider)
          .updateChannels(
            view.id,
            (ids) => ids.contains(channel.id)
                ? [
                    for (final id in ids)
                      if (id != channel.id) id,
                  ]
                : [
                    ...ids,
                    channel.id,
                  ].take(MultiviewController.maxStreams).toList(),
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final saved = ref.watch(savedMultiviewsProvider).value ?? const [];
    return AppMenuDialog(
      width: 420,
      title: Text(channel.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      children: [
        DpadRegion(
          memoryKey: 'multiview/save-to',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, view) in saved.indexed)
                AppMenuOption(
                  key: ValueKey(view.id),
                  icon: view.channelIds.contains(channel.id)
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  label: view.name,
                  subtitle: l10n.multiviewChannelCount(view.channelIds.length),
                  autofocus: index == 0,
                  onTap: () => _toggle(context, ref, view),
                ),
              AppMenuOption(
                icon: Icons.add,
                label: l10n.multiviewNew,
                autofocus: saved.isEmpty,
                onTap: () => unawaited(
                  createSavedMultiview(context, ref, [channel.id]),
                ),
              ),
              AppMenuOption(
                icon: Icons.close,
                label: l10n.close,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks for a name and saves [channelIds] under it.
Future<void> createSavedMultiview(
  BuildContext context,
  WidgetRef ref,
  List<int> channelIds,
) async {
  final service = ref.read(savedMultiviewsServiceProvider);
  final name = await _askName(
    context,
    title: AppLocalizations.of(context).multiviewNew,
  );
  if (name != null) await service.create(name, channelIds);
}

/// Reorders, removes, renames or deletes: every change is saved at once.
Future<void> showEditMultiviewDialog(BuildContext context, String id) =>
    showAppDialog<void>(
      context: context,
      builder: (_) => _EditMultiviewDialog(id: id),
    );

class _EditMultiviewDialog extends ConsumerStatefulWidget {
  const _EditMultiviewDialog({required this.id});

  final String id;

  @override
  ConsumerState<_EditMultiviewDialog> createState() =>
      _EditMultiviewDialogState();
}

class _EditMultiviewDialogState extends ConsumerState<_EditMultiviewDialog> {
  Map<int, Channel>? _channels;

  /// Each channel's remove button, by channel id.
  final Map<int, FocusNode> _removeNodes = {};

  @override
  void initState() {
    super.initState();
    unawaited(_loadChannels());
  }

  @override
  void dispose() {
    for (final node in _removeNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _removeNode(int id) => _removeNodes.putIfAbsent(id, FocusNode.new);

  void _moveUp(SavedMultiview view, int id) {
    // The top row has no up button, so the focus would leave the row.
    if (view.channelIds.indexOf(id) == 1) _removeNode(id).requestFocus();
    unawaited(
      ref.read(savedMultiviewsServiceProvider).updateChannels(view.id, (ids) {
        final index = ids.indexOf(id);
        if (index < 1) return ids;
        return [...ids]
          ..removeAt(index)
          ..insert(index - 1, id);
      }),
    );
  }

  void _remove(SavedMultiview view, int id) {
    // This row goes, so hand the focus to the one that takes its place.
    final shown = view.channelIds;
    final index = shown.indexOf(id);
    if (shown.length > 2) {
      _removeNode(
        shown[index + 1 < shown.length ? index + 1 : index - 1],
      ).requestFocus();
    }
    unawaited(
      ref
          .read(savedMultiviewsServiceProvider)
          .updateChannels(
            view.id,
            (ids) => ids.length > 1 ? ([...ids]..remove(id)) : ids,
          ),
    );
  }

  Future<void> _loadChannels() async {
    final views = await ref.read(savedMultiviewsServiceProvider).all();
    if (!mounted) return;
    final ids = [
      for (final view in views)
        if (view.id == widget.id) ...view.channelIds,
    ];
    final channels = await resolveMultiviewChannels(ref, ids);
    if (!mounted) return;
    setState(() {
      _channels = {for (final channel in channels) channel.id: channel};
    });
  }

  Future<void> _rename(SavedMultiview view) async {
    final service = ref.read(savedMultiviewsServiceProvider);
    final name = await _askName(
      context,
      title: AppLocalizations.of(context).multiviewRename,
      renaming: view,
    );
    if (name != null) await service.rename(view.id, name);
  }

  Future<void> _delete(SavedMultiview view) async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(savedMultiviewsServiceProvider);
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppAlertDialog(
        title: l10n.multiviewDeleteConfirm(view.name),
        actions: [
          AppDialogAction(
            label: l10n.cancel,
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppDialogAction(
            label: l10n.multiviewDelete,
            variant: AppButtonVariant.destructive,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop();
    await service.delete(view.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    final view = (ref.watch(savedMultiviewsProvider).value ?? const [])
        .where((view) => view.id == widget.id)
        .firstOrNull;
    final channels = _channels;
    if (view == null || channels == null) return const SizedBox.shrink();
    final ids = view.channelIds;
    String nameOf(int id) =>
        channels[id]?.name ?? l10n.multiviewUnavailableChannel;
    return AppAlertDialog(
      title: view.name,
      memoryKey: 'multiview/edit-actions',
      scrollable: true,
      content: SizedBox(
        width: 420 * scale,
        child: DpadRegion(
          memoryKey: 'multiview/edit',
          // At most nine rows, all built, so a moved one keeps its focus.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, id) in ids.indexed)
                Padding(
                  key: ValueKey(id),
                  padding: EdgeInsets.symmetric(vertical: 4 * scale),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          nameOf(id),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (index > 0)
                        AppIconButton(
                          icon: Icons.arrow_upward,
                          dense: true,
                          tooltip: l10n.multiviewMoveUp(nameOf(id)),
                          onPressed: () => _moveUp(view, id),
                        ),
                      SizedBox(width: 8 * scale),
                      // The last one stays: an empty view is deleted instead.
                      if (ids.length > 1)
                        AppIconButton(
                          icon: Icons.close,
                          dense: true,
                          variant: AppButtonVariant.destructive,
                          focusNode: _removeNode(id),
                          tooltip: l10n.multiviewRemoveChannel(nameOf(id)),
                          onPressed: () => _remove(view, id),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        AppDialogAction(
          label: l10n.multiviewDelete,
          variant: AppButtonVariant.destructive,
          onPressed: () => unawaited(_delete(view)),
        ),
        AppDialogAction(
          label: l10n.multiviewRename,
          onPressed: () => unawaited(_rename(view)),
        ),
        AppDialogAction(
          label: l10n.close,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

Future<String?> _askName(
  BuildContext context, {
  required String title,
  SavedMultiview? renaming,
}) => showAppDialog<String>(
  context: context,
  builder: (_) => _MultiviewNameDialog(title: title, renaming: renaming),
);

class _MultiviewNameDialog extends ConsumerStatefulWidget {
  const _MultiviewNameDialog({required this.title, this.renaming});

  final String title;
  final SavedMultiview? renaming;

  @override
  ConsumerState<_MultiviewNameDialog> createState() =>
      _MultiviewNameDialogState();
}

class _MultiviewNameDialogState extends ConsumerState<_MultiviewNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.renaming?.name,
  );
  bool _taken = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    // Links open a multiview by name, so two can't share one.
    final other = await ref
        .read(savedMultiviewsServiceProvider)
        .findByName(name);
    if (!mounted) return;
    if (other != null && other.id != widget.renaming?.id) {
      setState(() => _taken = true);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    return AppAlertDialog(
      title: widget.title,
      memoryKey: 'multiview/name-actions',
      content: SizedBox(
        width: 360 * scale,
        child: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.multiviewName,
            errorText: _taken ? l10n.multiviewNameTaken : null,
            border: const OutlineInputBorder(),
          ),
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_taken) setState(() => _taken = false);
          },
          onSubmitted: (_) => unawaited(_submit()),
        ),
      ),
      actions: [
        AppDialogAction(
          label: l10n.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppDialogAction(
          label: l10n.settingsSave,
          variant: AppButtonVariant.primary,
          onPressed: () => unawaited(_submit()),
        ),
      ],
    );
  }
}
