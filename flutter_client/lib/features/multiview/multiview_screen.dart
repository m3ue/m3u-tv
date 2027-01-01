import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3u_tv/features/multiview/multiview_controller.dart';
import 'package:m3u_tv/features/multiview/multiview_grid_math.dart';
import 'package:m3u_tv/features/player/playback_controls.dart'
    show isHandheldLayout;
import 'package:m3u_tv/features/player/wakelock_controller.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/navigation/app_router.dart';
import 'package:m3u_tv/navigation/content_actions.dart';
import 'package:m3u_tv/playback/android_playback_adapter.dart';
import 'package:m3u_tv/playback/native_video_surface.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/providers/app_providers.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/shared/app_icon.dart';
import 'package:m3u_tv/shared/app_icons.dart';
import 'package:m3u_tv/shared/app_loading_indicator.dart';
import 'package:m3u_tv/shared/app_menu_dialog.dart';
import 'package:m3u_tv/shared/app_modal.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/gradient_border_effect.dart';
import 'package:m3u_tv/shared/image_quality_scope.dart';
import 'package:material_ui/material_ui.dart';

enum _LayoutMode { grid, featured, pip }

/// Up to [MultiviewController.maxStreams] live channels playing at once.
///
/// D-pad movement follows which tile is audible (all others are muted);
/// select just activates a tile as that audio source. Long-press opens a
/// per-tile menu to mute or unmute the grid, reorder, feature one tile larger (<=3 streams), go
/// picture-in-picture (exactly 2 streams), drop a stream from the grid, or
/// promote it to the normal full-screen player (reused unmodified via
/// [ContentActions.onOpenPlayer]) — kept off direct select since opening a
/// second native player on top of a grid tile's own was crashing/freezing
/// playback on multiple platforms.
class MultiviewScreen extends ConsumerStatefulWidget {
  const MultiviewScreen({
    this.channels,
    this.title,
    this.wakelockController = const PlatformWakelockController(),
    super.key,
  });

  /// A saved multiview's channels, instead of the current selection. Changes
  /// made in the grid then last only until it closes.
  final List<Channel>? channels;

  /// Shown in the header instead of "Multiview".
  final String? title;

  final WakelockController wakelockController;

  @override
  ConsumerState<MultiviewScreen> createState() => _MultiviewScreenState();
}

class _MultiviewTile {
  _MultiviewTile(this.channel, this.playerId)
    : focusNode = FocusNode(debugLabel: 'multiview-$playerId');

  final Channel channel;
  final String playerId;
  final FocusNode focusNode;
  PlaybackOrchestrator? orchestrator;
  MultiviewBackend? backend;
  StreamSubscription<PlaybackState>? stateSub;
  StreamSubscription<PlaybackError>? errorSub;
  PlaybackState? state;
  bool hasError = false;

  void dispose() {
    unawaited(stateSub?.cancel());
    unawaited(errorSub?.cancel());
    focusNode.dispose();
    final orch = orchestrator;
    if (orch != null) unawaited(orch.dispose());
  }
}

class _MultiviewScreenState extends ConsumerState<MultiviewScreen> {
  final List<_MultiviewTile> _tiles = <_MultiviewTile>[];
  int _focusedIndex = 0;
  int? _reorderingIndex;
  _LayoutMode _layoutMode = _LayoutMode.grid;
  int _primaryIndex = 0;
  MultiviewPipCorner _pipCorner = MultiviewPipCorner.bottomRight;

  // Shared by every grid: one that just closed is still releasing its players
  // by id when the next one opens.
  static int _nextPlayerSeq = 0;
  Future<void>? _closing;
  bool _tileMenuOpen = false;
  late final OpenMultiview _openMultiview;
  bool _muted = false;
  bool _opened = false;
  Animation<double>? _routeAnimation;

  static const Duration _chromeHideDelay = Duration(seconds: 5);
  static const Duration _chromeFadeDuration = Duration(milliseconds: 250);
  final FocusNode _backFocusNode = FocusNode(debugLabel: 'multiview-back');
  Timer? _chromeHideTimer;
  bool _chromeVisible = true;

  // Set the first time [didChangeDependencies] finds a handheld (phone/
  // tablet) viewport, so dispose() knows whether it locked landscape here
  // and needs to restore portrait -- mirrors PlayerScreen's own auto-rotate
  // (see `isHandheld` there), since a multiview grid is exactly as cramped
  // in portrait as a single-stream player is.
  bool _lockedLandscapeForHandheld = false;

  @override
  void initState() {
    super.initState();
    // Held for as long as the grid is up, paused or not, like PlayerScreen:
    // the grid is rendered through Flutter textures/platform views, so the
    // OS can't tell video is on screen and would otherwise run the
    // screensaver and sleep timer over live streams.
    unawaited(widget.wakelockController.enable());
    HardwareKeyboard.instance.addHandler(_handleKeyActivity);
    _openMultiview = ref.read(openMultiviewProvider)..close = _closeForLink;
    _restartChromeHideTimer();
    for (final channel
        in widget.channels ?? ref.read(multiviewChannelsProvider)) {
      _addTile(channel);
    }
    // After the first frame: a hero flight shows the route as finished
    // during it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openWhenSettled());
  }

  // Starting several native players takes long enough to stutter the slide
  // in, so they wait for it to finish.
  void _openWhenSettled() {
    if (!mounted) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      _openTiles();
      return;
    }
    _routeAnimation = animation..addStatusListener(_handleRouteStatus);
  }

  void _handleRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _openTiles();
  }

  void _openTiles() {
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _routeAnimation = null;
    if (_opened || _closing != null) return;
    _opened = true;
    _tiles.forEach(_openTile);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_lockedLandscapeForHandheld && isHandheldLayout(context)) {
      _lockedLandscapeForHandheld = true;
      unawaited(
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
    }
  }

  @override
  void dispose() {
    unawaited(widget.wakelockController.disable());
    HardwareKeyboard.instance.removeHandler(_handleKeyActivity);
    if (_openMultiview.close == _closeForLink) _openMultiview.close = null;
    _chromeHideTimer?.cancel();
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _backFocusNode.dispose();
    if (_lockedLandscapeForHandheld) {
      unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
      );
    }
    for (final tile in _tiles) {
      tile.dispose();
    }
    super.dispose();
  }

  // The header and tile labels sit on top of the video, so they fade out
  // after a few idle seconds and any remote/key/pointer input brings them
  // back. They stay up while a tile is being moved (the thicker border alone
  // doesn't say which channel it is) and while there is nothing else to show.
  bool get _showsChrome =>
      _chromeVisible || _reorderingIndex != null || _tiles.isEmpty;

  bool _handleKeyActivity(KeyEvent event) {
    if (event is KeyUpEvent) return false;
    // Deferred so the press that reveals the chrome is still handled against
    // the hidden state: Up from the top row must not jump to a back button
    // that wasn't on screen when the button was pressed.
    scheduleMicrotask(_showChrome);
    return false;
  }

  // False while the tile menu (or anything else) is on top, or while the
  // grid is on its way out. Rebuilding focusable content under a dialog can
  // pull focus out of it, so the chrome is left alone until this is current.
  bool get _isCurrentRoute => ModalRoute.of(context)?.isCurrent ?? true;

  void _restartChromeHideTimer() {
    _chromeHideTimer?.cancel();
    _chromeHideTimer = Timer(_chromeHideDelay, _hideChrome);
  }

  void _showChrome() {
    if (!mounted || !_isCurrentRoute) return;
    _restartChromeHideTimer();
    if (!_chromeVisible) setState(() => _chromeVisible = true);
  }

  void _hideChrome() {
    if (!mounted || !_chromeVisible) return;
    if (!_isCurrentRoute) {
      _restartChromeHideTimer();
      return;
    }
    if (_backFocusNode.hasFocus && _tiles.isNotEmpty) {
      _tiles[_focusedIndex].focusNode.requestFocus();
    }
    setState(() => _chromeVisible = false);
  }

  bool _isTopRow(int index) => switch (_layoutMode) {
    _LayoutMode.grid => index < multiviewGridColumns(_tiles.length),
    _LayoutMode.featured =>
      index == _primaryIndex || index == (_primaryIndex == 0 ? 1 : 0),
    // PiP only exists with two tiles, and _handleDirection toggles between
    // them on every direction before this is consulted.
    _LayoutMode.pip => false,
  };

  Future<void> _closeForLink() async {
    if (_tileMenuOpen) Navigator.of(context, rootNavigator: true).pop();
    await _handleClose();
  }

  // Same rationale as app_shell.dart's _closePlayer: a platform-view-backed
  // core can hold an unretained pointer into its own native view's layer,
  // so every tile's native teardown must finish before this route's own
  // pop unmounts those views, not after. Routed through PopScope (below)
  // rather than State.dispose(), which the framework calls synchronously
  // as the route is already being removed -- too late to delay anything.
  Future<void> _handleClose() => _closing ??= _close();

  Future<void> _close() async {
    await Future.wait([for (final tile in _tiles) _stopForClose(tile)]);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  // An Android tile's texture has no native view to outlive, so those stop
  // behind the closing route instead of holding it up (stopping includes a
  // request to the server).
  Future<void> _stopForClose(_MultiviewTile tile) async {
    final orchestrator = tile.orchestrator;
    if (orchestrator == null) return;
    tile.orchestrator = null;
    final stopped = orchestrator.dispose();
    if (tile.backend is AndroidMultiviewAdapter) {
      unawaited(stopped);
    } else {
      await stopped;
    }
  }

  PlaybackSource _sourceFor(Channel channel) => PlaybackSource(
    uri: channel.streamUrl,
    title: channel.name,
    isLive: true,
    headers: channel.headers,
  );

  void _addTile(Channel channel) {
    final playerId = 'multiview-${_nextPlayerSeq++}';
    final tile = _MultiviewTile(channel, playerId);
    final built = buildMultiviewTilePlayer(
      playerId,
      streamSessionGateway: ref.read(streamSessionGatewayProvider),
    );
    tile
      ..orchestrator = built.orchestrator
      ..backend = built.backend
      ..stateSub = built.orchestrator.onState.listen((state) {
        if (!mounted) return;
        setState(() {
          tile.state = state;
          // A state update past the initial loading/buffering steps means
          // the retry actually worked — clear the error so the tile stops
          // showing the retry affordance.
          if (state.status == PlaybackStatus.ready ||
              state.status == PlaybackStatus.playing) {
            tile.hasError = false;
          }
        });
      })
      ..errorSub = built.orchestrator.onError.listen((_) {
        // PlaybackOrchestrator gives up after one internal retry and never
        // tries again on its own — without this the tile would just stay
        // black forever with no way to recover short of leaving and
        // re-adding the channel.
        if (!mounted) return;
        setState(() => tile.hasError = true);
      });
    _tiles.add(tile);
  }

  void _openTile(_MultiviewTile tile) {
    // A volume set before the native player exists is lost on some backends,
    // leaving whichever tile buffers first audible regardless of focus, so
    // it's applied once open() has finished.
    unawaited(
      tile.orchestrator?.open(_sourceFor(tile.channel)).then((_) {
        if (!mounted) return;
        _applyAudioFocus();
      }),
    );
  }

  void _retryTile(int index) {
    final tile = _tiles[index];
    setState(() => tile.hasError = false);
    _openTile(tile);
  }

  // Silences the others first: a receiver takes one encoded (AC-3) stream at
  // a time, so the old tile has to let go of it before the new one starts.
  void _applyAudioFocus() {
    if (_closing != null) return;
    for (var i = 0; i < _tiles.length; i++) {
      if (_muted || i != _focusedIndex) {
        unawaited(_tiles[i].backend?.setVolume(0));
      }
    }
    if (_muted || _focusedIndex >= _tiles.length) return;
    unawaited(_tiles[_focusedIndex].backend?.setVolume(1));
  }

  void _handleTileFocusChange(int index, bool focused) {
    if (!focused || _focusedIndex == index) return;
    setState(() => _focusedIndex = index);
    _applyAudioFocus();
  }

  // The full-screen player is a separate native player instance opened as
  // an overlay on top of this screen -- leaving the grid's own players
  // running underneath it (even muted) is the same "two players alive for
  // one stream at once" pattern that was crashing/freezing playback when
  // direct-select used to trigger this. So every grid player is torn down
  // and this screen is popped *before* the full-screen player opens,
  // instead of layering it on top.
  Future<void> _openFullscreen(int index) async {
    final channel = _tiles[index].channel;
    final onOpenPlayer = ContentActions.of(context).onOpenPlayer;
    final navigator = Navigator.of(context);
    await Future.wait([
      for (final tile in _tiles)
        tile.orchestrator?.dispose() ?? Future<void>.value(),
    ]);
    if (!mounted) return;
    navigator.pop();
    onOpenPlayer(
      PlayerArgs(
        streamUrl: channel.streamUrl,
        title: channel.name,
        type: 'live',
        streamId: channel.id,
        epgChannelId: channel.epgChannelId ?? channel.tvgName ?? channel.name,
        headers: channel.headers,
      ),
    );
  }

  Future<void> _removeTile(int index) async {
    final tile = _tiles[index];
    if (widget.channels == null) {
      ref.read(multiviewControllerProvider).toggle(tile.channel);
    }
    // Wait for native teardown to actually finish before removing this
    // tile's platform view from the widget tree below -- a platform-view
    // backend's native core can hold an unretained pointer into that
    // view's own layer, so unmounting it first (as an unawaited dispose
    // would let happen) risks a use-after-free. Same rationale as
    // MpvPlayerCore.dispose's header comment / app_shell.dart's
    // _closePlayer.
    await tile.orchestrator?.dispose();
    if (!mounted) return;
    // The awaited dispose above gives a concurrent removal a chance to run
    // first, so re-resolve this tile's position instead of trusting the
    // stale `index` argument.
    final currentIndex = _tiles.indexOf(tile);
    if (currentIndex == -1) return;
    unawaited(tile.stateSub?.cancel());
    unawaited(tile.errorSub?.cancel());
    tile.focusNode.dispose();
    _tiles.removeAt(currentIndex);
    if (_tiles.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      if (_focusedIndex >= _tiles.length) _focusedIndex = _tiles.length - 1;
      if (_primaryIndex >= _tiles.length) _primaryIndex = 0;
      if (_reorderingIndex == currentIndex) _reorderingIndex = null;
      final layoutStillValid = switch (_layoutMode) {
        _LayoutMode.pip => _tiles.length == 2,
        _LayoutMode.featured => _tiles.length > 1,
        _LayoutMode.grid => true,
      };
      if (!layoutStillValid) _layoutMode = _LayoutMode.grid;
    });
    _applyAudioFocus();
  }

  bool _handleDirection(int index, TraversalDirection direction) {
    if (_reorderingIndex == index) {
      if (_layoutMode == _LayoutMode.pip) {
        setState(
          () => _pipCorner = multiviewPipCornerAfter(_pipCorner, direction),
        );
        return true;
      }
      final target = multiviewSwapTarget(
        index: index,
        itemCount: _tiles.length,
        direction: direction,
      );
      if (target == null) return true;
      setState(() {
        final tile = _tiles.removeAt(index);
        _tiles.insert(target, tile);
        _reorderingIndex = target;
        if (_focusedIndex == index) _focusedIndex = target;
      });
      if (widget.channels == null) {
        ref.read(multiviewControllerProvider).reorder(index, target);
      }
      return true;
    }
    if (_layoutMode == _LayoutMode.pip && _tiles.length == 2) {
      // The floating PiP tile's bounds sit entirely inside the full-bleed
      // primary tile's bounds rather than beside it, so the d-pad's spatial
      // "nearest focusable in this direction" traversal can never resolve a
      // path onto it. With only ever two tiles in PiP, any direction press
      // unambiguously means "the other one" — so just toggle focus directly
      // instead of relying on geometry.
      _tiles[index == 0 ? 1 : 0].focusNode.requestFocus();
      return true;
    }
    // The header floats over the top row instead of sitting above it, so
    // spatial traversal can't find the back button from there.
    if (direction == TraversalDirection.up &&
        _chromeVisible &&
        _isTopRow(index)) {
      _backFocusNode.requestFocus();
      return true;
    }
    return false;
  }

  Future<void> _showTileMenu(int index) async {
    final l10n = AppLocalizations.of(context);
    final count = _tiles.length;
    _tileMenuOpen = true;
    final action = await showAppDialog<_TileMenuAction>(
      context: context,
      builder: (dialogContext) => AppMenuDialog(
        title: Text(_tiles[index].channel.name),
        children: [
          DpadRegion(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_layoutMode == _LayoutMode.grid ||
                    (_layoutMode == _LayoutMode.pip && index != _primaryIndex))
                  _MenuOption(
                    icon: Icons.open_with,
                    label: l10n.multiviewMove,
                    autofocus: true,
                    onTap: () =>
                        Navigator.of(dialogContext).pop(_TileMenuAction.move),
                  ),
                if (count > 1 &&
                    count <= 3 &&
                    _layoutMode != _LayoutMode.featured)
                  _MenuOption(
                    icon: Icons.view_sidebar,
                    label: l10n.multiviewMakeFeatured,
                    onTap: () => Navigator.of(
                      dialogContext,
                    ).pop(_TileMenuAction.feature),
                  ),
                if (count == 2 && _layoutMode != _LayoutMode.pip)
                  _MenuOption(
                    icon: Icons.picture_in_picture_alt,
                    label: l10n.multiviewPictureInPicture,
                    onTap: () =>
                        Navigator.of(dialogContext).pop(_TileMenuAction.pip),
                  ),
                if (_layoutMode != _LayoutMode.grid)
                  _MenuOption(
                    icon: Icons.grid_view,
                    label: l10n.multiviewBackToGrid,
                    onTap: () =>
                        Navigator.of(dialogContext).pop(_TileMenuAction.grid),
                  ),
                _MenuOption(
                  icon: _muted ? Icons.volume_up : Icons.volume_off,
                  label: _muted ? l10n.multiviewUnmute : l10n.multiviewMute,
                  onTap: () =>
                      Navigator.of(dialogContext).pop(_TileMenuAction.mute),
                ),
                _MenuOption(
                  icon: Icons.fullscreen,
                  label: l10n.multiviewOpenFullscreen,
                  onTap: () => Navigator.of(
                    dialogContext,
                  ).pop(_TileMenuAction.fullscreen),
                ),
                _MenuOption(
                  icon: Icons.close,
                  label: l10n.multiviewRemove,
                  onTap: () =>
                      Navigator.of(dialogContext).pop(_TileMenuAction.remove),
                ),
                _MenuOption(
                  icon: AppIcons.back(context),
                  label: l10n.cancel,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    _tileMenuOpen = false;
    if (!mounted) return;
    switch (action) {
      case _TileMenuAction.move:
        setState(() => _reorderingIndex = index);
      case _TileMenuAction.feature:
        setState(() {
          _primaryIndex = index;
          _layoutMode = _LayoutMode.featured;
        });
      case _TileMenuAction.pip:
        setState(() {
          _primaryIndex = index;
          _layoutMode = _LayoutMode.pip;
        });
      case _TileMenuAction.grid:
        setState(() => _layoutMode = _LayoutMode.grid);
      case _TileMenuAction.mute:
        setState(() => _muted = !_muted);
        _applyAudioFocus();
      case _TileMenuAction.fullscreen:
        unawaited(_openFullscreen(index));
      case _TileMenuAction.remove:
        unawaited(_removeTile(index));
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = FontSizeScope.scaleOf(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unawaited(_handleClose());
      },
      child: Scaffold(
        backgroundColor: AppPaletteTheme.of(context).background,
        body: SafeArea(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _showChrome(),
            onPointerHover: (_) => _showChrome(),
            child: Stack(
              children: [
                Positioned.fill(
                  child: _tiles.isEmpty
                      ? Center(child: Text(l10n.multiviewEmpty))
                      : _buildLayout(),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _buildHeader(l10n, scale),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, double scale) {
    final visible = _showsChrome;
    // While hidden, a tap on the header strip only brings it back instead of
    // landing on the tile underneath (or on the invisible back button).
    return GestureDetector(
      behavior: visible ? HitTestBehavior.deferToChild : HitTestBehavior.opaque,
      onTap: visible ? null : _showChrome,
      child: IgnorePointer(
        ignoring: !visible,
        child: ExcludeFocus(
          excluding: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: _chromeFadeDuration,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xCC000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    24 * scale,
                    16 * scale,
                    24 * scale,
                    24 * scale,
                  ),
                  child: Row(
                    children: [
                      DpadFocusable(
                        focusNode: _backFocusNode,
                        onSelect: () => unawaited(_handleClose()),
                        onDirection: (direction) {
                          if (direction != TraversalDirection.down ||
                              _tiles.isEmpty) {
                            return false;
                          }
                          _tiles[_focusedIndex].focusNode.requestFocus();
                          return true;
                        },
                        effects: const [
                          GradientBorderEffect(
                            borderRadius: BorderRadius.all(Radius.circular(50)),
                          ),
                        ],
                        child: Padding(
                          padding: EdgeInsets.all(8 * scale),
                          child: AppIcon(
                            AppIcons.back(context),
                            size: 24 * scale,
                          ),
                        ),
                      ),
                      SizedBox(width: 16 * scale),
                      Text(
                        widget.title ?? l10n.multiviewTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout() {
    return switch (_layoutMode) {
      _LayoutMode.grid => _buildGrid(),
      _LayoutMode.featured => _buildFeatured(),
      _LayoutMode.pip => _buildPip(),
    };
  }

  // A plain Row/Column grid rather than a GridView: with at most 9 tiles,
  // this should always divide the available screen space evenly and never
  // scroll. A scrollable GridView with a fixed childAspectRatio could size
  // its content taller than the viewport, which both looks like a stray
  // "webpage scroll" when the d-pad auto-scrolls the newly-focused row into
  // view, and can crop a tile's rendered video against the viewport edge.
  Widget _buildGrid() {
    final columns = multiviewGridColumns(_tiles.length);
    final rows = (_tiles.length / columns).ceil();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: DpadRegion(
        memoryKey: 'multiview/grid',
        child: Column(
          children: [
            for (var row = 0; row < rows; row++) ...[
              if (row > 0) const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < columns; col++) ...[
                      if (col > 0) const SizedBox(width: 12),
                      Expanded(
                        child: row * columns + col < _tiles.length
                            ? _buildTile(row * columns + col)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFeatured() {
    final others = [
      for (var i = 0; i < _tiles.length; i++)
        if (i != _primaryIndex) i,
    ];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: DpadRegion(
        memoryKey: 'multiview/featured',
        child: Row(
          children: [
            Expanded(flex: 2, child: _buildTile(_primaryIndex)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  for (final index in others) ...[
                    Expanded(child: _buildTile(index)),
                    if (index != others.last) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPip() {
    final scale = FontSizeScope.scaleOf(context);
    final pipInset = 24 * scale;
    final other = _primaryIndex == 0 ? 1 : 0;
    final atTop =
        _pipCorner == MultiviewPipCorner.topLeft ||
        _pipCorner == MultiviewPipCorner.topRight;
    final atLeft =
        _pipCorner == MultiviewPipCorner.topLeft ||
        _pipCorner == MultiviewPipCorner.bottomLeft;
    return DpadRegion(
      memoryKey: 'multiview/pip',
      child: Stack(
        children: [
          Positioned.fill(child: _buildTile(_primaryIndex)),
          Positioned(
            top: atTop ? pipInset : null,
            bottom: atTop ? null : pipInset,
            left: atLeft ? pipInset : null,
            right: atLeft ? null : pipInset,
            width: 280 * scale,
            height: 158 * scale,
            child: _buildTile(other),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(int index) {
    final tile = _tiles[index];
    final state = tile.state;
    final isFocused = _focusedIndex == index;
    final isReordering = _reorderingIndex == index;
    final scale = FontSizeScope.scaleOf(context);
    final nativePlaneActive =
        !tile.hasError && (_nativePlaneFor(tile)?.usesNativePlane ?? false);
    return DpadFocusable(
      focusNode: tile.focusNode,
      autofocus: index == 0,
      onSelect: () {
        if (isReordering) {
          setState(() => _reorderingIndex = null);
        } else if (tile.hasError) {
          _retryTile(index);
        }
        // Tapping already focuses the tile (via DpadFocusable's tapDown)
        // before this fires, which is all select should do otherwise --
        // opening a second native player on top of this tile's own was
        // what caused the "player within a player" crashes/freezes.
      },
      onLongSelect: () => unawaited(_showTileMenu(index)),
      onDirection: (direction) => _handleDirection(index, direction),
      onFocusChange: (focused) => _handleTileFocusChange(index, focused),
      effects: [
        GradientBorderEffect(
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          width: isReordering ? 4 : 2.5,
        ),
      ],
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        child: ColoredBox(
          color: nativePlaneActive ? Colors.transparent : Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NativeVideoSurface.forBackend(
                tile.backend,
                // Reordering swaps which tile backs this grid position
                // (_handleDirection moves entries within _tiles), but this
                // widget's position in the tree stays put -- without a key
                // tied to the tile's own identity, Flutter would reuse the
                // existing AppKitView/UiKitView element and its already-
                // attached native view for the new tile instead of
                // recreating it.
                key: ValueKey(tile.playerId),
                aspectRatio: state?.videoAspectRatio ?? 16 / 9,
                wrapInBlackBackground: false,
                clearAncestorPaintForNativePlane: nativePlaneActive,
              ),
              if (tile.hasError)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        Icons.error_outline,
                        color: Colors.white,
                        size: 28 * scale,
                      ),
                      SizedBox(height: 8 * scale),
                      Text(
                        AppLocalizations.of(context).multiviewRetry,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                )
              else if (state == null ||
                  state.status == PlaybackStatus.loading ||
                  state.status == PlaybackStatus.buffering)
                Center(
                  child: SizedBox.square(
                    dimension: 36 * scale,
                    child: const AppLoadingIndicator(strokeWidth: 2),
                  ),
                ),
              Positioned(
                left: 8 * scale,
                right: 8 * scale,
                bottom: 8 * scale,
                child: Row(
                  children: [
                    // The audible tile keeps its speaker icon while the
                    // chrome is hidden, so it's still clear where the sound
                    // is coming from.
                    AnimatedOpacity(
                      opacity: _showsChrome || isFocused ? 1 : 0,
                      duration: _chromeFadeDuration,
                      child: AppIcon(
                        isFocused && !_muted
                            ? Icons.volume_up
                            : Icons.volume_off,
                        size: 16 * scale,
                        color: Colors.white,
                        shadows: const [Shadow(blurRadius: 4)],
                      ),
                    ),
                    SizedBox(width: 6 * scale),
                    Expanded(
                      child: AnimatedOpacity(
                        opacity: _showsChrome ? 1 : 0,
                        duration: _chromeFadeDuration,
                        child: Text(
                          tile.channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            shadows: [Shadow(blurRadius: 4)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  NativePlaneProvider? _nativePlaneFor(_MultiviewTile tile) {
    final backend = tile.backend;
    if (backend is NativePlaneProvider) {
      return backend! as NativePlaneProvider;
    }
    return null;
  }
}

enum _TileMenuAction { move, feature, pip, grid, mute, fullscreen, remove }

class _MenuOption extends StatelessWidget {
  const _MenuOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.autofocus = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final scale = FontSizeScope.scaleOf(context);
    return AppMenuOption(
      icon: icon,
      label: label,
      autofocus: autofocus,
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: 16 * scale,
        vertical: 12 * scale,
      ),
      borderRadius: const BorderRadius.all(Radius.circular(8)),
    );
  }
}
