// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navLiveTv => 'Live TV';

  @override
  String get navVod => 'Movies';

  @override
  String get navSeries => 'Series';

  @override
  String get navDvr => 'DVR';

  @override
  String get navRequests => 'Requests';

  @override
  String get navNotifications => 'Notifications';

  @override
  String get navSettings => 'Settings';

  @override
  String get navNowPlaying => 'Now Playing';

  @override
  String get navMore => 'More';

  @override
  String get notificationsDesktopOpen => 'Open';

  @override
  String get appBackToExit => 'Press back again to exit';

  @override
  String get appDeepLinkNotFoundTitle => 'Couldn\'t open link';

  @override
  String get appDeepLinkNotFoundBody =>
      'This channel or title isn\'t in your current playlist.';

  @override
  String get appRecordingScheduling => 'Recording is being scheduled…';

  @override
  String appRecordingScheduled(String title) {
    return 'Recording scheduled: $title';
  }

  @override
  String appRecordingFailed(String error) {
    return 'Could not schedule recording: $error';
  }

  @override
  String get appNotConfigured => 'Please connect to your service in Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get unknown => 'Unknown';

  @override
  String get admin => 'Admin';

  @override
  String get mediaCategoryFilterButton => 'Filter';

  @override
  String get mediaCategorySortButton => 'Sort';

  @override
  String get mediaCategoryFilterScreenTitle => 'Categories';

  @override
  String get liveTvViewModeList => 'List';

  @override
  String get liveTvViewModeGrid => 'Grid';

  @override
  String get liveTvViewModeEpg => 'EPG';

  @override
  String get liveTvSearchHint => 'Search...';

  @override
  String get liveTvUpcomingAirings => 'Upcoming';

  @override
  String get liveTvSearchFilterAll => 'All';

  @override
  String get liveTvShowResultsLoading => 'Searching shows…';

  @override
  String get liveTvOnNow => 'On Now';

  @override
  String liveTvAiringUntil(String time) {
    return 'Until $time';
  }

  @override
  String liveTvAiringTomorrow(String time) {
    return 'Tomorrow $time';
  }

  @override
  String liveTvMoreAirings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
      one: '+1 more',
    );
    return '$_temp0';
  }

  @override
  String get liveTvNoChannels => 'No channels available';

  @override
  String get liveTvAllChannels => 'All Channels';

  @override
  String get liveTvFavorites => '★ Favorites';

  @override
  String get liveTvNoProgram => 'No program info';

  @override
  String get liveTvNext => 'NEXT';

  @override
  String get liveTvRecord => 'Record';

  @override
  String get liveTvRecording => 'Recording';

  @override
  String get liveTvFavorite => 'Favorite';

  @override
  String get liveTvRemoveFavorite => 'Remove favorite';

  @override
  String get liveTvCatchupShows => 'Catchup shows';

  @override
  String get catchupShowsEmpty => 'No catchup shows available';

  @override
  String get catchupShowsLoading => 'Loading catchup shows…';

  @override
  String get liveTvAddMultiview => 'Add to Multiview';

  @override
  String get liveTvRemoveMultiview => 'Remove from Multiview';

  @override
  String get liveTvMultiviewFull => 'Multiview is full (9 streams max)';

  @override
  String get multiviewTitle => 'Multiview';

  @override
  String get multiviewEmpty =>
      'No streams - long-press a channel in Live TV and choose Add to Multiview';

  @override
  String get multiviewMove => 'Move';

  @override
  String get multiviewOpenFullscreen => 'Open Fullscreen';

  @override
  String get multiviewMakeFeatured => 'Make Featured';

  @override
  String get multiviewPictureInPicture => 'Picture-in-Picture';

  @override
  String get multiviewBackToGrid => 'Back to Grid';

  @override
  String get multiviewMute => 'Mute';

  @override
  String get multiviewUnmute => 'Unmute';

  @override
  String get multiviewRemove => 'Remove from Multiview';

  @override
  String get multiviewRetry => 'Couldn\'t play - select to retry';

  @override
  String get multiviewCurrentSelection => 'Current selection';

  @override
  String get multiviewNew => 'New multiview…';

  @override
  String get multiviewSaveSelection => 'Save current selection…';

  @override
  String get multiviewSaveTo => 'Save to a multiview…';

  @override
  String multiviewEdit(String name) {
    return 'Edit $name';
  }

  @override
  String get multiviewName => 'Name';

  @override
  String get multiviewNameTaken =>
      'You already have a multiview with this name';

  @override
  String get multiviewRename => 'Rename';

  @override
  String get multiviewDelete => 'Delete';

  @override
  String multiviewDeleteConfirm(String name) {
    return 'Delete $name?';
  }

  @override
  String multiviewChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return '$_temp0';
  }

  @override
  String get multiviewUnavailableChannel => 'Unavailable channel';

  @override
  String multiviewMoveUp(String channel) {
    return 'Move $channel up';
  }

  @override
  String get multiviewNoneAvailable =>
      'None of this multiview\'s channels are available';

  @override
  String get multiviewManageTitle => 'Manage Multiview';

  @override
  String get multiviewClearAll => 'Clear All';

  @override
  String multiviewRemoveChannel(String channel) {
    return 'Remove $channel';
  }

  @override
  String get close => 'Close';

  @override
  String get catchupBadgeAvailable => 'Catchup available';

  @override
  String catchupBadgeAvailableDays(int days) {
    return 'Catchup available: ${days}d';
  }

  @override
  String get catchupProgramReplayable => 'Catchup replay available';

  @override
  String get epgPreviousDay => 'Previous day';

  @override
  String get epgNow => 'Now';

  @override
  String get epgNextDay => 'Next day';

  @override
  String get epgChannels => 'CHANNELS';

  @override
  String get epgNoData => 'No EPG data';

  @override
  String get epgProgramScheduledToRecord => 'Scheduled to record';

  @override
  String get epgProgramCurrentlyRecording => 'Currently recording';

  @override
  String get epgToday => 'Today';

  @override
  String get epgTomorrow => 'Tomorrow';

  @override
  String get epgYesterday => 'Yesterday';

  @override
  String get epgLiveBadge => 'LIVE';

  @override
  String get epgReplayBadge => 'REPLAY';

  @override
  String get epgBadgeNew => 'NEW';

  @override
  String get epgBadgePremiere => 'PREMIERE';

  @override
  String get epgBadgeRepeat => 'REPEAT';

  @override
  String epgSeasonEpisode(int season, int episode) {
    return 'S$season E$episode';
  }

  @override
  String epgSeasonNumber(int season) {
    return 'Season $season';
  }

  @override
  String epgEpisodeNumber(int episode) {
    return 'Episode $episode';
  }

  @override
  String epgDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String epgDurationHours(int hours) {
    return '$hours h';
  }

  @override
  String epgDurationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String epgTimeLeft(String duration) {
    return '$duration left';
  }

  @override
  String epgStartsIn(String duration) {
    return 'Starts in $duration';
  }

  @override
  String get epgEnded => 'Ended';

  @override
  String get epgWatchLive => 'Watch live';

  @override
  String get epgPreview => 'Preview';

  @override
  String get epgWatchReplay => 'Watch replay';

  @override
  String get epgMoreOptions => 'More options';

  @override
  String get epgKeyOk => 'OK';

  @override
  String get epgKeyHoldOk => 'Hold OK';

  @override
  String epgSweepCompactLabel(int percent) {
    return 'Guide $percent%';
  }

  @override
  String get epgSweepLoadingTitle => 'Loading program guide';

  @override
  String epgSweepLoadingBody(int loaded, int total) {
    return '$loaded of $total channels';
  }

  @override
  String get playerGoBack => 'Go back';

  @override
  String get playerResumeWatching => 'Resume Watching';

  @override
  String get playerContinue => 'Continue';

  @override
  String playerFromTime(String time) {
    return 'From $time';
  }

  @override
  String get playerStartFromBeginning => 'Start from Beginning';

  @override
  String get playerWatchLive => 'Watch Live';

  @override
  String get dvrRecordingInProgress => 'Recording in Progress';

  @override
  String get dvrFinishing => 'Finishing recording…';

  @override
  String get dvrStreamStopped => 'Playback of this recording stopped.';

  @override
  String get playerPlay => 'Play';

  @override
  String get playerResume => 'Resume';

  @override
  String get playerClearProgress => 'Clear progress';

  @override
  String get playerProgressCleared => 'Progress cleared';

  @override
  String get playerSkipPreviousTooltip => 'Previous channel';

  @override
  String get playerSkipNextTooltip => 'Next channel';

  @override
  String get playerEpisodesTooltip => 'Episodes';

  @override
  String get playerEpisodePickerTitle => 'Episodes';

  @override
  String get playerNowPlayingMovie => 'Movie';

  @override
  String get playerNowPlayingSeries => 'Series';

  @override
  String playerNowPlayingSeasonEpisode(int season, int episode) {
    return 'S$season · E$episode';
  }

  @override
  String get playerCommercialSkipped => 'Skipped commercial';

  @override
  String get playerSkipCommercial => 'Skip commercial';

  @override
  String get playerSkipCredits => 'Skip Credits';

  @override
  String get playerSkipIntro => 'Skip Intro';

  @override
  String get playerUpNext => 'Up next';

  @override
  String playerEndsAt(String time) {
    return 'Ends at $time';
  }

  @override
  String get playerUpNextPlay => 'Play next';

  @override
  String get playerUpNextDismiss => 'Dismiss';

  @override
  String get playerLiveStreamEnded => 'Stream ended';

  @override
  String get playerReturningToMenu => 'Returning to the menu…';

  @override
  String get playerLoadingStream => 'Loading stream…';

  @override
  String get searchHint => 'Search live TV, movies, and series...';

  @override
  String get searchSectionLiveTv => 'Live TV';

  @override
  String get searchSectionMovies => 'Movies';

  @override
  String get searchSectionSeries => 'Series';

  @override
  String get searchSectionRecordings => 'Recordings';

  @override
  String get vodSearchHint => 'Search...';

  @override
  String get seriesSearchHint => 'Search...';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsGeneralSubtitle => 'Language, connection, and account';

  @override
  String get settingsIntegrations => 'Integrations';

  @override
  String get settingsIntegrationsSubtitle => 'SIMKL, TheIntroDB, and more';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsAppearanceSubtitle => 'Layout, EPG, and display';

  @override
  String get settingsPlayback => 'Playback';

  @override
  String get settingsPlaybackSubtitle => 'Player, proxy, and DVR';

  @override
  String get settingsReleaseNotesSubtitle => 'See what\'s new in this version';

  @override
  String get settingsSectionLanguageRegion => 'Language & Region';

  @override
  String get settingsSectionLayout => 'Layout';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionAndroidHomeScreen => 'Android TV home screen';

  @override
  String get settingsAndroidHomeWatchNext => 'Continue Watching';

  @override
  String get settingsAndroidHomeWatchNextHint =>
      'Show Continue Watching, Up Next episodes included, as an M3U TV row on the home screen and in its Watch Next row, with progress bars.';

  @override
  String get settingsAndroidHomeOnNow => 'On Now channel';

  @override
  String get settingsAndroidHomeOnNowHint =>
      'Add a home screen row of your Live TV channels and what\'s airing on them, in your Live TV sort order. Kept up to date while the app is closed.';

  @override
  String get settingsAndroidHomeSports => 'Sports channel';

  @override
  String get settingsAndroidHomeSportsHint =>
      'Add a home screen row of today\'s games that your channels carry, as Home\'s Sports row lists them.';

  @override
  String get settingsSectionFilters => 'Filters';

  @override
  String get settingsSectionStreaming => 'Streaming';

  @override
  String get settingsSectionLiveTv => 'Live TV';

  @override
  String get settingsSectionServices => 'Services';

  @override
  String get settingsIntroDb => 'TheIntroDB';

  @override
  String get settingsIntroDbSubtitle =>
      'Show Skip Intro and Skip Credits prompts using community timestamps';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System language';

  @override
  String get settingsLangEnglish => 'English';

  @override
  String get settingsLangGerman => 'German';

  @override
  String get settingsLangSpanish => 'Spanish';

  @override
  String get settingsLangFrench => 'French';

  @override
  String get settingsLangChinese => 'Chinese (Simplified)';

  @override
  String get settingsConnection => 'Connection';

  @override
  String get settingsStatusConnected => 'Connected';

  @override
  String get settingsStatusUnavailable => 'Unavailable';

  @override
  String get settingsStatusLabel => 'Status';

  @override
  String get settingsSourceLabel => 'Source';

  @override
  String get settingsServerTimezone => 'Server Timezone';

  @override
  String get settingsLastError => 'Last error';

  @override
  String get settingsRetryConnection => 'Retry connection';

  @override
  String get settingsEditServer => 'Edit server settings';

  @override
  String get settingsActiveViewer => 'Active Viewer';

  @override
  String get settingsClearCacheConfirm => 'Clear & Refresh';

  @override
  String get settingsCacheCleared =>
      'Cache cleared. Content is refreshing in the background.';

  @override
  String get settingsClearCacheEpgHint =>
      'The current guide stays visible while it reloads';

  @override
  String get settingsClearCacheImagesHint =>
      'Posters and logos reload as you browse';

  @override
  String get settingsEpgCacheCleared =>
      'Guide data is refreshing in the background.';

  @override
  String get settingsImageCacheCleared => 'Image cache cleared.';

  @override
  String get settingsCacheSubtitle =>
      'Cached content loads instantly. Data refreshes automatically in the background.';

  @override
  String get settingsStorage => 'Storage';

  @override
  String get settingsStorageSubtitle => 'Cached playlists, guide and artwork';

  @override
  String get settingsStorageTotal => 'Total';

  @override
  String get settingsStorageGuide => 'Guide';

  @override
  String get settingsStorageArtwork => 'Artwork';

  @override
  String get settingsStorageCalculating => 'Calculating...';

  @override
  String get settingsStorageUnavailable => 'Unavailable';

  @override
  String settingsStorageItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageNotStored => 'Not stored on this device';

  @override
  String get settingsStorageKeepPlaylists => 'Playlists kept on this device';

  @override
  String settingsStorageKeepPlaylistsValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count most recent',
      one: 'Only the active playlist',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageClearPlaylistTitle => 'Clear stored content?';

  @override
  String settingsStorageClearPlaylistBody(String name) {
    return '$name\'s channels, movies, series and guide are removed from this device. They download again the next time you switch to it.';
  }

  @override
  String settingsStorageClearActiveBody(String name) {
    return '$name\'s channels, movies and series are removed and downloaded again now.';
  }

  @override
  String get settingsStorageClear => 'Clear';

  @override
  String get settingsStorageCleared => 'Stored content cleared.';

  @override
  String get settingsStorageGuideData => 'Guide data';

  @override
  String settingsStorageProgrammes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString programmes',
      one: '1 programme',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageClearGuideTitle => 'Refresh guide data?';

  @override
  String get settingsStorageArtworkCache => 'Artwork cache';

  @override
  String get settingsStorageClearArtworkTitle => 'Clear artwork?';

  @override
  String get settingsStorageClearAll => 'Clear everything';

  @override
  String get settingsStorageClearAllBody =>
      'Your other playlists\' stored content and all artwork are removed. The active playlist\'s channels, movies, series and guide download again now.';

  @override
  String get settingsEpgRefreshInterval => 'EPG refresh interval';

  @override
  String settingsEpgDurationMinutes(int count) {
    return '$count min';
  }

  @override
  String get settingsEpgDurationHour => '1 hour';

  @override
  String settingsEpgDurationHours(int count) {
    return '$count hours';
  }

  @override
  String get settingsManageViewers => 'Manage Viewers';

  @override
  String get settingsAddViewer => 'Add New Viewer';

  @override
  String get settingsSwitchViewer => 'Switch Viewer';

  @override
  String get settingsViewerNameLabel => 'Viewer name';

  @override
  String get settingsCreate => 'Create';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsProxyPlayback => 'Proxy Playback';

  @override
  String get settingsProxyPlaybackSubtitle =>
      'Stream through the m3u-editor proxy with an optional transcoding profile for this device.';

  @override
  String get settingsProxyUse => 'Use proxy';

  @override
  String get settingsProxyForced =>
      'The proxy is enabled at the playlist level and cannot be turned off.';

  @override
  String get settingsProxyLiveProfile => 'Live transcoding profile';

  @override
  String get settingsProxyVodProfile => 'VOD & Series transcoding profile';

  @override
  String get settingsProxyProfileDefault => 'Default';

  @override
  String get settingsProxyProfileDirect => 'Direct (no transcoding)';

  @override
  String get settingsProxyNoProfiles =>
      'No transcoding profiles available — streams use the direct proxy.';

  @override
  String get settingsDvr => 'DVR';

  @override
  String get settingsDvrSubtitle => 'Settings for recorded content playback.';

  @override
  String get settingsComskip => 'Commercial Skipping';

  @override
  String get settingsComskipSubtitle =>
      'Controls how the player reacts to commercial breaks detected in DVR recordings.';

  @override
  String get settingsComskipAutoSkip => 'Auto-skip commercials';

  @override
  String get settingsParentalControls => 'Parental controls';

  @override
  String get settingsParentalControlsSubtitle =>
      'Hide chosen categories behind a PIN';

  @override
  String get settingsParentalControlsEnabled => 'Lock categories with a PIN';

  @override
  String get settingsParentalControlsEnabledHint =>
      'Locked categories are hidden everywhere in the app until the PIN is entered.';

  @override
  String get settingsParentalControlsChangePin => 'Change PIN';

  @override
  String get settingsParentalControlsAutoLockAdult =>
      'Lock adult categories automatically';

  @override
  String get settingsParentalControlsAutoLockAdultHint =>
      'Categories named like 18+, XXX or Adults, new ones included';

  @override
  String get settingsParentalControlsShowLocked => 'Show locked content';

  @override
  String get settingsParentalControlsShowLockedHint =>
      'Locks again when you leave the app or after 30 minutes without use';

  @override
  String get settingsParentalControlsLockedCategories => 'Locked categories';

  @override
  String settingsParentalControlsLockedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString locked',
      one: '1 locked',
      zero: 'None locked',
    );
    return '$_temp0';
  }

  @override
  String get settingsParentalControlsAutoLocked => 'Locked automatically';

  @override
  String get settingsParentalControlsNoCategories =>
      'No categories in this playlist';

  @override
  String get settingsParentalPinEnter => 'Enter PIN';

  @override
  String get settingsParentalPinChoose => 'Choose a PIN';

  @override
  String get settingsParentalPinRepeat => 'Repeat the PIN';

  @override
  String get settingsParentalPinHint => '4 to 8 digits';

  @override
  String get settingsParentalPinWrong => 'Wrong PIN';

  @override
  String get settingsParentalPinMismatch => 'The PINs don\'t match';

  @override
  String get settingsParentalPinSubmit => 'OK';

  @override
  String settingsParentalPinLockedOut(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Too many wrong PINs. Try again in $minutes minutes.',
      one: 'Too many wrong PINs. Try again in 1 minute.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDisconnectTitle => 'Disconnect?';

  @override
  String get settingsDisconnectBody =>
      'You will be signed out and will need to re-enter your credentials to reconnect.';

  @override
  String get settingsDisconnectConfirm => 'Disconnect';

  @override
  String get settingsPlaylists => 'Playlists';

  @override
  String get settingsPlaylistActive => 'Active playlist';

  @override
  String get settingsAddPlaylist => 'Add Playlist';

  @override
  String get settingsSwitchPlaylist => 'Switch to Playlist';

  @override
  String get settingsRenamePlaylist => 'Rename Playlist';

  @override
  String get settingsRemovePlaylist => 'Remove Playlist';

  @override
  String get settingsRemovePlaylistTitle => 'Remove playlist?';

  @override
  String settingsRemovePlaylistBody(String name) {
    return '$name will be removed from this device. You can add it again at any time.';
  }

  @override
  String get settingsDisconnectBodyOtherPlaylists =>
      'You will be signed out of this playlist and it will be removed from this device. Your other saved playlists stay available to reconnect.';

  @override
  String get settingsPlaylistNameLabel => 'Name';

  @override
  String get settingsSave => 'Save';

  @override
  String settingsSwitchPlaylistFailed(String error) {
    return 'Couldn\'t switch playlists: $error';
  }

  @override
  String get settingsTabSaved => 'Saved';

  @override
  String get settingsSavedPlaylistsTitle => 'Saved Playlists';

  @override
  String get settingsSavedPlaylistsSubtitle =>
      'Reconnect to a playlist saved on this device, or add a new one from Pair or Sign In.';

  @override
  String get settingsApp => 'App';

  @override
  String get settingsAppVersion => 'Version';

  @override
  String get settingsAppUpdateStatus => 'Update';

  @override
  String get settingsAppVersionChecking => 'Checking for updates…';

  @override
  String get settingsAppUpToDate => 'Up to date';

  @override
  String settingsAppUpdateAvailable(String version) {
    return 'Update available: $version';
  }

  @override
  String get settingsAppUpdateNoticeTitle => 'App update available';

  @override
  String settingsAppUpdateNoticeBody(String version) {
    return 'Version $version is ready to install.';
  }

  @override
  String get appUpdateTitle => 'Update M3U TV';

  @override
  String get appUpdateInstall => 'Install update';

  @override
  String appUpdateNoticeInstallBody(String version) {
    return 'Version $version is ready. Select to download and install it.';
  }

  @override
  String get appUpdatePermissionMessage =>
      'To update itself, M3U TV needs permission to install apps. Open settings, allow M3U TV to install unknown apps, then come back here.';

  @override
  String get appUpdateOpenSettings => 'Open settings';

  @override
  String appUpdateDownloading(String version) {
    return 'Downloading version $version...';
  }

  @override
  String appUpdateProgress(String received, String total) {
    return '$received of $total MB';
  }

  @override
  String appUpdateProgressUnknown(String received) {
    return '$received MB';
  }

  @override
  String get appUpdateConfirm =>
      'Confirm the update when Android asks. M3U TV will close while it installs; open it again to use the new version.';

  @override
  String get appUpdateRetry => 'Try again';

  @override
  String get appUpdateDownloadFailed =>
      'The download failed. Check your connection and try again.';

  @override
  String get appUpdateChecksumFailed =>
      'The download didn\'t match the published checksum, so it was discarded. Try again.';

  @override
  String get appUpdateCancelled => 'The update was cancelled.';

  @override
  String get appUpdateConflict =>
      'Android won\'t update this copy of M3U TV in place because it was installed from a different source (such as Google Play). Uninstall it, then install the latest version from GitHub.';

  @override
  String get appUpdateStorage =>
      'There isn\'t enough free space to install the update.';

  @override
  String appUpdateInstallFailed(String reason) {
    return 'The update couldn\'t be installed: $reason';
  }

  @override
  String get settingsAppScanQr => 'Scan to open on your phone';

  @override
  String get settingsReleaseNotesTab => 'What\'s New';

  @override
  String get settingsReleaseNotesLoading => 'Loading release notes…';

  @override
  String get settingsReleaseNotesError =>
      'Couldn\'t load release notes. Check your connection and try again.';

  @override
  String get settingsReleaseNotesRetry => 'Retry';

  @override
  String get settingsReleaseNotesCurrentBadge => 'Current';

  @override
  String get settingsReleaseNotesNewBadge => 'New';

  @override
  String settingsReleaseNotesYouAreOn(String version) {
    return 'You\'re on $version';
  }

  @override
  String settingsReleaseNotesNewerCount(int count) {
    return '$count newer';
  }

  @override
  String get settingsReleaseNotesUpToDate => 'You\'re on the latest version';

  @override
  String get settingsReleaseNotesNoneForVersion => 'No notes for this release.';

  @override
  String get settingsReleaseNotesSelectVersion => 'Select a version';

  @override
  String settingsReleaseNotesFeatureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count features',
      one: '1 feature',
    );
    return '$_temp0';
  }

  @override
  String settingsReleaseNotesFixCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fixes',
      one: '1 fix',
    );
    return '$_temp0';
  }

  @override
  String get settingsReleaseNotesOlder => 'Older version';

  @override
  String get settingsReleaseNotesNewer => 'Newer version';

  @override
  String get settingsReleaseNotesHintVersions => 'Change version';

  @override
  String get settingsReleaseNotesHintScroll => 'Scroll';

  @override
  String get settingsFillAllFields => 'Please fill in all fields';

  @override
  String get settingsConnectionSettings => 'Connection Settings';

  @override
  String get settingsConnectionSettingsSubtitle =>
      'Enter your Xtream codes details';

  @override
  String get settingsConnectionSettingsHelp =>
      'Use the playlist Xtream connection details from m3u-editor, not your m3u-editor web login. You need the server URL, Xtream username and Xtream password.';

  @override
  String get settingsServerUrl => 'Server URL';

  @override
  String get settingsServerUrlLocked => 'Using this app\'s own server';

  @override
  String get settingsUsername => 'Username';

  @override
  String get settingsPassword => 'Password';

  @override
  String get settingsConnect => 'Connect';

  @override
  String get settingsPairWithCode => 'Pair with code';

  @override
  String get settingsTabPair => 'Pair';

  @override
  String get settingsTabSignIn => 'Sign In';

  @override
  String get settingsPairTabSubtitle =>
      'Enter your server address, then pair this TV using a code.';

  @override
  String get pairingEnterServerFirst => 'Enter your server URL first';

  @override
  String get pairingErrorGeneric =>
      'Pairing failed or the code expired. Please try again.';

  @override
  String get pairingScanQr => 'Scan to open the pairing page on your phone';

  @override
  String get pairingCopyCode => 'Copy code';

  @override
  String get pairingCodeCopied => 'Copied';

  @override
  String get pairingOpenBrowser => 'Open in browser';

  @override
  String get pairingPendingGoTo => 'On your phone or computer, go to:';

  @override
  String get pairingPendingEnterCode => 'Pairing code:';

  @override
  String get pairingPendingWaiting => 'Waiting for approval…';

  @override
  String get homeContinueWatching => 'Continue Watching';

  @override
  String get homeNoContinueWatching => 'No Continue Watching available';

  @override
  String get homeViewAll => 'View All';

  @override
  String homeContinueWatchingMoreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
      one: '+1 more',
    );
    return '$_temp0';
  }

  @override
  String get homeUpNext => 'Up next';

  @override
  String get homeScreenOnNowChannel => 'On Now';

  @override
  String homeScreenOnNowDescription(String channel, String start, String end) {
    return '$channel · $start - $end';
  }

  @override
  String get continueWatchingItemUnavailable =>
      'This item is no longer available';

  @override
  String get homeNoLiveTv => 'No Live TV available';

  @override
  String get homeFavoriteChannels => 'Favorite Channels';

  @override
  String get homeNoFavoriteChannels => 'No favorite channels available';

  @override
  String get homeNoMovies => 'No Movies available';

  @override
  String get homeMovie => 'Movie';

  @override
  String get homeBrowseLiveTv => 'Browse every channel';

  @override
  String get homeBrowseSports =>
      'Every game from your leagues, with live scores';

  @override
  String homeSportsStartsAt(String time) {
    return 'Starts $time';
  }

  @override
  String homeSportsOnChannels(String channels) {
    return 'On $channels';
  }

  @override
  String get homeBrowseMovies => 'Browse every movie';

  @override
  String get homeBrowseSeries => 'Browse every series';

  @override
  String homeBrowseCategory(String category) {
    return 'Everything in $category';
  }

  @override
  String get homeNothingToShow => 'Nothing to show yet';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsTabNotifications => 'Notifications';

  @override
  String get notificationsTabChannelSettings => 'Channel Settings';

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notificationsEmpty => 'No notifications yet';

  @override
  String get notificationsEmptyFiltered =>
      'No notifications for your subscribed channels';

  @override
  String get notificationsChannelSubscriptions => 'Channel subscriptions';

  @override
  String get notificationsChannelSubtitle =>
      'Select which channels you want to receive. Leave all unselected to receive everything.';

  @override
  String get notificationsAllChannels => 'All channels';

  @override
  String get notificationsNoChannels =>
      'No channels seen yet — they appear here as notifications arrive.';

  @override
  String get notificationsJustNow => 'just now';

  @override
  String notificationsMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String notificationsHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String notificationsDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String notificationsReceivedAt(String time) {
    return 'Received $time';
  }

  @override
  String notificationsReadAt(String time) {
    return 'Read $time';
  }

  @override
  String get homeNoSeries => 'No Series available';

  @override
  String get homeDvrRecordings => 'DVR Recordings';

  @override
  String get homeDvrRecordingsBrowse =>
      'Browse completed and in-progress recordings';

  @override
  String homeSeason(int number) {
    return 'Season $number';
  }

  @override
  String get seriesSeasons => 'Seasons';

  @override
  String get seriesCast => 'Cast';

  @override
  String get relatedTitle => 'Related';

  @override
  String seriesEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String seriesPlayEpisode(int season, int episode) {
    return 'Play S${season}E$episode';
  }

  @override
  String seriesResumeEpisode(int season, int episode) {
    return 'Resume S${season}E$episode';
  }

  @override
  String get seriesMarkWatched => 'Mark watched';

  @override
  String get seriesMarkUnwatched => 'Mark unwatched';

  @override
  String get seriesMarkedWatched => 'Marked as watched';

  @override
  String get seriesMarkedUnwatched => 'Marked as unwatched';

  @override
  String get seriesMarkSyncFailed => 'Couldn\'t sync watched status';

  @override
  String seriesMarkSeasonPrompt(int number) {
    return 'Update the watched status for every episode in Season $number?';
  }

  @override
  String get traktWatchHistory => 'Watch History';

  @override
  String get traktWatchHistorySubtitle =>
      'Sync your watch history with Trakt to track progress across apps and services.';

  @override
  String get traktNotConfigured =>
      'Trakt client credentials are not configured.';

  @override
  String get traktNotConfiguredHint =>
      'Register an app at trakt.tv/oauth/applications and set the client ID and secret via --dart-define at build time.';

  @override
  String get traktConnectPrompt =>
      'Connect your Trakt account to automatically track what you watch.';

  @override
  String get traktConnectButton => 'Connect with Trakt';

  @override
  String get traktScanQr => 'Scan to open on your phone';

  @override
  String get traktOpenBrowser => 'Open in browser';

  @override
  String get traktPendingGoTo => 'On your phone or computer, go to:';

  @override
  String get traktPendingEnterCode => 'Then enter this code:';

  @override
  String get traktPendingWaiting => 'Waiting for authorization…';

  @override
  String get traktConnected => 'Connected to Trakt';

  @override
  String traktConnectedAs(String account) {
    return 'Connected to Trakt as $account';
  }

  @override
  String get traktDisconnectButton => 'Disconnect Trakt';

  @override
  String get traktName => 'Trakt';

  @override
  String get simklName => 'Simkl';

  @override
  String serverWatchHistoryActive(String service) {
    return 'M3U Editor sends this login\'s watch progress to $service.';
  }

  @override
  String serverWatchHistoryActiveAs(String service, String account) {
    return 'M3U Editor sends this login\'s watch progress to $service as $account.';
  }

  @override
  String serverWatchHistoryOverrideHint(String service) {
    return 'Connect here to use your own $service account on this device instead.';
  }

  @override
  String get serverWatchHistoryOverridden =>
      'This device sends its playback to the account connected here instead. Disconnect to use the server account instead.';

  @override
  String get simklConnectPrompt =>
      'Connect your Simkl account to automatically track what you watch.';

  @override
  String get simklConnectButton => 'Connect with Simkl';

  @override
  String get simklConnected => 'Connected to Simkl';

  @override
  String simklConnectedAs(String account) {
    return 'Connected to Simkl as $account';
  }

  @override
  String get simklDisconnectButton => 'Disconnect Simkl';

  @override
  String get simklNotConfigured => 'Simkl client ID is not configured.';

  @override
  String get simklNotConfiguredHint =>
      'Register an app at simkl.com/settings/developer and set the client ID via --dart-define=SIMKL_CLIENT_ID.';

  @override
  String get mdblistName => 'MDBList';

  @override
  String get mdblistConnectPrompt =>
      'Connect your MDBList account to automatically track what you watch.';

  @override
  String get mdblistConnectButton => 'Connect with MDBList';

  @override
  String get mdblistConnected => 'Connected to MDBList';

  @override
  String mdblistConnectedAs(String account) {
    return 'Connected to MDBList as $account';
  }

  @override
  String get mdblistDisconnectButton => 'Disconnect MDBList';

  @override
  String get mdblistNotConfigured => 'MDBList client ID is not configured.';

  @override
  String get mdblistNotConfiguredHint =>
      'Register an app at mdblist.com/developer and set the client ID via --dart-define=MDBLIST_CLIENT_ID.';

  @override
  String get vodAllMovies => 'All Movies';

  @override
  String get seriesAllSeries => 'All Series';

  @override
  String homeConnectedSource(String label) {
    return 'Connected source: $label';
  }

  @override
  String get searchTypeToSearch => 'Type to search';

  @override
  String get vodPlayMovie => 'Play movie';

  @override
  String get vodContinueMovie => 'Continue movie';

  @override
  String get vodCast => 'Cast';

  @override
  String get vodDirector => 'Director';

  @override
  String get vodRecorded => 'Recorded';

  @override
  String get detailDvrBadge => 'DVR';

  @override
  String get castShowAll => 'Show all cast';

  @override
  String vodTimeLeftMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes min left',
      one: '1 min left',
    );
    return '$_temp0';
  }

  @override
  String vodTimeLeftHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m left';
  }

  @override
  String get navAioStreams => 'AIOStreams';

  @override
  String get aiostreamsGetStreams => 'Get Streams';

  @override
  String get aiostreamsLoadingStreams => 'Loading streams…';

  @override
  String get aiostreamsNoStreams => 'No streams found';

  @override
  String get aiostreamsSelectStream => 'Select a stream';

  @override
  String get aiostreamsLoadMore => 'Load more';

  @override
  String get aiostreamsSearchHint => 'Search movies & series…';

  @override
  String get aiostrreamsCatalogEmpty => 'Nothing here yet';

  @override
  String get aiostreamsToggleFavorite => 'Favorite';

  @override
  String get aiostreamsMyFavorites => 'My Favorites';

  @override
  String get aiostreamsContinueWatching => 'Continue Watching';

  @override
  String get aiostreamsSearch => 'Search AIOStreams';

  @override
  String get aiostreamsSearchResults => 'Search Results';

  @override
  String get aiostreamsNoResults => 'No results found';

  @override
  String get aiostreamsSearchAll => 'All';

  @override
  String get requestsTitle => 'Requests';

  @override
  String get requestsTabSearch => 'Search';

  @override
  String get requestsTabMyRequests => 'My Requests';

  @override
  String get requestsSearchHint => 'Search...';

  @override
  String get requestsNoResults => 'No results found';

  @override
  String get requestsAlreadyAvailable => 'Already available';

  @override
  String get requestsAlreadyRequested => 'Already requested';

  @override
  String get requestsRequestButton => 'Request';

  @override
  String get requestsSeasonsHeading => 'Seasons';

  @override
  String get requestsSeasonSpecials => 'Specials';

  @override
  String get requestsSelectAllSeasons => 'Select All';

  @override
  String get requestsClearSeasons => 'Clear';

  @override
  String requestsSubmitted(String title) {
    return '\"$title\" was requested';
  }

  @override
  String requestsSubmittedPendingApproval(String title) {
    return '\"$title\" was sent for approval';
  }

  @override
  String requestsSubmitFailed(String title, String error) {
    return 'Could not request \"$title\": $error';
  }

  @override
  String get requestsMyRequestsEmpty => 'You haven\'t requested anything yet';

  @override
  String get requestsDismiss => 'Dismiss';

  @override
  String requestsDismissFailed(String error) {
    return 'Could not dismiss request: $error';
  }

  @override
  String get requestsStatusPendingApproval => 'Pending Approval';

  @override
  String get requestsStatusApproved => 'Approved';

  @override
  String get requestsStatusRejected => 'Rejected';

  @override
  String get requestsStatusCompleted => 'Completed';

  @override
  String get requestsStatusUnknown => 'Unknown';

  @override
  String get dvrRecordingsTitle => 'Recordings';

  @override
  String get dvrRecordingsSubtitle =>
      'Completed recordings and currently recording programmes';

  @override
  String get dvrNoRecordings => 'No DVR recordings available';

  @override
  String get dvrNotConfigured => 'Please connect to your service in Settings';

  @override
  String get dvrCancel => 'Cancel';

  @override
  String get dvrDelete => 'Delete';

  @override
  String dvrStopTitle(String title) {
    return 'Stop recording — $title';
  }

  @override
  String get dvrStopMessage =>
      'Keep it in your recordings list, or delete it now?';

  @override
  String get dvrStopKeep => 'Keep recording';

  @override
  String get dvrStopDelete => 'Delete recording';

  @override
  String get dvrStopBack => 'Back';

  @override
  String get dvrCancelSuccess => 'Recording cancelled';

  @override
  String get dvrCancelFailed => 'Could not cancel recording';

  @override
  String get dvrDeleteTitle => 'Delete recording?';

  @override
  String get dvrDeleteMessage => 'This recording will be deleted permanently.';

  @override
  String get dvrDeleteDismiss => 'Keep';

  @override
  String get dvrDeleteConfirm => 'Delete recording';

  @override
  String get dvrDeleteSuccess => 'Recording deleted';

  @override
  String get dvrDeleteFailed => 'Could not delete recording';

  @override
  String get liveTvStopRecording => 'Stop Recording';

  @override
  String get playerEnterFullscreen => 'Full screen';

  @override
  String get playerExitFullscreen => 'Exit full screen';

  @override
  String get playerMinimize => 'Minimize';

  @override
  String get playerExpand => 'Expand';

  @override
  String get playerSeekUnavailableTranscoding =>
      'Seeking isn\'t available while transcoding';

  @override
  String get playerRecordNowTooltip => 'Record current program';

  @override
  String get playerStopRecordingTooltip => 'Stop recording';

  @override
  String get dvrMoreActions => 'More actions';

  @override
  String get dvrPlay => 'Play';

  @override
  String get dvrSelect => 'Select';

  @override
  String get dvrStop => 'Stop';

  @override
  String get dvrStatusRecording => 'Recording';

  @override
  String get dvrStatusScheduled => 'Scheduled';

  @override
  String get dvrStatusFailed => 'Failed';

  @override
  String get dvrExitSelection => 'Exit selection';

  @override
  String dvrSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items selected',
      one: '1 item selected',
      zero: 'No items selected',
    );
    return '$_temp0';
  }

  @override
  String get dvrStorageTitle => 'DVR Storage';

  @override
  String get dvrStorageUnlimited => 'Unlimited';

  @override
  String dvrStorageUsedUnlimited(String used) {
    return '$used used';
  }

  @override
  String dvrStorageUsedWithQuota(String used, String quota) {
    return '$used of $quota used';
  }

  @override
  String dvrStorageRecordingCount(int count) {
    return '$count recordings';
  }

  @override
  String get dvrSeriesChannel => 'Channel';

  @override
  String get dvrSeriesStartEarly => 'Start early';

  @override
  String get dvrSeriesUseDefault => 'Use default';

  @override
  String dvrEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get dvrDeleteSeriesRule => 'Delete rule';

  @override
  String get dvrEditSeriesRule => 'Edit rule';

  @override
  String get dvrUpdateSeriesRuleFailed => 'Could not update series rule';

  @override
  String get dvrSeriesSave => 'Save';

  @override
  String get dvrSeriesSecondsSuffix => 'sec';

  @override
  String get dvrSeriesMode => 'Series mode';

  @override
  String get dvrUpdateSeriesRuleSuccess => 'Series rule updated';

  @override
  String get dvrSeriesModeAll => 'All episodes';

  @override
  String get dvrSeriesMatchModeStartsWith => 'Starts with';

  @override
  String get dvrDeleteSeriesRuleConfirm => 'Delete this series rule?';

  @override
  String get dvrSeriesCancel => 'Cancel';

  @override
  String get dvrDeleteSeriesRuleSuccess => 'Series rule deleted';

  @override
  String get dvrSeriesRulesTitle => 'Rules';

  @override
  String get dvrSeriesMatchModeContains => 'Contains';

  @override
  String get dvrSeriesMatchModeExact => 'Exact';

  @override
  String get dvrSeriesModeUseDefault => 'Use default';

  @override
  String get dvrSeriesModeNewFlag => 'New only';

  @override
  String get dvrDeleteSeriesRuleFailed => 'Could not delete series rule';

  @override
  String get dvrSeriesKeepLast => 'Keep last';

  @override
  String get dvrSeriesModeUniqueSe => 'Unique S-E';

  @override
  String get dvrSeriesAnyChannel => 'Any channel';

  @override
  String get dvrSeriesMatchMode => 'Match mode';

  @override
  String get dvrSeriesEndLate => 'End late';

  @override
  String get dvrSeriesOptions => 'Options';

  @override
  String dvrSeriesOptionsFor(String title) {
    return 'Options: $title';
  }

  @override
  String get dvrSeriesAllEpisodesWarning =>
      'Recording all episodes on any channel may create duplicates — use New only or Unique S-E to deduplicate.';

  @override
  String get dvrSeriesRulesEmpty => 'No series rules';

  @override
  String get dvrSeriesPriority => 'Priority';

  @override
  String get epgRecordSeries => 'Record Series';

  @override
  String epgRecordSeriesSuccess(String title) {
    return 'Series recording set for $title';
  }

  @override
  String get epgRecordSeriesFailed => 'Could not set series recording';

  @override
  String get epgRecordSeriesDuplicate => 'Series recording already set';

  @override
  String get navShows => 'Shows';

  @override
  String get showAiringNext => 'Next airing';

  @override
  String get showAiringNone => 'No upcoming episodes in EPG';

  @override
  String showChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return '$_temp0';
  }

  @override
  String get showDeleteRule => 'Delete series rule';

  @override
  String showDeleteRuleConfirm(String title) {
    return 'Delete the series rule for $title? Future episodes will not be recorded. Recordings already made will not be deleted.';
  }

  @override
  String get showSeriesRuleActive => 'Series rule active';

  @override
  String get showScheduled => 'Scheduled';

  @override
  String showBatchRecord(int count) {
    return 'Record ($count)';
  }

  @override
  String showBatchScheduleSummary(int scheduled, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      scheduled,
      locale: localeName,
      other: 'Recorded $scheduled episodes',
      one: 'Recorded 1 episode',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '$failed failed.',
      one: '1 failed.',
      zero: 'All succeeded.',
    );
    return '$_temp0. $_temp1';
  }

  @override
  String showBatchScheduleFailures(String titles) {
    return 'Failed: $titles';
  }

  @override
  String get showDetailTitle => 'Show details';

  @override
  String showEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get showRecordSeries => 'Record Series';

  @override
  String showRecordSeriesConfirm(String title, String channel) {
    return 'Record every episode of $title on $channel?';
  }

  @override
  String showRecordSeriesFailed(String title) {
    return 'Could not set series recording for $title';
  }

  @override
  String showRecordSeriesSuccess(String title) {
    return 'Series recording set for $title';
  }

  @override
  String showRecordSeriesDuplicate(String title) {
    return 'Series recording already set for $title';
  }

  @override
  String get showsError => 'Could not search shows';

  @override
  String get showsNoResults => 'No shows match your search';

  @override
  String get showsSearchError => 'Search failed';

  @override
  String get showsSearchHint => 'Search shows by title';

  @override
  String get showsTitle => 'Shows';

  @override
  String showNotFound(String title) {
    return 'Show \"$title\" not found';
  }

  @override
  String get settingsView => 'View';

  @override
  String get mediaBrowseTab => 'Browse';

  @override
  String get settingsMediaBrowseLayout => 'Movies and Series layout';

  @override
  String get settingsMediaBrowseLayoutList => 'Category list';

  @override
  String get settingsMediaBrowseLayoutRows => 'Category rows';

  @override
  String get settingsPosterSize => 'Poster size';

  @override
  String get settingsPosterSizeLarge => 'Large';

  @override
  String get settingsPosterSizeNormal => 'Normal';

  @override
  String get settingsPosterSizeCompact => 'Compact';

  @override
  String get settingsLiveTvLayout => 'Live TV layout';

  @override
  String get settingsLiveTvLayoutList => 'List';

  @override
  String get settingsLiveTvLayoutGrid => 'Grid';

  @override
  String get settingsLiveTvLayoutTimeline => 'Timeline';

  @override
  String get settingsLiveTvChannelColumn => 'Live TV channels column';

  @override
  String get settingsLiveTvChannelColumnLogoTitle => 'Logo + Title';

  @override
  String get settingsLiveTvChannelColumnLogoOnly => 'Logo Only';

  @override
  String get settingsLiveTvChannelColumnTitleOnly => 'Title Only';

  @override
  String get settingsEpgStartView => 'EPG starts at';

  @override
  String get settingsEpgStartViewCurrentTime => 'Current time';

  @override
  String get settingsEpgStartViewPrimeTime => 'Prime time';

  @override
  String get settingsEpgPreviewPlayback => 'Guide preview playback';

  @override
  String get settingsEpgPreviewPlaybackOff => 'Off';

  @override
  String get settingsEpgPreviewPlaybackPauseToPlay => 'Play after pausing';

  @override
  String get settingsEpgPreviewPlaybackClickToPreview => 'Press OK to preview';

  @override
  String get settingsGuideSyncIndicator => 'Guide sync progress';

  @override
  String get settingsGuideSyncIndicatorFull => 'Full notification';

  @override
  String get settingsGuideSyncIndicatorCompact => 'Compact';

  @override
  String get settingsGuideSyncIndicatorOff => 'Off';

  @override
  String get settingsEpgPreviewDelay => 'Preview delay';

  @override
  String settingsEpgPreviewDelaySeconds(int count) {
    return '$count seconds';
  }

  @override
  String get settingsFilterPersistence => 'Filter Persistence';

  @override
  String get settingsFilterPersistenceRemember => 'Remember';

  @override
  String get settingsFilterPersistenceReset => 'Reset Each Time';

  @override
  String get vodSortDialogTitle => 'Sort Movies By';

  @override
  String get seriesSortDialogTitle => 'Sort Series By';

  @override
  String get mediaSortDefault => 'Default';

  @override
  String get mediaSortRating => 'Rating';

  @override
  String get mediaSortReleaseDateNewest => 'Newest First';

  @override
  String get mediaSortReleaseDateOldest => 'Oldest First';

  @override
  String get mediaSortTitleAsc => 'Title (A-Z)';

  @override
  String get mediaSortTitleDesc => 'Title (Z-A)';

  @override
  String get mediaSortFavoritesFirst => 'Favorites First';

  @override
  String get liveTvSortDialogTitle => 'Sort Channels By';

  @override
  String get channelSortPlaylistOrder => 'Playlist Order';

  @override
  String get channelSortChannelNumber => 'Channel Number';

  @override
  String get channelSortAlphabeticalAsc => 'Alphabetical (A-Z)';

  @override
  String get channelSortAlphabeticalDesc => 'Alphabetical (Z-A)';

  @override
  String get settingsDefaultStartPage => 'Default start page';

  @override
  String get settingsHomeScreenStyle => 'Home screen';

  @override
  String get settingsHomeScreenStyleSimplified => 'Simplified';

  @override
  String get settingsHomeScreenStyleRich => 'Spotlight';

  @override
  String get settingsMobileHomeSpotlight => 'Home spotlight';

  @override
  String get settingsMobileHomeSpotlightSubtitle =>
      'Swipe through featured titles at the top of Home';

  @override
  String get settingsSectionPlayer => 'Player';

  @override
  String get settingsVodPlayer => 'Movies and series player';

  @override
  String get settingsVodPlayerExoPlayerFirst => 'Try ExoPlayer first';

  @override
  String get settingsVodPlayerMpv => 'Use mpv';

  @override
  String get settingsHdrMode => 'HDR mode';

  @override
  String get settingsHdrModeHint =>
      'Let HDR videos switch the display into HDR mode. Windows and Linux only.';

  @override
  String get settingsMatchRefreshRate => 'Match display refresh rate';

  @override
  String get settingsMatchRefreshRateHint =>
      'Switch the display to the video\'s frame rate when playback starts. Can briefly flash or blank the screen.';

  @override
  String get settingsDeinterlace => 'Deinterlace video';

  @override
  String get settingsDeinterlaceHint =>
      'Smooth out the comb lines on interlaced channels (such as 1080i and 576i). Uses more CPU.';

  @override
  String get settingsSurroundSound => 'Surround sound (HDMI 5.1)';

  @override
  String get settingsSurroundSoundHint =>
      'Output up to 5.1 channels for a surround receiver connected over HDMI. Applies from the next stream you play.';

  @override
  String get settingsAudioPassthrough => 'Dolby Digital and DTS passthrough';

  @override
  String get settingsAudioPassthroughHint =>
      'Send Dolby Digital and DTS to the receiver undecoded. The receiver then controls the volume, and other formats still play as PCM. Turn off if you hear no sound.';

  @override
  String get settingsHideOverlayOnStart => 'Hide player overlay on start';

  @override
  String get settingsHideOverlayOnStartHint =>
      'Open streams on just the picture, without the controls and channel info. Press any button or tap the screen to show them.';

  @override
  String get settingsBackMinimizesPlayer => 'Back minimizes the player';

  @override
  String get settingsBackMinimizesPlayerHint =>
      'Back shrinks playback to a floating window so you can keep browsing, instead of stopping it. Close the floating window to stop.';

  @override
  String get settingsLiveUpDownKeys => 'Up and Down on live TV';

  @override
  String get settingsLiveUpDownKeysShowControls => 'Show the controls';

  @override
  String get settingsLiveUpDownKeysChangeChannel =>
      'Change channel (Up for next)';

  @override
  String get settingsLiveUpDownKeysChangeChannelReversed =>
      'Change channel (Down for next)';

  @override
  String get settingsBackgroundAudio => 'Background audio';

  @override
  String get settingsBackgroundAudioHint =>
      'Keep playing audio, with playback controls on the lock screen and in notifications, when you leave the app or lock the screen.';

  @override
  String get settingsPrebufferLive => 'Buffer live streams before playing';

  @override
  String get settingsPrebufferLiveHint =>
      'Wait for a few seconds of video before a channel starts moving, so streams that arrive unevenly stop pausing to buffer. Channel changes take a few seconds longer.';

  @override
  String get settingsNavigationSound => 'Navigation sound';

  @override
  String get settingsNavigationSoundHint =>
      'Play a click sound when moving focus with the remote or keyboard.';

  @override
  String get settingsToggleOn => 'On';

  @override
  String get settingsToggleOff => 'Off';

  @override
  String get settingsOptimizeFor => 'Optimize for';

  @override
  String get settingsOptimizeForQuality => 'Quality';

  @override
  String get settingsOptimizeForQualityHint =>
      'Sharper images, higher memory usage.';

  @override
  String get settingsOptimizeForSpeed => 'Speed';

  @override
  String get settingsOptimizeForSpeedHint =>
      'Faster loading, lower image quality.';

  @override
  String get settingsFontSize => 'Display size';

  @override
  String get settingsFontSizeVerySmall => 'Very Small';

  @override
  String get settingsFontSizeSmall => 'Small';

  @override
  String get settingsFontSizeNormal => 'Normal';

  @override
  String get settingsFontSizeLarge => 'Large';

  @override
  String get settingsFontSizeVeryLarge => 'Very Large';

  @override
  String get settingsColorTheme => 'Color theme';

  @override
  String get settingsColorThemePreview => 'Preview';

  @override
  String get settingsColorThemePresets => 'Presets';

  @override
  String get settingsColorThemeTv => 'M3U TV';

  @override
  String get settingsColorThemeEditor => 'M3U Editor';

  @override
  String get settingsColorThemeProxy => 'M3U Proxy';

  @override
  String get settingsColorThemeOled => 'OLED Black';

  @override
  String get settingsColorThemeDracula => 'Dracula';

  @override
  String get settingsColorThemeCyberpunk => 'Cyberpunk';

  @override
  String get settingsColorPrimary => 'Primary';

  @override
  String get settingsColorIcons => 'Icons';

  @override
  String get settingsColorSecondary => 'Secondary';

  @override
  String get settingsColorSelected => 'Selected';

  @override
  String get settingsColorSurface => 'Surface';

  @override
  String get settingsColorCard => 'Card';

  @override
  String get personDetailsFilmography => 'Filmography';

  @override
  String get personDetailsBioUnavailable => 'No biography available.';

  @override
  String get personDetailsEmpty => 'No filmography available.';

  @override
  String get personDetailsError => 'Couldn\'t load this actor\'s filmography.';

  @override
  String get personDetailsFilterInLibrary => 'In Library';

  @override
  String get personDetailsNoLibraryMatches =>
      'None of this actor\'s filmography is in your library.';

  @override
  String get settingsLogsDiagnostics => 'Logs & Diagnostics';

  @override
  String get settingsLogsDiagnosticsSubtitle =>
      'Device details and this session\'s logs, for troubleshooting';

  @override
  String get settingsPlaybackDiagnostics => 'Show playback diagnostics';

  @override
  String get settingsPlaybackDiagnosticsHint =>
      'Show the active player and why it switched in the player\'s controls, for troubleshooting.';

  @override
  String get diagnosticsUpload => 'Upload to server';

  @override
  String get diagnosticsRefresh => 'Refresh';

  @override
  String get diagnosticsClear => 'Clear logs';

  @override
  String get diagnosticsUploading => 'Uploading logs...';

  @override
  String diagnosticsUploaded(int id) {
    return 'Logs uploaded (#$id). An admin can view them in m3u-editor under Devices > Registered Devices.';
  }

  @override
  String diagnosticsUploadFailed(String error) {
    return 'Couldn\'t upload logs: $error';
  }

  @override
  String get diagnosticsNotConnected => 'Connect to a server to upload logs.';

  @override
  String get diagnosticsDeviceHeading => 'Device';

  @override
  String diagnosticsLogsHeading(int count) {
    return 'Logs ($count)';
  }

  @override
  String get diagnosticsNoLogs => 'Nothing logged yet this session.';

  @override
  String get trailerButton => 'Trailer';

  @override
  String trailerSeasonButton(int season) {
    return 'Season $season Trailer';
  }

  @override
  String get trailerWatch => 'Watch Trailer';

  @override
  String get mediaSortRecentlyAdded => 'Recently Added';

  @override
  String get mediaSortRecentlyUpdated => 'Recently Updated';

  @override
  String get playerTrackAudio => 'Audio';

  @override
  String get playerTrackSubtitles => 'Subtitles';

  @override
  String get playerTrackAudioTitle => 'Audio Track';

  @override
  String get playerTrackSubtitleTitle => 'Subtitle Track';

  @override
  String get playerTrackAudioDisabled => 'Disable';

  @override
  String get playerTrackSubtitlesOff => 'Off';

  @override
  String get playerOnlineSubtitlesSearch => 'Search online';

  @override
  String get playerOnlineSubtitlesTitle => 'Online subtitles';

  @override
  String get playerOnlineSubtitlesSearching => 'Searching for subtitles…';

  @override
  String get playerOnlineSubtitlesLoading => 'Loading subtitle…';

  @override
  String get playerOnlineSubtitlesEmpty => 'No subtitles found for this title.';

  @override
  String get playerOnlineSubtitlesFailed =>
      'Couldn\'t load subtitles. Check your connection and try again.';

  @override
  String get playerOnlineSubtitlesRetry => 'Try again';

  @override
  String get playerOnlineSubtitlesAllLanguages => 'All languages';

  @override
  String get settingsOnlineSubtitles => 'Online subtitles';

  @override
  String get settingsOnlineSubtitlesSubtitle =>
      'Find subtitles for movies and episodes from the player\'s subtitle menu.';

  @override
  String get settingsOnlineSubtitlesAddress => 'Subtitle source';

  @override
  String get settingsOnlineSubtitlesAddressHint =>
      'Stremio subtitle add-on address';

  @override
  String get settingsOnlineSubtitlesAddressInvalid =>
      'Enter a valid http or https address.';

  @override
  String get settingsOnlineSubtitlesUseDefault => 'Use default';

  @override
  String get playerHdrOn => 'HDR On';

  @override
  String get playerHdrOff => 'HDR Off';

  @override
  String get playerStartOver => 'Start Over';

  @override
  String get playerDiagBackend => 'Backend';

  @override
  String get playerDiagFallback => 'Fallback';

  @override
  String get playerDiagCodec => 'Codec';

  @override
  String get playerDiagTranscode => 'Transcode';

  @override
  String get playerDiagCleanup => 'Cleanup';

  @override
  String get metaWriter => 'Writer';

  @override
  String get mediaClearSearch => 'Clear search';

  @override
  String seriesEpisodesLoadFailed(String error) {
    return 'Could not load episodes: $error';
  }

  @override
  String get seriesNoEpisodes => 'No episodes available';

  @override
  String get settingsConnecting => 'Connecting...';

  @override
  String get favoritesNoChannels => 'No favorite channels';

  @override
  String get favoritesNoMovies => 'No favorite movies';

  @override
  String get favoritesNoSeries => 'No favorite series';

  @override
  String get seriesLoadFailed => 'Unable to load series';

  @override
  String get vodLoadFailed => 'Unable to load movies';

  @override
  String get vodNoSynopsis => 'No synopsis available.';

  @override
  String get settingsConnectionFailed =>
      'Connection failed. Please check your credentials.';

  @override
  String get settingsConnectingSubtitle =>
      'Please wait while we connect to your service';

  @override
  String get settingsCreateViewerFailed =>
      'Failed to create viewer. Please try again.';

  @override
  String get searchNoResults => 'No results found';

  @override
  String get playerLoadTimedOut =>
      'Stream loading timed out. The server may be unreachable or the stream URL is invalid.';

  @override
  String get playerErrorTitle => 'Playback error';

  @override
  String get navSports => 'Sports';

  @override
  String get sportsScopeAll => 'All Leagues';

  @override
  String get sportsScopeMyTeams => 'My Teams';

  @override
  String get sportsSearchHint => 'Search teams';

  @override
  String get sportsLeaguesButton => 'Leagues';

  @override
  String get sportsLeaguesTitle => 'Show leagues';

  @override
  String sportsLeaguesShownCount(int shown, int total) {
    return '$shown of $total shown';
  }

  @override
  String get sportsDone => 'Done';

  @override
  String get sportsLiveNow => 'Live Now';

  @override
  String get sportsLiveBadge => 'LIVE';

  @override
  String get sportsFinal => 'Final';

  @override
  String get sportsPostponed => 'Postponed';

  @override
  String get sportsNoGames => 'No games on this day';

  @override
  String get sportsNoLeagues =>
      'No leagues selected. Choose some with Leagues.';

  @override
  String get sportsMyTeamsEmpty =>
      'You aren\'t following any teams yet. Use Teams to pick yours, or long-press a game.';

  @override
  String get sportsMyTeamsNoGames => 'None of your teams play on this day';

  @override
  String sportsChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return '$_temp0';
  }

  @override
  String playerSportsScore(
    String firstTeam,
    String firstScore,
    String secondScore,
    String secondTeam,
  ) {
    return '$firstTeam $firstScore - $secondScore $secondTeam';
  }

  @override
  String get sportsNoChannel => 'No channel';

  @override
  String get sportsEventChannel => 'Event channel';

  @override
  String get sportsWatch => 'Watch';

  @override
  String get sportsViewDetails => 'Game details';

  @override
  String get sportsDetailsTitle => 'Game';

  @override
  String get sportsFollow => 'Follow';

  @override
  String get sportsFollowing => 'Following';

  @override
  String get sportsDetailsOnYourChannels => 'On Your Channels';

  @override
  String get sportsDetailsLoadFailed =>
      'Couldn\'t load game details. Retrying shortly.';

  @override
  String get sportsDetailsUnavailable =>
      'No more details are available for this game yet.';

  @override
  String get sportsDetailsLineScore => 'Score by period';

  @override
  String get sportsDetailsTotalShort => 'T';

  @override
  String get sportsDetailsEvents => 'Key moments';

  @override
  String get sportsDetailsStats => 'Team stats';

  @override
  String get sportsDetailsSeasonStats => 'Season stats';

  @override
  String get sportsDetailsLeaders => 'Top performers';

  @override
  String get sportsDetailsSeasonLeaders => 'Season leaders';

  @override
  String get sportsDetailsInfo => 'Game info';

  @override
  String get sportsDetailsStart => 'Start time';

  @override
  String get sportsDetailsVenue => 'Venue';

  @override
  String get sportsDetailsAttendance => 'Attendance';

  @override
  String get sportsDetailsOfficials => 'Officials';

  @override
  String get sportsDetailsSeries => 'Series';

  @override
  String get sportsDetailsBroadcast => 'Broadcast';

  @override
  String sportsFollowTeam(String team) {
    return 'Follow $team';
  }

  @override
  String sportsUnfollowTeam(String team) {
    return 'Unfollow $team';
  }

  @override
  String sportsFollowingTeam(String team) {
    return 'Following $team';
  }

  @override
  String sportsUnfollowedTeam(String team) {
    return 'Stopped following $team';
  }

  @override
  String sportsAddedToMultiview(String channel) {
    return 'Added $channel to Multiview';
  }

  @override
  String sportsFixtureAt(String away, String home) {
    return '$away at $home';
  }

  @override
  String sportsFixtureVs(String home, String away) {
    return '$home vs $away';
  }

  @override
  String get sportsUnavailable =>
      'Sports isn\'t turned on for this server. An admin can enable it in M3U Editor under Settings > Integrations > Sports.';

  @override
  String get sportsLoadFailed => 'Couldn\'t load games. Retrying shortly.';

  @override
  String get sportsTeamsButton => 'Teams';

  @override
  String get sportsTeamsTitle => 'Pick your teams';

  @override
  String get sportsTeamsLoadFailed =>
      'Couldn\'t load teams. Choose the league again to retry.';

  @override
  String get sportsNoTeams => 'No teams found';

  @override
  String get homeAioStreamsBrowse => 'Browse your AIOStreams catalogs';

  @override
  String get homeRequestsBrowse => 'Search for and request movies and shows';

  @override
  String get settingsNavLayout => 'Navigation & Home';

  @override
  String get settingsNavLayoutSubtitle =>
      'Reorder or hide sections in the nav and on Home';

  @override
  String get settingsManagedByServer =>
      'Managed by your server. Ask your admin to change it.';

  @override
  String get settingsNavLayoutHintRemote =>
      'Press OK on a row to pick it up, move it with Up and Down, then press OK to drop it. Back cancels.';

  @override
  String get settingsNavLayoutHintTouch =>
      'Drag a row by its handle to move it.';

  @override
  String get settingsNavLayoutPinned =>
      'Home and Search stay at the top, Notifications and Settings stay at the bottom, and Continue Watching stays first on Home.';

  @override
  String get settingsNavLayoutColumnNav => 'Nav';

  @override
  String get settingsNavLayoutReset => 'Reset to default';

  @override
  String get settingsNavLayoutResetMessage =>
      'This restores the original order and visibility of these sections.';

  @override
  String get settingsNavLayoutResetConfirm => 'Reset';

  @override
  String get dvrStatusProcessing => 'Processing';

  @override
  String get dvrStatusCompleted => 'Completed';

  @override
  String get dvrStatusCancelled => 'Cancelled';

  @override
  String get dvrFilterAll => 'All';

  @override
  String dvrFilterWithCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get dvrFilterEmpty => 'No recordings match this filter';

  @override
  String dvrSortButton(String option) {
    return 'Sort: $option';
  }

  @override
  String get dvrSortDialogTitle => 'Sort recordings';

  @override
  String get dvrSortNewest => 'Newest first';

  @override
  String get dvrSortOldest => 'Oldest first';

  @override
  String get dvrSortTitle => 'Title (A-Z)';

  @override
  String get dvrLoadError =>
      'Couldn\'t load your recordings. The server returned an error.';

  @override
  String get dvrLoadOffline =>
      'Can\'t reach your server. Check your connection and try again.';

  @override
  String get dvrLoadPartial => 'Some older recordings couldn\'t be loaded.';

  @override
  String get dvrLoadRefreshFailed =>
      'Couldn\'t refresh your recordings. Showing the last list loaded.';

  @override
  String get dvrRetry => 'Try again';

  @override
  String get requestsProviderHeading => 'Request from';

  @override
  String get playerAudioSync => 'Audio sync';

  @override
  String get playerSubtitleSync => 'Subtitle sync';

  @override
  String playerSyncRow(String label, String value) {
    return '$label: $value';
  }

  @override
  String playerSyncMilliseconds(String value) {
    return '$value ms';
  }

  @override
  String playerSyncSeconds(String value) {
    return '$value s';
  }

  @override
  String get playerSyncReset => 'Reset';

  @override
  String get playerSyncDone => 'Done';

  @override
  String get playerAudioSyncHint =>
      'Plus delays the audio, minus plays it earlier. Saved for this channel or title.';

  @override
  String get playerSubtitleSyncHint =>
      'Plus delays the subtitles, minus shows them earlier. Saved for this channel or title.';

  @override
  String get carPlayFavorites => 'Favorites';

  @override
  String get carPlayNoFavorites => 'No favorite channels yet';

  @override
  String get carPlayNoFavoritesHint =>
      'Favorite channels in M3U TV on your iPhone to see them here.';

  @override
  String get carPlaySignInHint => 'Open M3U TV on your iPhone to sign in.';

  @override
  String get homeSpotlightMoreInfo => 'More info';

  @override
  String get subtitleStyleTitle => 'Subtitle style';

  @override
  String get settingsSubtitleStyleSubtitle =>
      'Size, color, edge, background and position';

  @override
  String get subtitleStyleSize => 'Size';

  @override
  String get subtitleStyleTextColor => 'Text color';

  @override
  String get subtitleStyleTextOpacity => 'Text opacity';

  @override
  String get subtitleStyleWeight => 'Weight';

  @override
  String get subtitleStyleWeightRegular => 'Regular';

  @override
  String get subtitleStyleWeightBold => 'Bold';

  @override
  String get subtitleStyleEdge => 'Edge';

  @override
  String get subtitleStyleEdgeOutline => 'Outline';

  @override
  String get subtitleStyleEdgeShadow => 'Drop shadow';

  @override
  String get subtitleStyleEdgeNone => 'None';

  @override
  String get subtitleStyleBackground => 'Background';

  @override
  String get subtitleStyleBackgroundOff => 'Off';

  @override
  String get subtitleStyleBackgroundColor => 'Background color';

  @override
  String get subtitleStylePosition => 'Position';

  @override
  String get subtitleStylePositionDefault => 'Default';

  @override
  String get subtitleStyleColorWhite => 'White';

  @override
  String get subtitleStyleColorYellow => 'Yellow';

  @override
  String get subtitleStyleColorCyan => 'Cyan';

  @override
  String get subtitleStyleColorGreen => 'Green';

  @override
  String get subtitleStyleColorBlack => 'Black';

  @override
  String get subtitleStyleColorGray => 'Gray';

  @override
  String get subtitleStyleReset => 'Reset';

  @override
  String get subtitleStyleDone => 'Done';

  @override
  String get subtitleStyleHint =>
      'For text subtitles. Styled subtitles (ASS) keep their own look and take only the size. Reset goes back to the player\'s own look.';

  @override
  String get subtitleStylePreviewSample =>
      'This is how your subtitles will look.';

  @override
  String subtitleStylePercent(int percent) {
    return '$percent%';
  }

  @override
  String subtitleStylePositionRaised(int percent) {
    return '+$percent%';
  }

  @override
  String get subtitleStyleColorLightGray => 'Light gray';

  @override
  String get subtitleStyleColorDarkGray => 'Dark gray';

  @override
  String get subtitleStyleColorOrange => 'Orange';

  @override
  String get subtitleStyleColorRed => 'Red';

  @override
  String get subtitleStyleColorMagenta => 'Magenta';

  @override
  String get subtitleStyleColorBlue => 'Blue';
}
