import 'package:flutter/foundation.dart';
import 'package:m3u_tv/navigation/nav_layout.dart';
import 'package:m3u_tv/navigation/route_names.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/services/client_config.dart';
import 'package:m3u_tv/services/home_screen_config.dart';
import 'package:m3u_tv/services/persistent_store.dart';
import 'package:m3u_tv/shared/app_palette.dart';
import 'package:m3u_tv/shared/host_platform.dart';

/// Which top-level screen the app opens on a fresh launch. Defaults to Home;
/// Settings is deliberately not an option.
enum DefaultStartPage {
  home('home', RouteNames.home),
  search('search', RouteNames.search),
  liveTv('liveTv', RouteNames.liveTv),
  sports('sports', RouteNames.sports),
  movies('movies', RouteNames.vod),
  series('series', RouteNames.series);

  const DefaultStartPage(this.value, this.route);

  final String value;

  /// The router location this start page navigates to.
  final String route;

  static DefaultStartPage fromValue(String? value) =>
      DefaultStartPage.values.firstWhere(
        (page) => page.value == value,
        orElse: () => DefaultStartPage.home,
      );
}

/// Which Home screen layout TV/desktop show. [rich], the default, adds a fixed
/// spotlight hero (backdrop, title, metadata) above the rows that follows the
/// focused item; [simplified] is the original rows-only page.
/// Touch layouts always render [simplified].
enum HomeScreenStyle {
  simplified('simplified'),
  rich('rich');

  const HomeScreenStyle(this.value);
  final String value;

  static HomeScreenStyle fromValue(String? value) =>
      HomeScreenStyle.values.firstWhere(
        (style) => style.value == value,
        orElse: () => HomeScreenStyle.rich,
      );
}

/// Available layouts for the Live TV browsing screen.
enum LiveTvLayout {
  list('list'),
  grid('grid'),
  timeline('timeline');

  const LiveTvLayout(this.value);
  final String value;

  static LiveTvLayout fromValue(String? value) =>
      LiveTvLayout.values.firstWhere(
        (layout) => layout.value == value,
        orElse: () => LiveTvLayout.list,
      );
}

/// Starting position for the EPG timeline view.
enum EpgStartView {
  currentTime('currentTime'),
  primeTime('primeTime');

  const EpgStartView(this.value);
  final String value;

  static EpgStartView fromValue(String? value) =>
      EpgStartView.values.firstWhere(
        (view) => view.value == value,
        orElse: () => EpgStartView.currentTime,
      );
}

/// Whether the EPG timeline's preview panel plays the live channel.
/// Which player Android starts movies, episodes and other non-live content
/// with. The other one stays as the automatic fallback either way.
enum VodPlayerPreference {
  exoPlayerFirst('exoPlayerFirst'),
  mpv('mpv');

  const VodPlayerPreference(this.value);
  final String value;

  static VodPlayerPreference fromValue(String? value) =>
      VodPlayerPreference.values.firstWhere(
        (preference) => preference.value == value,
        orElse: () => VodPlayerPreference.exoPlayerFirst,
      );
}

enum EpgPreviewPlayback {
  /// Static artwork only.
  off('off'),

  /// Resting on a live programme for [ViewSettingsService.epgPreviewDelay]
  /// starts it in the preview.
  pauseToPlay('pauseToPlay'),

  /// OK on a live programme starts it in the preview; OK again on the same
  /// channel opens the full-screen player.
  clickToPreview('clickToPreview');

  const EpgPreviewPlayback(this.value);
  final String value;

  static EpgPreviewPlayback fromValue(String? value) =>
      EpgPreviewPlayback.values.firstWhere(
        (mode) => mode.value == value,
        orElse: () => EpgPreviewPlayback.off,
      );
}

/// What Up and Down do on live TV while the player's controls are hidden.
enum LiveUpDownKeys {
  /// Bring the controls up, like any other key.
  showControls('showControls'),

  /// Change channel: Up to the next one, like Channel up.
  changeChannel('changeChannel'),

  /// Change channel: Down to the next one, following the channel list.
  changeChannelReversed('changeChannelReversed');

  const LiveUpDownKeys(this.value);
  final String value;

  static LiveUpDownKeys fromValue(String? value) =>
      LiveUpDownKeys.values.firstWhere(
        (mode) => mode.value == value,
        orElse: () => LiveUpDownKeys.showControls,
      );
}

/// How the background guide sync (Xtream EPG sweep) shows its progress.
enum GuideSyncIndicator {
  /// The progress toast stays up until the sync finishes.
  full('full'),

  /// A small indicator only (a thin bar on touch devices, a corner pill on
  /// TV/desktop), never the toast.
  compact('compact'),

  /// Nothing is shown; the sync still runs.
  off('off');

  const GuideSyncIndicator(this.value);
  final String value;

  static GuideSyncIndicator fromValue(String? value) =>
      GuideSyncIndicator.values.firstWhere(
        (mode) => mode.value == value,
        orElse: () => GuideSyncIndicator.compact,
      );
}

/// How Movies and Series are browsed on TV and desktop: a category list
/// beside one grid, or categories along the top over a row of titles each.
enum MediaBrowseLayout {
  list('list'),
  rows('rows');

  const MediaBrowseLayout(this.value);
  final String value;

  static MediaBrowseLayout fromValue(String? value) =>
      MediaBrowseLayout.values.firstWhere(
        (layout) => layout.value == value,
        orElse: () => MediaBrowseLayout.list,
      );
}

/// What to display for each row of the EPG timeline's fixed Channels column.
enum ChannelColumnLayout {
  logoAndTitle('logoAndTitle'),
  logoOnly('logoOnly'),
  titleOnly('titleOnly');

  const ChannelColumnLayout(this.value);
  final String value;

  static ChannelColumnLayout fromValue(String? value) =>
      ChannelColumnLayout.values.firstWhere(
        (layout) => layout.value == value,
        orElse: () => ChannelColumnLayout.logoOnly,
      );
}

/// Sort order for a sortable media grid (VOD, Series). Defaults to the
/// server's natural order so existing callers see no change. New sort
/// dimensions should be appended here rather than overloading existing
/// values.
enum MediaSortOption {
  defaultOrder('defaultOrder'),
  ratingDesc('ratingDesc'),
  releaseDateDesc('releaseDateDesc'),
  releaseDateAsc('releaseDateAsc'),

  /// VOD only: newest `added` first.
  recentlyAdded('recentlyAdded'),

  /// Series only: newest `last_modified` (typically a new episode) first.
  recentlyUpdated('recentlyUpdated'),

  /// Title in natural order (`compareNatural`), A-Z.
  titleAsc('titleAsc'),

  /// Title in natural order, Z-A.
  titleDesc('titleDesc');

  const MediaSortOption(this.value);
  final String value;

  static MediaSortOption fromValue(String? value) =>
      MediaSortOption.values.firstWhere(
        (option) => option.value == value,
        orElse: () => MediaSortOption.defaultOrder,
      );
}

/// The order a Movies or Series screen shows, which its Home row follows.
typedef MediaBrowseOrder = ({MediaSortOption sort, bool favoritesFirst});

/// The order the Live TV screen shows, which its Home row follows.
typedef ChannelBrowseOrder = ({ChannelSortOption sort, bool favoritesFirst});

/// Sort order for the Live TV channel list/grid. A separate enum from
/// [MediaSortOption] rather than appended values on it - VOD/Series sort by
/// rating/release date, while channels have neither field and sort by
/// number or natural name instead (see `catalogSortForChannels` in
/// `shared/channel_sort.dart`), so the two option sets share no cases and
/// would only strain `catalogSortFor`'s exhaustive switch to pretend
/// otherwise.
enum ChannelSortOption {
  playlistOrder('playlistOrder'),
  channelNumber('channelNumber'),
  alphabeticalAsc('alphabeticalAsc'),
  alphabeticalDesc('alphabeticalDesc');

  const ChannelSortOption(this.value);
  final String value;

  static ChannelSortOption fromValue(String? value) =>
      ChannelSortOption.values.firstWhere(
        (option) => option.value == value,
        orElse: () => ChannelSortOption.playlistOrder,
      );
}

/// Whether to optimize image rendering for visual quality or performance.
enum OptimizeFor {
  quality('quality'),
  speed('speed');

  const OptimizeFor(this.value);
  final String value;

  static OptimizeFor fromValue(String? value) => OptimizeFor.values.firstWhere(
    (opt) => opt.value == value,
    orElse: () => OptimizeFor.quality,
  );
}

/// Baseline multiplier applied under all the named sizes below, so one tweak
/// here nudges them up or down together while keeping their relative ratios
/// (0.75x/0.875x/1x/1.2x/1.5x) intact.
const double _fontSizeBase = 1.15;

/// Base font size multiplier for the UI, smallest first.
enum AppFontSize {
  verySmall('verySmall', 0.75 * _fontSizeBase),
  small('small', 0.875 * _fontSizeBase),
  normal('normal', 1 * _fontSizeBase),
  large('large', 1.2 * _fontSizeBase),
  veryLarge('veryLarge', 1.5 * _fontSizeBase);

  const AppFontSize(this.value, this.scale);
  final String value;
  final double scale;

  static AppFontSize fromValue(String? value) => AppFontSize.values.firstWhere(
    (size) => size.value == value,
    orElse: () => AppFontSize.normal,
  );

  /// The effective size to render/show as selected: [stored] when the user
  /// has explicitly chosen one, otherwise a device-aware default. TV starts
  /// at [veryLarge] - content read from couch distance needs to start
  /// bigger than the desktop/mobile default. The single source of truth for
  /// this fallback - `main.dart` (drives the actual render scale) and the
  /// Settings screen (drives which chip shows as selected) both call this so
  /// they can't drift apart.
  static AppFontSize resolveDefault({
    required AppFontSize? stored,
    required bool isTv,
  }) => stored ?? (isTv ? AppFontSize.veryLarge : AppFontSize.normal);
}

/// How big Movies and Series posters are, biggest first, on top of the
/// display size ([AppFontSize]). Only the artwork shrinks: the text under it
/// keeps its size.
enum PosterSize {
  large('large', 1),
  normal('normal', 0.8),
  compact('compact', 0.65);

  const PosterSize(this.value, this.scale);
  final String value;
  final double scale;

  static PosterSize fromValue(String? value) => PosterSize.values.firstWhere(
    (size) => size.value == value,
    orElse: () => PosterSize.large,
  );
}

/// Persists non-credential view preferences such as the Live TV default layout
/// and the EPG default starting view.
class ViewSettingsService extends ChangeNotifier {
  ViewSettingsService({
    Map<String, Object?>? memory,
    this.store,
  }) : _memory = memory ?? <String, Object?>{};

  static const liveTvLayoutKey = 'm3ue_tv_live_layout';
  static const epgStartViewKey = 'm3ue_tv_epg_start_view';
  static const channelColumnLayoutKey = 'm3ue_tv_channel_column_layout';
  static const mediaBrowseLayoutKey = 'm3ue_tv_media_browse_layout';
  static const epgPreviewPlaybackKey = 'm3ue_tv_epg_preview_playback';
  static const epgPreviewDelayKey = 'm3ue_tv_epg_preview_delay_seconds';

  /// Choices offered for [epgPreviewDelay], in seconds.
  static const epgPreviewDelayOptions = <int>[2, 3, 5, 8, 10];
  static const defaultEpgPreviewDelaySeconds = 5;
  static const guideSyncIndicatorKey = 'm3ue_tv_guide_sync_indicator';
  static const hdrEnabledKey = 'm3ue_tv_hdr_enabled';
  static const rememberMediaSortKey = 'm3ue_tv_remember_vod_sort';
  static const vodSortOptionKey = 'm3ue_tv_vod_sort_option';
  static const seriesSortOptionKey = 'm3ue_tv_series_sort_option';
  static const liveTvSortOptionKey = 'm3ue_tv_live_tv_sort_option';
  static const vodFavoritesFirstKey = 'm3ue_tv_vod_favorites_first';
  static const seriesFavoritesFirstKey = 'm3ue_tv_series_favorites_first';
  static const liveTvFavoritesFirstKey = 'm3ue_tv_live_tv_favorites_first';
  static const matchRefreshRateKey = 'm3ue_tv_match_refresh_rate';
  static const deinterlaceKey = 'm3ue_tv_deinterlace';
  static const hideOverlayOnStartKey = 'm3ue_tv_hide_overlay_on_start';
  static const backMinimizesPlayerKey = 'm3ue_tv_back_minimizes_player';
  static const liveUpDownKeysKey = 'm3ue_tv_live_up_down_keys';
  static const subtitleStyleKey = 'm3ue_tv_subtitle_style';
  static const prebufferLiveKey = 'm3ue_tv_prebuffer_live';
  static const surroundSoundKey = 'm3ue_tv_surround_sound';
  static const audioPassthroughKey = 'm3ue_tv_audio_passthrough';
  static const backgroundAudioKey = 'm3ue_tv_background_audio';
  static const androidHomeWatchNextKey = 'm3ue_tv_android_home_watch_next';
  static const androidHomeOnNowKey = 'm3ue_tv_android_home_on_now';
  static const androidHomeSportsKey = 'm3ue_tv_android_home_sports';
  static const vodPlayerKey = 'm3ue_tv_vod_player';
  static const showPlaybackDiagnosticsKey = 'm3ue_tv_show_playback_diagnostics';
  static const defaultStartPageKey = 'm3ue_tv_default_start_page';
  static const homeScreenStyleKey = 'm3ue_tv_home_screen_style';
  static const mobileHomeSpotlightKey = 'm3ue_tv_mobile_home_spotlight';
  static const navLayoutKey = 'm3ue_tv_nav_layout';
  static const windowBoundsKey = 'm3ue_tv_window_bounds';
  static const optimizeForKey = 'm3ue_tv_optimize_for';
  static const fontSizeKey = 'm3ue_tv_font_size';
  static const posterSizeKey = 'm3ue_tv_poster_size';
  static const colorPaletteKey = 'm3ue_tv_color_palette';
  static const navigationSoundEnabledKey = 'm3ue_tv_navigation_sound_enabled';
  static const volumeKey = 'm3ue_tv_volume';

  /// Home rows from the server's Home screen the user turned off here.
  static const hiddenHomeRowsKey = 'm3ue_tv_hidden_home_rows';

  final Map<String, Object?> _memory;
  final PersistentJsonStore? store;

  /// The last [ClientConfig] applied, so a cold start uses it before the
  /// server answers.
  static const managedSettingsKey = 'm3ue_tv_managed_settings';

  /// The settings a Settings Profile can manage: the editor's key, the key
  /// it's stored under here, and the values this version accepts. A key or
  /// value this version doesn't know is ignored.
  static final Map<String, ({String storageKey, bool Function(Object) accepts})>
  managedSettingKeys = {
    'default_start_page': (
      storageKey: defaultStartPageKey,
      accepts: _oneOf(DefaultStartPage.values.map((page) => page.value)),
    ),
    'home_screen_style': (
      storageKey: homeScreenStyleKey,
      accepts: _oneOf(HomeScreenStyle.values.map((style) => style.value)),
    ),
    'mobile_home_spotlight': (
      storageKey: mobileHomeSpotlightKey,
      accepts: _isBool,
    ),
    'live_tv_layout': (
      storageKey: liveTvLayoutKey,
      accepts: _oneOf(LiveTvLayout.values.map((layout) => layout.value)),
    ),
    'channel_column_layout': (
      storageKey: channelColumnLayoutKey,
      accepts: _oneOf(ChannelColumnLayout.values.map((layout) => layout.value)),
    ),
    'epg_start_view': (
      storageKey: epgStartViewKey,
      accepts: _oneOf(EpgStartView.values.map((view) => view.value)),
    ),
    'epg_preview_playback': (
      storageKey: epgPreviewPlaybackKey,
      accepts: _oneOf(EpgPreviewPlayback.values.map((mode) => mode.value)),
    ),
    'epg_preview_delay_seconds': (
      storageKey: epgPreviewDelayKey,
      accepts: _oneOf(epgPreviewDelayOptions),
    ),
    'guide_sync_indicator': (
      storageKey: guideSyncIndicatorKey,
      accepts: _oneOf(GuideSyncIndicator.values.map((mode) => mode.value)),
    ),
    'remember_media_sort': (storageKey: rememberMediaSortKey, accepts: _isBool),
    'vod_sort_option': (
      storageKey: vodSortOptionKey,
      accepts: _oneOf(MediaSortOption.values.map((option) => option.value)),
    ),
    'series_sort_option': (
      storageKey: seriesSortOptionKey,
      accepts: _oneOf(MediaSortOption.values.map((option) => option.value)),
    ),
    'live_tv_sort_option': (
      storageKey: liveTvSortOptionKey,
      accepts: _oneOf(ChannelSortOption.values.map((option) => option.value)),
    ),
    'vod_favorites_first': (storageKey: vodFavoritesFirstKey, accepts: _isBool),
    'series_favorites_first': (
      storageKey: seriesFavoritesFirstKey,
      accepts: _isBool,
    ),
    'live_tv_favorites_first': (
      storageKey: liveTvFavoritesFirstKey,
      accepts: _isBool,
    ),
    'vod_player': (
      storageKey: vodPlayerKey,
      accepts: _oneOf(VodPlayerPreference.values.map((player) => player.value)),
    ),
    'match_refresh_rate': (storageKey: matchRefreshRateKey, accepts: _isBool),
    'hdr_enabled': (storageKey: hdrEnabledKey, accepts: _isBool),
    'deinterlace': (storageKey: deinterlaceKey, accepts: _isBool),
    'prebuffer_live': (storageKey: prebufferLiveKey, accepts: _isBool),
    'surround_sound': (storageKey: surroundSoundKey, accepts: _isBool),
    'audio_passthrough': (storageKey: audioPassthroughKey, accepts: _isBool),
    'show_playback_diagnostics': (
      storageKey: showPlaybackDiagnosticsKey,
      accepts: _isBool,
    ),
    'hide_overlay_on_start': (
      storageKey: hideOverlayOnStartKey,
      accepts: _isBool,
    ),
    'back_minimizes_player': (
      storageKey: backMinimizesPlayerKey,
      accepts: _isBool,
    ),
    'live_up_down_keys': (
      storageKey: liveUpDownKeysKey,
      accepts: _oneOf(LiveUpDownKeys.values.map((mode) => mode.value)),
    ),
    'background_audio': (storageKey: backgroundAudioKey, accepts: _isBool),
    'android_home_watch_next': (
      storageKey: androidHomeWatchNextKey,
      accepts: _isBool,
    ),
    'android_home_on_now': (
      storageKey: androidHomeOnNowKey,
      accepts: _isBool,
    ),
    'android_home_sports': (
      storageKey: androidHomeSportsKey,
      accepts: _isBool,
    ),
    'navigation_sound_enabled': (
      storageKey: navigationSoundEnabledKey,
      accepts: _isBool,
    ),
    'color_palette': (
      storageKey: colorPaletteKey,
      accepts: _oneOf(AppPalette.values.map((palette) => palette.value)),
    ),
  };

  static bool Function(Object) _oneOf(Iterable<Object> values) =>
      values.toSet().contains;

  static bool _isBool(Object value) => value is bool;

  /// Managed values keyed by storage key.
  Map<String, ManagedSetting> _managed = const {};
  String? _managedProfileName;

  /// The Settings Profile's name while it manages at least one setting.
  String? get managedProfileName =>
      _managed.isEmpty ? null : _managedProfileName;

  /// Whether the setting stored under [storageKey] is locked by the server.
  bool isEnforced(String storageKey) => _managed[storageKey]?.enforced ?? false;

  /// Applies the last config [applyClientConfig] stored. Call before reading
  /// any setting on a cold start.
  Future<void> loadManagedSettings() async {
    final raw = await store?.read(managedSettingsKey);
    if (raw is Map) {
      _useClientConfig(ClientConfig.fromJson(Map<String, dynamic>.from(raw)));
    }
  }

  /// Makes [config] the managed settings (null: none) and keeps it for the
  /// next cold start.
  Future<void> applyClientConfig(ClientConfig? config) async {
    if (!_useClientConfig(config)) return;
    notifyListeners();
    if (config == null) {
      await store?.delete(managedSettingsKey);
    } else {
      await store?.write(managedSettingsKey, config.toJson());
    }
  }

  bool _useClientConfig(ClientConfig? config) {
    final next = <String, ManagedSetting>{
      for (final MapEntry(:key, :value)
          in (config?.settings ?? const {}).entries)
        if (managedSettingKeys[key] case final known?
            when known.accepts(value.value))
          known.storageKey: value,
    };
    final homeScreen = config?.homeScreen;
    final changed =
        !mapEquals(next, _managed) ||
        config?.profileName != _managedProfileName ||
        homeScreen != _homeScreen;
    _managed = Map.unmodifiable(next);
    _managedProfileName = config?.profileName;
    _homeScreen = homeScreen;
    return changed;
  }

  HomeScreenConfig? _homeScreen;

  /// Whether the server locks Navigation & Home.
  bool get isNavLayoutEnforced => _homeScreen?.enforced ?? false;

  /// Whether the server lays out Navigation & Home for this login.
  bool get hasManagedHomeScreen => _homeScreen != null;

  /// The server's layout when it's enforced or the user never arranged
  /// their own, else the user's.
  Object? _resolveNavLayout(Object? stored) {
    final homeScreen = _homeScreen;
    if (homeScreen == null) return stored;
    if (homeScreen.enforced || stored == null) {
      return homeScreen.navLayoutJson();
    }
    return stored;
  }

  /// The rows Home shows for [route], in order: the built-in row alone
  /// without a server Home screen. A custom row shows inside its yearly
  /// window, unless the user turned it off (when they're allowed to).
  List<HomeRowSpec> homeRowsFor(String route, {DateTime? now}) {
    final section = _homeScreen?.sectionFor(route);
    if (section == null) return const [HomeRowSpec.builtIn];
    final date = now ?? DateTime.now();
    final hidden = isNavLayoutEnforced ? const <String>{} : hiddenHomeRowIds;
    return [
      for (final row in section.rows)
        if (row.isBuiltIn || (row.isShownOn(date) && !hidden.contains(row.id)))
          row,
    ];
  }

  /// Every custom row the server put in [route], for Navigation & Home.
  List<HomeRowSpec> customHomeRowsFor(String route) => [
    for (final row
        in _homeScreen?.sectionFor(route)?.rows ?? const <HomeRowSpec>[])
      if (!row.isBuiltIn) row,
  ];

  Set<String> get hiddenHomeRowIds {
    final raw = _memory[hiddenHomeRowsKey];
    return {
      if (raw is List)
        for (final id in raw)
          if (id is String) id,
    };
  }

  Future<void> loadHiddenHomeRows() => _read(hiddenHomeRowsKey);

  Future<void> setHomeRowShown(
    String rowId, {
    required bool shown,
  }) async {
    final hidden = hiddenHomeRowIds;
    if (shown ? !hidden.remove(rowId) : !hidden.add(rowId)) return;
    await _write(hiddenHomeRowsKey, hidden.toList()..sort());
    notifyListeners();
  }

  /// Back to the default layout: the server's when it has one, and every
  /// server row shown again.
  Future<void> resetNavLayout() async {
    _memory.remove(navLayoutKey);
    _memory.remove(hiddenHomeRowsKey);
    await store?.delete(navLayoutKey);
    await store?.delete(hiddenHomeRowsKey);
    notifyListeners();
  }

  /// What a setting reads as: an enforced value always, else the user's own
  /// choice, else the server's default, else null (the app's default).
  Object? _resolve(String key, Object? stored) {
    final managed = _managed[key];
    if (managed == null) return stored;
    if (managed.enforced) return managed.value;
    return stored ?? managed.value;
  }

  Object? _cached(String key) => _resolve(key, _memory[key]);

  Future<Object?> _readResolved(String key) async =>
      _resolve(key, await _read(key));

  Future<DefaultStartPage> defaultStartPage() async {
    final raw = await _readResolved(defaultStartPageKey);
    return DefaultStartPage.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached start page. Valid once
  /// [defaultStartPage] has resolved at least once.
  DefaultStartPage get defaultStartPageSync =>
      DefaultStartPage.fromValue(_cached(defaultStartPageKey) as String?);

  Future<void> setDefaultStartPage(DefaultStartPage page) async {
    await _write(defaultStartPageKey, page.value);
    notifyListeners();
  }

  Future<HomeScreenStyle> homeScreenStyle() async {
    final raw = await _readResolved(homeScreenStyleKey);
    return HomeScreenStyle.fromValue(raw as String?);
  }

  /// The style from the in-memory cache, or null before [homeScreenStyle]
  /// (or [setHomeScreenStyle]) has run once.
  HomeScreenStyle? get homeScreenStyleCached =>
      _memory.containsKey(homeScreenStyleKey)
      ? HomeScreenStyle.fromValue(_cached(homeScreenStyleKey) as String?)
      : null;

  Future<void> setHomeScreenStyle(HomeScreenStyle style) async {
    await _write(homeScreenStyleKey, style.value);
    notifyListeners();
  }

  /// Whether touch layouts (phone/tablet) show a swipeable spotlight
  /// carousel at the top of Home. Separate from [homeScreenStyle], which only
  /// TV/desktop read. Defaults off.
  Future<bool> mobileHomeSpotlight() async {
    final raw = await _readResolved(mobileHomeSpotlightKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached carousel setting.
  bool get mobileHomeSpotlightSync =>
      (_cached(mobileHomeSpotlightKey) as bool?) ?? false;

  Future<void> setMobileHomeSpotlight(bool enabled) async {
    await _write(mobileHomeSpotlightKey, enabled);
    notifyListeners();
  }

  Future<NavLayout> navLayout() async =>
      NavLayout.fromJson(_resolveNavLayout(await _read(navLayoutKey)));

  /// The layout from the in-memory cache. `main()` reads [navLayout] before
  /// the first frame, so the nav and Home never paint the default order first.
  NavLayout get navLayoutSync =>
      NavLayout.fromJson(_resolveNavLayout(_memory[navLayoutKey]));

  Future<void> setNavLayout(NavLayout layout) async {
    await _write(navLayoutKey, layout.toJson());
    notifyListeners();
  }

  Future<LiveTvLayout> liveTvLayout() async {
    final raw = await _readResolved(liveTvLayoutKey);
    return LiveTvLayout.fromValue(raw as String?);
  }

  /// Whether a Live TV layout has ever been persisted via this service.
  /// Used to gate one-time migration of the legacy per-viewer layout
  /// preference into this shared store.
  Future<bool> hasLiveTvLayout() async =>
      (await _read(liveTvLayoutKey)) != null;

  /// Synchronous access to the in-memory cached layout. Use after the service
  /// has been loaded or when a [notifyListeners] rebuild is imminent.
  LiveTvLayout get liveTvLayoutSync =>
      LiveTvLayout.fromValue(_cached(liveTvLayoutKey) as String?);

  Future<void> setLiveTvLayout(LiveTvLayout layout) async {
    await _write(liveTvLayoutKey, layout.value);
    notifyListeners();
  }

  Future<MediaBrowseLayout> mediaBrowseLayout() async {
    final raw = await _readResolved(mediaBrowseLayoutKey);
    return MediaBrowseLayout.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached Movies and Series layout,
  /// preloaded by `main()`.
  MediaBrowseLayout get mediaBrowseLayoutSync =>
      MediaBrowseLayout.fromValue(_cached(mediaBrowseLayoutKey) as String?);

  Future<void> setMediaBrowseLayout(MediaBrowseLayout layout) async {
    await _write(mediaBrowseLayoutKey, layout.value);
    notifyListeners();
  }

  Future<EpgStartView> epgStartView() async {
    final raw = await _readResolved(epgStartViewKey);
    return EpgStartView.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached EPG start view.
  EpgStartView get epgStartViewSync =>
      EpgStartView.fromValue(_cached(epgStartViewKey) as String?);

  Future<void> setEpgStartView(EpgStartView view) async {
    await _write(epgStartViewKey, view.value);
    notifyListeners();
  }

  Future<EpgPreviewPlayback> epgPreviewPlayback() async {
    final raw = await _readResolved(epgPreviewPlaybackKey);
    return EpgPreviewPlayback.fromValue(raw as String?);
  }

  Future<void> setEpgPreviewPlayback(EpgPreviewPlayback mode) async {
    await _write(epgPreviewPlaybackKey, mode.value);
    notifyListeners();
  }

  Future<GuideSyncIndicator> guideSyncIndicator() async {
    final raw = await _readResolved(guideSyncIndicatorKey);
    return GuideSyncIndicator.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached guide sync indicator mode.
  GuideSyncIndicator get guideSyncIndicatorSync =>
      GuideSyncIndicator.fromValue(_cached(guideSyncIndicatorKey) as String?);

  Future<void> setGuideSyncIndicator(GuideSyncIndicator mode) async {
    await _write(guideSyncIndicatorKey, mode.value);
    notifyListeners();
  }

  /// How long the guide cursor must rest on a live programme before
  /// [EpgPreviewPlayback.pauseToPlay] starts it.
  Future<Duration> epgPreviewDelay() async {
    final raw = await _readResolved(epgPreviewDelayKey);
    final seconds = raw is num && raw > 0
        ? raw.toInt()
        : defaultEpgPreviewDelaySeconds;
    return Duration(seconds: seconds);
  }

  Future<void> setEpgPreviewDelay(Duration delay) async {
    await _write(epgPreviewDelayKey, delay.inSeconds);
    notifyListeners();
  }

  Future<ChannelColumnLayout> channelColumnLayout() async {
    final raw = await _readResolved(channelColumnLayoutKey);
    return ChannelColumnLayout.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached channel column layout.
  ChannelColumnLayout get channelColumnLayoutSync =>
      ChannelColumnLayout.fromValue(_cached(channelColumnLayoutKey) as String?);

  Future<void> setChannelColumnLayout(ChannelColumnLayout layout) async {
    await _write(channelColumnLayoutKey, layout.value);
    notifyListeners();
  }

  /// Whether native mpv desktop backends (Linux/Windows) are allowed to
  /// switch playback and the OS display into HDR mode. Defaults on, matching
  /// the always-on behavior before this setting existed.
  Future<bool> hdrEnabled() async {
    final raw = await _readResolved(hdrEnabledKey);
    return raw as bool? ?? true;
  }

  /// Synchronous access to the in-memory cached HDR setting.
  bool get hdrEnabledSync => (_cached(hdrEnabledKey) as bool?) ?? true;

  Future<void> setHdrEnabled(
    bool enabled,
  ) async {
    await _write(hdrEnabledKey, enabled);
    notifyListeners();
  }

  /// Whether the user's chosen media sort order (VOD, Series, Live TV)
  /// survives across launches. Defaults on; off resets to server order on
  /// each fresh boot of the app. Shared across every sortable screen - persisted as
  /// its own key so toggling this off doesn't clear the separately-stored
  /// [vodSortOption]/[seriesSortOption]/[liveTvSortOption], which are simply
  /// ignored until re-enabled.
  Future<bool> rememberMediaSort() async {
    final raw = await _readResolved(rememberMediaSortKey);
    return raw as bool? ?? true;
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  bool get rememberMediaSortSync =>
      (_cached(rememberMediaSortKey) as bool?) ?? true;

  Future<void> setRememberMediaSort(
    bool value,
  ) async {
    // Flipping this only changes what the next launch starts with: the
    // screens keep showing their current order, so Home must too.
    _vodBrowseOrder = vodBrowseOrder;
    _seriesBrowseOrder = seriesBrowseOrder;
    _liveTvBrowseOrder = liveTvBrowseOrder;
    await _write(rememberMediaSortKey, value);
    notifyListeners();
  }

  // What each screen was set to this session. Separate from the persisted
  // options, which are only written under [rememberMediaSort], so Home can
  // follow a screen's order with Filter Persistence off too.
  MediaBrowseOrder? _vodBrowseOrder;
  MediaBrowseOrder? _seriesBrowseOrder;
  ChannelBrowseOrder? _liveTvBrowseOrder;

  /// The order the Movies screen shows, and so its Home row.
  MediaBrowseOrder get vodBrowseOrder =>
      _vodBrowseOrder ??
      (
        sort: rememberMediaSortSync
            ? vodSortOptionSync
            : MediaSortOption.defaultOrder,
        favoritesFirst: !rememberMediaSortSync || vodFavoritesFirstSync,
      );

  void setVodBrowseOrder(MediaBrowseOrder order) {
    _vodBrowseOrder = order;
    notifyListeners();
  }

  /// The order the Series screen shows, and so its Home row.
  MediaBrowseOrder get seriesBrowseOrder =>
      _seriesBrowseOrder ??
      (
        sort: rememberMediaSortSync
            ? seriesSortOptionSync
            : MediaSortOption.defaultOrder,
        favoritesFirst: !rememberMediaSortSync || seriesFavoritesFirstSync,
      );

  void setSeriesBrowseOrder(MediaBrowseOrder order) {
    _seriesBrowseOrder = order;
    notifyListeners();
  }

  /// The order the Live TV screen shows, and so its Home row.
  ChannelBrowseOrder get liveTvBrowseOrder =>
      _liveTvBrowseOrder ??
      (
        sort: rememberMediaSortSync
            ? liveTvSortOptionSync
            : ChannelSortOption.playlistOrder,
        favoritesFirst: !rememberMediaSortSync || liveTvFavoritesFirstSync,
      );

  void setLiveTvBrowseOrder(ChannelBrowseOrder order) {
    _liveTvBrowseOrder = order;
    notifyListeners();
  }

  Future<MediaSortOption> vodSortOption() async {
    final raw = await _readResolved(vodSortOptionKey);
    return MediaSortOption.fromValue(raw as String?);
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  MediaSortOption get vodSortOptionSync =>
      MediaSortOption.fromValue(_cached(vodSortOptionKey) as String?);

  Future<void> setVodSortOption(MediaSortOption option) async {
    final order = _vodBrowseOrder;
    if (order != null) {
      _vodBrowseOrder = (sort: option, favoritesFirst: order.favoritesFirst);
    }
    await _write(vodSortOptionKey, option.value);
    notifyListeners();
  }

  Future<MediaSortOption> seriesSortOption() async {
    final raw = await _readResolved(seriesSortOptionKey);
    return MediaSortOption.fromValue(raw as String?);
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  MediaSortOption get seriesSortOptionSync =>
      MediaSortOption.fromValue(_cached(seriesSortOptionKey) as String?);

  Future<void> setSeriesSortOption(MediaSortOption option) async {
    final order = _seriesBrowseOrder;
    if (order != null) {
      _seriesBrowseOrder = (sort: option, favoritesFirst: order.favoritesFirst);
    }
    await _write(seriesSortOptionKey, option.value);
    notifyListeners();
  }

  Future<ChannelSortOption> liveTvSortOption() async {
    final raw = await _readResolved(liveTvSortOptionKey);
    return ChannelSortOption.fromValue(raw as String?);
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  ChannelSortOption get liveTvSortOptionSync =>
      ChannelSortOption.fromValue(_cached(liveTvSortOptionKey) as String?);

  Future<void> setLiveTvSortOption(ChannelSortOption option) async {
    final order = _liveTvBrowseOrder;
    if (order != null) {
      _liveTvBrowseOrder = (sort: option, favoritesFirst: order.favoritesFirst);
    }
    await _write(liveTvSortOptionKey, option.value);
    notifyListeners();
  }

  /// Whether favorited movies sort ahead of everything else in the VOD grid
  /// (each half keeping the active [vodSortOption]). Defaults on. Like the
  /// sort options, only read/written by the screen while [rememberMediaSort]
  /// is on - otherwise every launch starts back at this default.
  Future<bool> vodFavoritesFirst() async {
    final raw = await _readResolved(vodFavoritesFirstKey);
    return raw as bool? ?? true;
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  bool get vodFavoritesFirstSync =>
      (_cached(vodFavoritesFirstKey) as bool?) ?? true;

  Future<void> setVodFavoritesFirst(
    bool value,
  ) async {
    final order = _vodBrowseOrder;
    if (order != null) {
      _vodBrowseOrder = (sort: order.sort, favoritesFirst: value);
    }
    await _write(vodFavoritesFirstKey, value);
    notifyListeners();
  }

  /// Series counterpart of [vodFavoritesFirst], stored independently.
  Future<bool> seriesFavoritesFirst() async {
    final raw = await _readResolved(seriesFavoritesFirstKey);
    return raw as bool? ?? true;
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  bool get seriesFavoritesFirstSync =>
      (_cached(seriesFavoritesFirstKey) as bool?) ?? true;

  Future<void> setSeriesFavoritesFirst(
    bool value,
  ) async {
    final order = _seriesBrowseOrder;
    if (order != null) {
      _seriesBrowseOrder = (sort: order.sort, favoritesFirst: value);
    }
    await _write(seriesFavoritesFirstKey, value);
    notifyListeners();
  }

  /// Live TV counterpart of [vodFavoritesFirst], stored independently.
  Future<bool> liveTvFavoritesFirst() async {
    final raw = await _readResolved(liveTvFavoritesFirstKey);
    return raw as bool? ?? true;
  }

  /// Synchronous accessor - see [hdrEnabledSync].
  bool get liveTvFavoritesFirstSync =>
      (_cached(liveTvFavoritesFirstKey) as bool?) ?? true;

  Future<void> setLiveTvFavoritesFirst(
    bool value,
  ) async {
    final order = _liveTvBrowseOrder;
    if (order != null) {
      _liveTvBrowseOrder = (sort: order.sort, favoritesFirst: value);
    }
    await _write(liveTvFavoritesFirstKey, value);
    notifyListeners();
  }

  /// Whether the Windows/Android backends may switch the display to a
  /// refresh rate matching the source frame rate when playback starts (the
  /// classic "24Hz mode" home-theater feature). Defaults off on those two
  /// platforms: the display mode change briefly blanks/flashes the screen.
  /// Defaults **on** for tvOS, since its `AVDisplayManager`-driven refresh
  /// matching shipped unconditionally before this setting existed -- this
  /// keeps existing tvOS users' behavior unchanged now that it's a real
  /// toggle. Ignored on every other platform.
  Future<bool> matchRefreshRate() async {
    final raw = await _readResolved(matchRefreshRateKey);
    return raw as bool? ?? _defaultMatchRefreshRate;
  }

  /// Synchronous access to the in-memory cached refresh-rate-match setting.
  bool get matchRefreshRateSync =>
      (_cached(matchRefreshRateKey) as bool?) ?? _defaultMatchRefreshRate;

  static bool get _defaultMatchRefreshRate => HostPlatform.isTvOS;

  Future<void> setMatchRefreshRate(
    bool enabled,
  ) async {
    await _write(matchRefreshRateKey, enabled);
    notifyListeners();
  }

  /// Whether the player's controls show which backend is playing and why it
  /// fell back. For troubleshooting, so off by default.
  Future<bool> showPlaybackDiagnostics() async {
    final raw = await _readResolved(showPlaybackDiagnosticsKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached diagnostics setting.
  bool get showPlaybackDiagnosticsSync =>
      (_cached(showPlaybackDiagnosticsKey) as bool?) ?? false;

  Future<void> setShowPlaybackDiagnostics(
    bool enabled,
  ) async {
    await _write(showPlaybackDiagnosticsKey, enabled);
    notifyListeners();
  }

  /// See [VodPlayerPreference]. Only offered on Android.
  Future<VodPlayerPreference> vodPlayer() async {
    final raw = await _readResolved(vodPlayerKey);
    return VodPlayerPreference.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached player preference.
  VodPlayerPreference get vodPlayerSync =>
      VodPlayerPreference.fromValue(_cached(vodPlayerKey) as String?);

  Future<void> setVodPlayer(VodPlayerPreference preference) async {
    await _write(vodPlayerKey, preference.value);
    notifyListeners();
  }

  /// Whether the mpv backends deinterlace video (mpv's `deinterlace=auto`,
  /// which filters only frames flagged interlaced, e.g. 1080i/576i live
  /// channels). Defaults off: the filter costs CPU. ExoPlayer and AVKit have
  /// no filter chain and ignore it.
  Future<bool> deinterlace() async {
    final raw = await _readResolved(deinterlaceKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached deinterlace setting.
  bool get deinterlaceSync => (_cached(deinterlaceKey) as bool?) ?? false;

  Future<void> setDeinterlace(
    bool enabled,
  ) async {
    await _write(deinterlaceKey, enabled);
    notifyListeners();
  }

  /// Whether the player starts with its controls and info overlay hidden,
  /// so a stream opens on just the picture. Any key press or tap still
  /// brings the overlay up. Defaults off (the overlay shows on start).
  Future<bool> hideOverlayOnStart() async {
    final raw = await _readResolved(hideOverlayOnStartKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached hide-overlay-on-start setting.
  bool get hideOverlayOnStartSync =>
      (_cached(hideOverlayOnStartKey) as bool?) ?? false;

  Future<void> setHideOverlayOnStart(
    bool enabled,
  ) async {
    await _write(hideOverlayOnStartKey, enabled);
    notifyListeners();
  }

  /// Whether Back in the player (with its controls hidden) shrinks it to a
  /// floating window over the app instead of stopping playback. Defaults off
  /// (Back stops, as before).
  Future<bool> backMinimizesPlayer() async {
    final raw = await _readResolved(backMinimizesPlayerKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached back-minimizes-player setting.
  bool get backMinimizesPlayerSync =>
      (_cached(backMinimizesPlayerKey) as bool?) ?? false;

  Future<void> setBackMinimizesPlayer(
    bool enabled,
  ) async {
    await _write(backMinimizesPlayerKey, enabled);
    notifyListeners();
  }

  /// The subtitle style picked in the player, or null for each backend's
  /// own look (the default).
  Future<SubtitleStyle?> subtitleStyle() async =>
      SubtitleStyle.fromJson(await _read(subtitleStyleKey));

  /// Synchronous access to the in-memory cached subtitle style.
  SubtitleStyle? get subtitleStyleSync =>
      SubtitleStyle.fromJson(_memory[subtitleStyleKey]);

  /// Null goes back to each backend's own look.
  Future<void> setSubtitleStyle(SubtitleStyle? style) async {
    if (style == null) {
      _memory.remove(subtitleStyleKey);
      notifyListeners();
      await store?.delete(subtitleStyleKey);
      return;
    }
    _memory[subtitleStyleKey] = style.toJson();
    notifyListeners();
    await store?.write(subtitleStyleKey, style.toJson());
  }

  /// See [LiveUpDownKeys]. Defaults to [LiveUpDownKeys.showControls].
  Future<LiveUpDownKeys> liveUpDownKeys() async {
    final raw = await _readResolved(liveUpDownKeysKey);
    return LiveUpDownKeys.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached Up/Down setting.
  LiveUpDownKeys get liveUpDownKeysSync =>
      LiveUpDownKeys.fromValue(_cached(liveUpDownKeysKey) as String?);

  Future<void> setLiveUpDownKeys(LiveUpDownKeys mode) async {
    await _write(liveUpDownKeysKey, mode.value);
    notifyListeners();
  }

  /// Whether the mpv backends buffer a few seconds of a live stream before
  /// it starts moving (mpv's `cache-pause-initial`). Defaults off: it adds
  /// those seconds to every channel change. Resuming after a stall always
  /// waits for the same headroom, with or without this. ExoPlayer and AVKit
  /// ignore it.
  Future<bool> prebufferLive() async {
    final raw = await _readResolved(prebufferLiveKey);
    return raw as bool? ?? false;
  }

  /// Synchronous access to the in-memory cached live pre-buffer setting.
  bool get prebufferLiveSync => (_cached(prebufferLiveKey) as bool?) ?? false;

  Future<void> setPrebufferLive(
    bool enabled,
  ) async {
    await _write(prebufferLiveKey, enabled);
    notifyListeners();
  }

  /// Whether the macOS mpv player outputs up to 5.1 PCM over HDMI, for a
  /// surround receiver, instead of the system's safe default layout. Defaults
  /// off. Other platforms hide it.
  Future<bool> surroundSound() async =>
      (await _readResolved(surroundSoundKey) as bool?) ?? false;

  bool get surroundSoundSync => (_cached(surroundSoundKey) as bool?) ?? false;

  Future<void> setSurroundSound(bool enabled) async {
    await _write(surroundSoundKey, enabled);
    notifyListeners();
  }

  /// Whether, with [surroundSound] on, the macOS mpv player sends Dolby
  /// Digital and DTS to the receiver undecoded. Defaults off: the receiver
  /// then owns the volume, and not every HDMI output passes them through.
  Future<bool> audioPassthrough() async =>
      (await _readResolved(audioPassthroughKey) as bool?) ?? false;

  bool get audioPassthroughSync =>
      (_cached(audioPassthroughKey) as bool?) ?? false;

  Future<void> setAudioPassthrough(bool enabled) async {
    await _write(audioPassthroughKey, enabled);
    notifyListeners();
  }

  /// Whether the player keeps playing audio after the app goes to the
  /// background (lock screen, home screen, CarPlay). Defaults on for Android
  /// and iOS, where leaving the player already drops into picture-in-picture
  /// and this adds the system media controls alongside it. Only phones and
  /// tablets act on it (see PlayerScreen); off, leaving the app pauses
  /// playback until the user comes back.
  Future<bool> backgroundAudio() async {
    final raw = await _readResolved(backgroundAudioKey);
    return raw as bool? ?? _defaultBackgroundAudio;
  }

  /// Synchronous access to the in-memory cached background audio setting.
  bool get backgroundAudioSync =>
      (_cached(backgroundAudioKey) as bool?) ?? _defaultBackgroundAudio;

  static bool get _defaultBackgroundAudio =>
      HostPlatform.isAndroid || HostPlatform.isIOS;

  Future<void> setBackgroundAudio(
    bool enabled,
  ) async {
    await _write(backgroundAudioKey, enabled);
    notifyListeners();
  }

  /// Whether Continue Watching (Up Next included) goes on the Android TV
  /// home screen, as the app's own row and in the shared Watch Next row (see
  /// `android_home_screen_bridge.dart`).
  Future<bool> androidHomeWatchNext() async {
    final raw = await _readResolved(androidHomeWatchNextKey);
    return raw as bool? ?? true;
  }

  Future<void> setAndroidHomeWatchNext(bool enabled) async {
    await _write(androidHomeWatchNextKey, enabled);
    notifyListeners();
  }

  /// Whether the app adds its "On Now" channel (the Live TV lineup and
  /// what's airing on it) to the Android TV home screen.
  Future<bool> androidHomeOnNow() async {
    final raw = await _readResolved(androidHomeOnNowKey);
    return raw as bool? ?? true;
  }

  Future<void> setAndroidHomeOnNow(bool enabled) async {
    await _write(androidHomeOnNowKey, enabled);
    notifyListeners();
  }

  /// Whether the app adds a Sports channel (today's games, as Home's Sports
  /// row lists them) to the Android TV home screen.
  Future<bool> androidHomeSports() async {
    final raw = await _readResolved(androidHomeSportsKey);
    return raw as bool? ?? true;
  }

  Future<void> setAndroidHomeSports(bool enabled) async {
    await _write(androidHomeSportsKey, enabled);
    notifyListeners();
  }

  /// Last persisted desktop window geometry (Windows/macOS/Linux only), or
  /// null if the window has never been moved/resized on this install. Stored
  /// as `{x, y, width, height, maximized}` so a cold launch can reopen where
  /// the user left off.
  Future<WindowBounds?> windowBounds() async {
    final raw = await _read(windowBoundsKey);
    return WindowBounds.fromJson(raw);
  }

  Future<void> setWindowBounds(WindowBounds bounds) async {
    await _write(windowBoundsKey, bounds.toJson());
  }

  Future<OptimizeFor> optimizeFor() async {
    final raw = await _read(optimizeForKey);
    return OptimizeFor.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached optimize-for setting.
  OptimizeFor get optimizeForSync =>
      OptimizeFor.fromValue(_memory[optimizeForKey] as String?);

  Future<void> setOptimizeFor(OptimizeFor value) async {
    await _write(optimizeForKey, value.value);
    notifyListeners();
  }

  Future<AppFontSize> fontSize() async {
    final raw = await _read(fontSizeKey);
    return AppFontSize.fromValue(raw as String?);
  }

  /// The persisted font size, or null if the user has never chosen one. See
  /// [fontSizeSyncOrNull] for why this differs from [fontSize].
  Future<AppFontSize?> fontSizeOrNull() async {
    final raw = await _read(fontSizeKey);
    return raw == null ? null : AppFontSize.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached font size setting.
  AppFontSize get fontSizeSync =>
      AppFontSize.fromValue(_memory[fontSizeKey] as String?);

  /// Synchronous access to the persisted font size, or null if the user has
  /// never chosen one. Lets callers apply a device-specific default (e.g. TV
  /// defaults to [AppFontSize.large]) only on first launch, instead of the
  /// fixed [AppFontSize.normal] fallback [fontSizeSync] always returns.
  /// Only meaningful after [fontSize] has been awaited at least once (see the
  /// preload in `main.dart`) - before that the key is simply absent from the
  /// in-memory cache and this also returns null.
  AppFontSize? get fontSizeSyncOrNull {
    final raw = _memory[fontSizeKey] as String?;
    return raw == null ? null : AppFontSize.fromValue(raw);
  }

  Future<void> setFontSize(AppFontSize value) async {
    await _write(fontSizeKey, value.value);
    notifyListeners();
  }

  Future<PosterSize> posterSize() async {
    final raw = await _readResolved(posterSizeKey);
    return PosterSize.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached poster size, preloaded by
  /// `main()`.
  PosterSize get posterSizeSync =>
      PosterSize.fromValue(_cached(posterSizeKey) as String?);

  Future<void> setPosterSize(PosterSize value) async {
    await _write(posterSizeKey, value.value);
    notifyListeners();
  }

  Future<AppPalette> colorPalette() async {
    final raw = await _readResolved(colorPaletteKey);
    return AppPalette.fromValue(raw as String?);
  }

  /// Synchronous access to the in-memory cached color palette.
  AppPalette get colorPaletteSync =>
      AppPalette.fromValue(_cached(colorPaletteKey) as String?);

  Future<void> setColorPalette(AppPalette value) async {
    await _write(colorPaletteKey, value.value);
    notifyListeners();
  }

  /// Whether the D-pad navigation "click" sound plays on TV/desktop focus
  /// changes. Defaults on, matching the always-on behavior before this
  /// setting existed. Ignored on touch devices, which never play it.
  Future<bool> navigationSoundEnabled() async {
    final raw = await _readResolved(navigationSoundEnabledKey);
    return raw as bool? ?? true;
  }

  /// Synchronous access to the in-memory cached navigation sound setting.
  bool get navigationSoundEnabledSync =>
      (_cached(navigationSoundEnabledKey) as bool?) ?? true;

  Future<void> setNavigationSoundEnabled(
    bool enabled,
  ) async {
    await _write(navigationSoundEnabledKey, enabled);
    notifyListeners();
  }

  /// Desktop-only app playback volume (independent of system volume),
  /// applied as the default for every new stream and on launch. Defaults to
  /// full volume, matching today's behavior before this setting existed.
  Future<double> volume() async {
    final raw = await _read(volumeKey);
    return (raw as num?)?.toDouble() ?? 1.0;
  }

  /// Synchronous access to the in-memory cached volume setting.
  double get volumeSync => (_memory[volumeKey] as num?)?.toDouble() ?? 1.0;

  Future<void> setVolume(double value) async {
    await _write(volumeKey, value.clamp(0.0, 1.0));
    notifyListeners();
  }

  Future<Object?> _read(String key) async {
    final store = this.store;
    if (store == null) return _memory[key];
    final value = await store.read(key);
    _memory[key] = value;
    return value;
  }

  Future<void> _write(String key, Object? value) async {
    _memory[key] = value;
    await store?.write(key, value);
  }
}

/// Persisted desktop window geometry. Position/size are in logical pixels as
/// reported by `window_manager`; [maximized] takes precedence on restore.
@immutable
class WindowBounds {
  const WindowBounds({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.maximized,
  });

  final double x;
  final double y;
  final double width;
  final double height;
  final bool maximized;

  static WindowBounds? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final width = (raw['width'] as num?)?.toDouble();
    final height = (raw['height'] as num?)?.toDouble();
    final x = (raw['x'] as num?)?.toDouble();
    final y = (raw['y'] as num?)?.toDouble();
    if (width == null || height == null || x == null || y == null) return null;
    // Guard against absurd or degenerate saved sizes (e.g. a minimized window
    // that reported a near-zero rect) so restore never opens an unusable frame.
    if (width < 400 || height < 300 || width > 20000 || height > 20000) {
      return null;
    }
    return WindowBounds(
      x: x,
      y: y,
      width: width,
      height: height,
      maximized: raw['maximized'] == true,
    );
  }

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'maximized': maximized,
  };
}
