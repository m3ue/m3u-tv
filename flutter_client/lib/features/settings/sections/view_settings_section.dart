import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:m3u_tv/app/app_shell.dart' show DeviceType;
import 'package:m3u_tv/features/settings/sections/color_theme_page.dart';
import 'package:m3u_tv/features/settings/sections/nav_layout_page.dart';
import 'package:m3u_tv/features/settings/settings_ui.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/shared/host_platform.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Appearance settings sub-page (layout, display, filters)
// ---------------------------------------------------------------------------

class ViewSettingsSection extends StatefulWidget {
  const ViewSettingsSection({
    super.key,
    required this.service,
    this.deviceType,
    this.onHandleTopLevelBack,
  });

  final ViewSettingsService service;
  final DeviceType? deviceType;
  final bool Function()? onHandleTopLevelBack;

  @override
  State<ViewSettingsSection> createState() => _ViewSettingsSectionState();
}

class _ViewSettingsSectionState extends State<ViewSettingsSection> {
  LiveTvLayout _liveTvLayout = LiveTvLayout.list;
  EpgStartView _epgStartView = EpgStartView.currentTime;
  EpgPreviewPlayback _epgPreviewPlayback = EpgPreviewPlayback.off;
  GuideSyncIndicator _guideSyncIndicator = GuideSyncIndicator.compact;
  Duration _epgPreviewDelay = const Duration(
    seconds: ViewSettingsService.defaultEpgPreviewDelaySeconds,
  );
  ChannelColumnLayout _channelColumnLayout = ChannelColumnLayout.logoOnly;
  MediaBrowseLayout _mediaBrowseLayout = MediaBrowseLayout.list;
  PosterSize _posterSize = PosterSize.large;
  bool _rememberMediaSort = true;
  DefaultStartPage _defaultStartPage = DefaultStartPage.home;
  HomeScreenStyle _homeScreenStyle = HomeScreenStyle.rich;
  bool _mobileHomeSpotlight = false;
  bool _navigationSoundEnabled = true;
  OptimizeFor _optimizeFor = OptimizeFor.quality;
  AppFontSize _fontSize = AppFontSize.normal;
  bool _androidHomeWatchNext = true;
  bool _androidHomeOnNow = true;
  bool _androidHomeSports = true;

  // Only Android TV has the home screen rows these fill.
  bool get _showAndroidHomeScreen =>
      HostPlatform.isAndroid && widget.deviceType == DeviceType.tv;

  // The navigation click sound only ever plays on TV/desktop (see main.dart);
  // hide the toggle where it would have no effect.
  bool get _showNavigationSoundToggle =>
      widget.deviceType == DeviceType.tv ||
      widget.deviceType == DeviceType.desktop;

  // The guide's preview panel only exists on TV/desktop (touch devices open a
  // details sheet instead), and the preview player is a native one, so web
  // has nothing to play it with.
  bool get _showEpgPreviewPlayback => !kIsWeb && _showNavigationSoundToggle;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_refresh);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    widget.service.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final layout = await widget.service.liveTvLayout();
    final startView = await widget.service.epgStartView();
    final epgPreviewPlayback = await widget.service.epgPreviewPlayback();
    final epgPreviewDelay = await widget.service.epgPreviewDelay();
    final guideSyncIndicator = await widget.service.guideSyncIndicator();
    final channelColumnLayout = await widget.service.channelColumnLayout();
    final mediaBrowseLayout = await widget.service.mediaBrowseLayout();
    final posterSize = await widget.service.posterSize();
    final rememberMediaSort = await widget.service.rememberMediaSort();
    final defaultStartPage = await widget.service.defaultStartPage();
    final homeScreenStyle = await widget.service.homeScreenStyle();
    final mobileHomeSpotlight = await widget.service.mobileHomeSpotlight();
    final navigationSoundEnabled = await widget.service
        .navigationSoundEnabled();
    final optimizeFor = await widget.service.optimizeFor();
    final storedFontSize = await widget.service.fontSizeOrNull();
    final androidHomeWatchNext = await widget.service.androidHomeWatchNext();
    final androidHomeOnNow = await widget.service.androidHomeOnNow();
    final androidHomeSports = await widget.service.androidHomeSports();
    final fontSize = AppFontSize.resolveDefault(
      stored: storedFontSize,
      isTv: widget.deviceType == DeviceType.tv,
    );
    if (!mounted) return;
    setState(() {
      _liveTvLayout = layout;
      _epgStartView = startView;
      _epgPreviewPlayback = epgPreviewPlayback;
      _epgPreviewDelay = epgPreviewDelay;
      _guideSyncIndicator = guideSyncIndicator;
      _channelColumnLayout = channelColumnLayout;
      _mediaBrowseLayout = mediaBrowseLayout;
      _posterSize = posterSize;
      _rememberMediaSort = rememberMediaSort;
      _defaultStartPage = defaultStartPage;
      _homeScreenStyle = homeScreenStyle;
      _mobileHomeSpotlight = mobileHomeSpotlight;
      _navigationSoundEnabled = navigationSoundEnabled;
      _optimizeFor = optimizeFor;
      _fontSize = fontSize;
      _androidHomeWatchNext = androidHomeWatchNext;
      _androidHomeOnNow = androidHomeOnNow;
      _androidHomeSports = androidHomeSports;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(l.settingsSectionLayout),
        SettingsGroup(
          children: [
            SettingsRow(
              title: l.settingsDefaultStartPage,
              locked: widget.service.isEnforced(
                ViewSettingsService.defaultStartPageKey,
              ),
              subtitle: _startPageLabel(l, _defaultStartPage),
              icon: Icons.home_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<DefaultStartPage>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsDefaultStartPage,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _defaultStartPage,
                  options: [
                    for (final page in DefaultStartPage.values)
                      SettingsPickerOption(
                        value: page,
                        label: _startPageLabel(l, page),
                      ),
                  ],
                  onSelected: widget.service.setDefaultStartPage,
                ),
              ),
            ),
            // The rich Home's spotlight follows D-pad/mouse focus, which touch
            // layouts don't have; they get the swipeable carousel instead.
            if (_showNavigationSoundToggle)
              SettingsRow(
                title: l.settingsHomeScreenStyle,
                locked: widget.service.isEnforced(
                  ViewSettingsService.homeScreenStyleKey,
                ),
                subtitle: _homeScreenStyleLabel(l, _homeScreenStyle),
                icon: Icons.dashboard_outlined,
                trailing: const SettingsChevron(),
                onTap: () => unawaited(
                  pushSettingsPicker<HomeScreenStyle>(
                    context,
                    title: (context) =>
                        AppLocalizations.of(context).settingsHomeScreenStyle,
                    onBack: widget.onHandleTopLevelBack,
                    selected: _homeScreenStyle,
                    options: [
                      for (final style in HomeScreenStyle.values)
                        SettingsPickerOption(
                          value: style,
                          label: _homeScreenStyleLabel(l, style),
                        ),
                    ],
                    onSelected: widget.service.setHomeScreenStyle,
                  ),
                ),
              )
            else
              SettingsSwitchRow(
                title: l.settingsMobileHomeSpotlight,
                locked: widget.service.isEnforced(
                  ViewSettingsService.mobileHomeSpotlightKey,
                ),
                subtitle: l.settingsMobileHomeSpotlightSubtitle,
                icon: Icons.view_carousel_outlined,
                value: _mobileHomeSpotlight,
                onChanged: widget.service.setMobileHomeSpotlight,
              ),
            SettingsRow(
              title: l.settingsNavLayout,
              subtitle: l.settingsNavLayoutSubtitle,
              icon: Icons.low_priority,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsSubpageFullHeight<void>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsNavLayout,
                  onBack: widget.onHandleTopLevelBack,
                  builder: (_) => NavLayoutPage(
                    service: widget.service,
                    usesRemote: _showNavigationSoundToggle,
                  ),
                ),
              ),
            ),
            // Touch layouts already stack the filter above the grid.
            if (_showNavigationSoundToggle)
              SettingsRow(
                title: l.settingsMediaBrowseLayout,
                subtitle: _mediaBrowseLayoutLabel(l, _mediaBrowseLayout),
                icon: Icons.movie_outlined,
                trailing: const SettingsChevron(),
                onTap: () => unawaited(
                  pushSettingsPicker<MediaBrowseLayout>(
                    context,
                    title: (context) =>
                        AppLocalizations.of(context).settingsMediaBrowseLayout,
                    onBack: widget.onHandleTopLevelBack,
                    selected: _mediaBrowseLayout,
                    options: [
                      for (final layout in MediaBrowseLayout.values)
                        SettingsPickerOption(
                          value: layout,
                          label: _mediaBrowseLayoutLabel(l, layout),
                        ),
                    ],
                    onSelected: widget.service.setMediaBrowseLayout,
                  ),
                ),
              ),
            SettingsRow(
              title: l.settingsPosterSize,
              subtitle: _posterSizeLabel(l, _posterSize),
              icon: Icons.grid_view_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<PosterSize>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsPosterSize,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _posterSize,
                  options: [
                    for (final size in PosterSize.values)
                      SettingsPickerOption(
                        value: size,
                        label: _posterSizeLabel(l, size),
                      ),
                  ],
                  onSelected: widget.service.setPosterSize,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsLiveTvLayout,
              locked: widget.service.isEnforced(
                ViewSettingsService.liveTvLayoutKey,
              ),
              subtitle: _liveTvLayoutLabel(l, _liveTvLayout),
              icon: Icons.view_list_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<LiveTvLayout>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsLiveTvLayout,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _liveTvLayout,
                  options: [
                    SettingsPickerOption(
                      value: LiveTvLayout.list,
                      label: l.settingsLiveTvLayoutList,
                    ),
                    SettingsPickerOption(
                      value: LiveTvLayout.grid,
                      label: l.settingsLiveTvLayoutGrid,
                    ),
                    SettingsPickerOption(
                      value: LiveTvLayout.timeline,
                      label: l.settingsLiveTvLayoutTimeline,
                    ),
                  ],
                  onSelected: widget.service.setLiveTvLayout,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsLiveTvChannelColumn,
              locked: widget.service.isEnforced(
                ViewSettingsService.channelColumnLayoutKey,
              ),
              subtitle: _channelColumnLabel(l, _channelColumnLayout),
              icon: Icons.view_column_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<ChannelColumnLayout>(
                  context,
                  title: (context) => AppLocalizations.of(
                    context,
                  ).settingsLiveTvChannelColumn,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _channelColumnLayout,
                  options: [
                    SettingsPickerOption(
                      value: ChannelColumnLayout.logoAndTitle,
                      label: l.settingsLiveTvChannelColumnLogoTitle,
                    ),
                    SettingsPickerOption(
                      value: ChannelColumnLayout.logoOnly,
                      label: l.settingsLiveTvChannelColumnLogoOnly,
                    ),
                    SettingsPickerOption(
                      value: ChannelColumnLayout.titleOnly,
                      label: l.settingsLiveTvChannelColumnTitleOnly,
                    ),
                  ],
                  onSelected: widget.service.setChannelColumnLayout,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsEpgStartView,
              locked: widget.service.isEnforced(
                ViewSettingsService.epgStartViewKey,
              ),
              subtitle: _epgStartViewLabel(l, _epgStartView),
              icon: Icons.calendar_view_day_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<EpgStartView>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsEpgStartView,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _epgStartView,
                  options: [
                    SettingsPickerOption(
                      value: EpgStartView.currentTime,
                      label: l.settingsEpgStartViewCurrentTime,
                    ),
                    SettingsPickerOption(
                      value: EpgStartView.primeTime,
                      label: l.settingsEpgStartViewPrimeTime,
                    ),
                  ],
                  onSelected: widget.service.setEpgStartView,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsGuideSyncIndicator,
              locked: widget.service.isEnforced(
                ViewSettingsService.guideSyncIndicatorKey,
              ),
              subtitle: _guideSyncIndicatorLabel(l, _guideSyncIndicator),
              icon: Icons.sync,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<GuideSyncIndicator>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsGuideSyncIndicator,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _guideSyncIndicator,
                  options: [
                    for (final mode in GuideSyncIndicator.values)
                      SettingsPickerOption(
                        value: mode,
                        label: _guideSyncIndicatorLabel(l, mode),
                      ),
                  ],
                  onSelected: widget.service.setGuideSyncIndicator,
                ),
              ),
            ),
            if (_showEpgPreviewPlayback)
              SettingsRow(
                title: l.settingsEpgPreviewPlayback,
                locked: widget.service.isEnforced(
                  ViewSettingsService.epgPreviewPlaybackKey,
                ),
                subtitle: _epgPreviewPlaybackLabel(l, _epgPreviewPlayback),
                icon: Icons.smart_display_outlined,
                trailing: const SettingsChevron(),
                onTap: () => unawaited(
                  pushSettingsPicker<EpgPreviewPlayback>(
                    context,
                    title: (context) =>
                        AppLocalizations.of(context).settingsEpgPreviewPlayback,
                    onBack: widget.onHandleTopLevelBack,
                    selected: _epgPreviewPlayback,
                    options: [
                      for (final mode in EpgPreviewPlayback.values)
                        SettingsPickerOption(
                          value: mode,
                          label: _epgPreviewPlaybackLabel(l, mode),
                        ),
                    ],
                    onSelected: widget.service.setEpgPreviewPlayback,
                  ),
                ),
              ),
            if (_showEpgPreviewPlayback &&
                _epgPreviewPlayback == EpgPreviewPlayback.pauseToPlay)
              SettingsRow(
                title: l.settingsEpgPreviewDelay,
                locked: widget.service.isEnforced(
                  ViewSettingsService.epgPreviewDelayKey,
                ),
                subtitle: l.settingsEpgPreviewDelaySeconds(
                  _epgPreviewDelay.inSeconds,
                ),
                icon: Icons.timer_outlined,
                trailing: const SettingsChevron(),
                onTap: () => unawaited(
                  pushSettingsPicker<int>(
                    context,
                    title: (context) =>
                        AppLocalizations.of(context).settingsEpgPreviewDelay,
                    onBack: widget.onHandleTopLevelBack,
                    selected: _epgPreviewDelay.inSeconds,
                    options: [
                      for (final seconds
                          in ViewSettingsService.epgPreviewDelayOptions)
                        SettingsPickerOption(
                          value: seconds,
                          label: l.settingsEpgPreviewDelaySeconds(seconds),
                        ),
                    ],
                    onSelected: (seconds) => unawaited(
                      widget.service.setEpgPreviewDelay(
                        Duration(seconds: seconds),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),

        SettingsSectionHeader(l.settingsSectionDisplay),
        SettingsGroup(
          children: [
            if (_showNavigationSoundToggle)
              SettingsSwitchRow(
                title: l.settingsNavigationSound,
                locked: widget.service.isEnforced(
                  ViewSettingsService.navigationSoundEnabledKey,
                ),
                subtitle: l.settingsNavigationSoundHint,
                icon: Icons.volume_up_outlined,
                value: _navigationSoundEnabled,
                onChanged: widget.service.setNavigationSoundEnabled,
              ),
            SettingsRow(
              title: l.settingsOptimizeFor,
              subtitle: _optimizeForLabel(l, _optimizeFor),
              icon: Icons.tune,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<OptimizeFor>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsOptimizeFor,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _optimizeFor,
                  options: [
                    SettingsPickerOption(
                      value: OptimizeFor.quality,
                      label: l.settingsOptimizeForQuality,
                    ),
                    SettingsPickerOption(
                      value: OptimizeFor.speed,
                      label: l.settingsOptimizeForSpeed,
                    ),
                  ],
                  onSelected: widget.service.setOptimizeFor,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsFontSize,
              subtitle: _fontSizeLabel(l, _fontSize),
              icon: Icons.format_size,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsPicker<AppFontSize>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsFontSize,
                  onBack: widget.onHandleTopLevelBack,
                  selected: _fontSize,
                  options: [
                    SettingsPickerOption(
                      value: AppFontSize.verySmall,
                      label: l.settingsFontSizeVerySmall,
                    ),
                    SettingsPickerOption(
                      value: AppFontSize.small,
                      label: l.settingsFontSizeSmall,
                    ),
                    SettingsPickerOption(
                      value: AppFontSize.normal,
                      label: l.settingsFontSizeNormal,
                      icon: Icons.smartphone,
                    ),
                    SettingsPickerOption(
                      value: AppFontSize.large,
                      label: l.settingsFontSizeLarge,
                    ),
                    SettingsPickerOption(
                      value: AppFontSize.veryLarge,
                      label: l.settingsFontSizeVeryLarge,
                      icon: Icons.tv,
                    ),
                  ],
                  onSelected: widget.service.setFontSize,
                ),
              ),
            ),
            SettingsRow(
              title: l.settingsColorTheme,
              locked: widget.service.isEnforced(
                ViewSettingsService.colorPaletteKey,
              ),
              subtitle: colorPaletteLabel(
                l,
                widget.service.colorPaletteSync,
              ),
              icon: Icons.palette_outlined,
              trailing: const SettingsChevron(),
              onTap: () => unawaited(
                pushSettingsSubpageFullHeight<void>(
                  context,
                  title: (context) =>
                      AppLocalizations.of(context).settingsColorTheme,
                  onBack: widget.onHandleTopLevelBack,
                  padBody: false,
                  builder: (_) => ColorThemePage(service: widget.service),
                ),
              ),
            ),
          ],
        ),

        if (_showAndroidHomeScreen) ...[
          SettingsSectionHeader(l.settingsSectionAndroidHomeScreen),
          SettingsGroup(
            children: [
              SettingsSwitchRow(
                title: l.settingsAndroidHomeWatchNext,
                locked: widget.service.isEnforced(
                  ViewSettingsService.androidHomeWatchNextKey,
                ),
                subtitle: l.settingsAndroidHomeWatchNextHint,
                icon: Icons.play_circle_outline,
                value: _androidHomeWatchNext,
                onChanged: widget.service.setAndroidHomeWatchNext,
              ),
              SettingsSwitchRow(
                title: l.settingsAndroidHomeOnNow,
                locked: widget.service.isEnforced(
                  ViewSettingsService.androidHomeOnNowKey,
                ),
                subtitle: l.settingsAndroidHomeOnNowHint,
                icon: Icons.live_tv_outlined,
                value: _androidHomeOnNow,
                onChanged: widget.service.setAndroidHomeOnNow,
              ),
              SettingsSwitchRow(
                title: l.settingsAndroidHomeSports,
                locked: widget.service.isEnforced(
                  ViewSettingsService.androidHomeSportsKey,
                ),
                subtitle: l.settingsAndroidHomeSportsHint,
                icon: Icons.stadium_outlined,
                value: _androidHomeSports,
                onChanged: widget.service.setAndroidHomeSports,
              ),
            ],
          ),
        ],

        SettingsSectionHeader(l.settingsSectionFilters),
        SettingsGroup(
          children: [
            SettingsSwitchRow(
              title: l.settingsFilterPersistence,
              locked: widget.service.isEnforced(
                ViewSettingsService.rememberMediaSortKey,
              ),
              subtitle: _rememberMediaSort
                  ? l.settingsFilterPersistenceRemember
                  : l.settingsFilterPersistenceReset,
              icon: Icons.filter_alt_outlined,
              value: _rememberMediaSort,
              onChanged: widget.service.setRememberMediaSort,
            ),
          ],
        ),
      ],
    );
  }
}

String _startPageLabel(AppLocalizations l, DefaultStartPage page) =>
    switch (page) {
      DefaultStartPage.home => l.navHome,
      DefaultStartPage.search => l.navSearch,
      DefaultStartPage.liveTv => l.navLiveTv,
      DefaultStartPage.sports => l.navSports,
      DefaultStartPage.movies => l.navVod,
      DefaultStartPage.series => l.navSeries,
    };

String _homeScreenStyleLabel(AppLocalizations l, HomeScreenStyle style) =>
    switch (style) {
      HomeScreenStyle.simplified => l.settingsHomeScreenStyleSimplified,
      HomeScreenStyle.rich => l.settingsHomeScreenStyleRich,
    };

String _liveTvLayoutLabel(AppLocalizations l, LiveTvLayout layout) =>
    switch (layout) {
      LiveTvLayout.list => l.settingsLiveTvLayoutList,
      LiveTvLayout.grid => l.settingsLiveTvLayoutGrid,
      LiveTvLayout.timeline => l.settingsLiveTvLayoutTimeline,
    };

String _posterSizeLabel(AppLocalizations l, PosterSize size) => switch (size) {
  PosterSize.large => l.settingsPosterSizeLarge,
  PosterSize.normal => l.settingsPosterSizeNormal,
  PosterSize.compact => l.settingsPosterSizeCompact,
};

String _mediaBrowseLayoutLabel(AppLocalizations l, MediaBrowseLayout layout) =>
    switch (layout) {
      MediaBrowseLayout.list => l.settingsMediaBrowseLayoutList,
      MediaBrowseLayout.rows => l.settingsMediaBrowseLayoutRows,
    };

String _channelColumnLabel(AppLocalizations l, ChannelColumnLayout layout) =>
    switch (layout) {
      ChannelColumnLayout.logoAndTitle =>
        l.settingsLiveTvChannelColumnLogoTitle,
      ChannelColumnLayout.logoOnly => l.settingsLiveTvChannelColumnLogoOnly,
      ChannelColumnLayout.titleOnly => l.settingsLiveTvChannelColumnTitleOnly,
    };

String _epgStartViewLabel(AppLocalizations l, EpgStartView view) =>
    switch (view) {
      EpgStartView.currentTime => l.settingsEpgStartViewCurrentTime,
      EpgStartView.primeTime => l.settingsEpgStartViewPrimeTime,
    };

String _epgPreviewPlaybackLabel(
  AppLocalizations l,
  EpgPreviewPlayback mode,
) => switch (mode) {
  EpgPreviewPlayback.off => l.settingsEpgPreviewPlaybackOff,
  EpgPreviewPlayback.pauseToPlay => l.settingsEpgPreviewPlaybackPauseToPlay,
  EpgPreviewPlayback.clickToPreview =>
    l.settingsEpgPreviewPlaybackClickToPreview,
};

String _guideSyncIndicatorLabel(
  AppLocalizations l,
  GuideSyncIndicator mode,
) => switch (mode) {
  GuideSyncIndicator.full => l.settingsGuideSyncIndicatorFull,
  GuideSyncIndicator.compact => l.settingsGuideSyncIndicatorCompact,
  GuideSyncIndicator.off => l.settingsGuideSyncIndicatorOff,
};

String _optimizeForLabel(AppLocalizations l, OptimizeFor optimizeFor) =>
    switch (optimizeFor) {
      OptimizeFor.quality => l.settingsOptimizeForQuality,
      OptimizeFor.speed => l.settingsOptimizeForSpeed,
    };

String _fontSizeLabel(AppLocalizations l, AppFontSize fontSize) =>
    switch (fontSize) {
      AppFontSize.verySmall => l.settingsFontSizeVerySmall,
      AppFontSize.small => l.settingsFontSizeSmall,
      AppFontSize.normal => l.settingsFontSizeNormal,
      AppFontSize.large => l.settingsFontSizeLarge,
      AppFontSize.veryLarge => l.settingsFontSizeVeryLarge,
    };
