import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('zh'),
  ];

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navLiveTv.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get navLiveTv;

  /// No description provided for @navVod.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get navVod;

  /// No description provided for @navSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get navSeries;

  /// No description provided for @navDvr.
  ///
  /// In en, this message translates to:
  /// **'DVR'**
  String get navDvr;

  /// No description provided for @navRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get navRequests;

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get navNotifications;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get navNowPlaying;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @notificationsDesktopOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get notificationsDesktopOpen;

  /// No description provided for @appBackToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get appBackToExit;

  /// No description provided for @appDeepLinkNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open link'**
  String get appDeepLinkNotFoundTitle;

  /// No description provided for @appDeepLinkNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'This channel or title isn\'t in your current playlist.'**
  String get appDeepLinkNotFoundBody;

  /// No description provided for @appRecordingScheduling.
  ///
  /// In en, this message translates to:
  /// **'Recording is being scheduled…'**
  String get appRecordingScheduling;

  /// No description provided for @appRecordingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Recording scheduled: {title}'**
  String appRecordingScheduled(String title);

  /// No description provided for @appRecordingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not schedule recording: {error}'**
  String appRecordingFailed(String error);

  /// No description provided for @appNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Please connect to your service in Settings'**
  String get appNotConfigured;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @admin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admin;

  /// No description provided for @mediaCategoryFilterButton.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get mediaCategoryFilterButton;

  /// No description provided for @mediaCategorySortButton.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get mediaCategorySortButton;

  /// No description provided for @mediaCategoryFilterScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get mediaCategoryFilterScreenTitle;

  /// No description provided for @liveTvViewModeList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get liveTvViewModeList;

  /// No description provided for @liveTvViewModeGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get liveTvViewModeGrid;

  /// No description provided for @liveTvViewModeEpg.
  ///
  /// In en, this message translates to:
  /// **'EPG'**
  String get liveTvViewModeEpg;

  /// No description provided for @liveTvSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get liveTvSearchHint;

  /// No description provided for @liveTvUpcomingAirings.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get liveTvUpcomingAirings;

  /// No description provided for @liveTvSearchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get liveTvSearchFilterAll;

  /// No description provided for @liveTvShowResultsLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching shows…'**
  String get liveTvShowResultsLoading;

  /// No description provided for @liveTvOnNow.
  ///
  /// In en, this message translates to:
  /// **'On Now'**
  String get liveTvOnNow;

  /// No description provided for @liveTvAiringUntil.
  ///
  /// In en, this message translates to:
  /// **'Until {time}'**
  String liveTvAiringUntil(String time);

  /// No description provided for @liveTvAiringTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow {time}'**
  String liveTvAiringTomorrow(String time);

  /// Affordance on a grouped Upcoming row when the show has more future airings than fit on the row. The leading + is part of the string so it sits visually as a suffix to the airing times.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more} other{+{count} more}}'**
  String liveTvMoreAirings(int count);

  /// No description provided for @liveTvNoChannels.
  ///
  /// In en, this message translates to:
  /// **'No channels available'**
  String get liveTvNoChannels;

  /// No description provided for @liveTvAllChannels.
  ///
  /// In en, this message translates to:
  /// **'All Channels'**
  String get liveTvAllChannels;

  /// No description provided for @liveTvFavorites.
  ///
  /// In en, this message translates to:
  /// **'★ Favorites'**
  String get liveTvFavorites;

  /// No description provided for @liveTvNoProgram.
  ///
  /// In en, this message translates to:
  /// **'No program info'**
  String get liveTvNoProgram;

  /// No description provided for @liveTvNext.
  ///
  /// In en, this message translates to:
  /// **'NEXT'**
  String get liveTvNext;

  /// No description provided for @liveTvRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get liveTvRecord;

  /// No description provided for @liveTvRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get liveTvRecording;

  /// No description provided for @liveTvFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get liveTvFavorite;

  /// No description provided for @liveTvRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove favorite'**
  String get liveTvRemoveFavorite;

  /// No description provided for @liveTvCatchupShows.
  ///
  /// In en, this message translates to:
  /// **'Catchup shows'**
  String get liveTvCatchupShows;

  /// No description provided for @catchupShowsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No catchup shows available'**
  String get catchupShowsEmpty;

  /// No description provided for @catchupShowsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading catchup shows…'**
  String get catchupShowsLoading;

  /// No description provided for @liveTvAddMultiview.
  ///
  /// In en, this message translates to:
  /// **'Add to Multiview'**
  String get liveTvAddMultiview;

  /// No description provided for @liveTvRemoveMultiview.
  ///
  /// In en, this message translates to:
  /// **'Remove from Multiview'**
  String get liveTvRemoveMultiview;

  /// No description provided for @liveTvMultiviewFull.
  ///
  /// In en, this message translates to:
  /// **'Multiview is full (9 streams max)'**
  String get liveTvMultiviewFull;

  /// No description provided for @multiviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Multiview'**
  String get multiviewTitle;

  /// No description provided for @multiviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No streams - long-press a channel in Live TV and choose Add to Multiview'**
  String get multiviewEmpty;

  /// No description provided for @multiviewMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get multiviewMove;

  /// No description provided for @multiviewOpenFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Open Fullscreen'**
  String get multiviewOpenFullscreen;

  /// No description provided for @multiviewMakeFeatured.
  ///
  /// In en, this message translates to:
  /// **'Make Featured'**
  String get multiviewMakeFeatured;

  /// No description provided for @multiviewPictureInPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture-in-Picture'**
  String get multiviewPictureInPicture;

  /// No description provided for @multiviewBackToGrid.
  ///
  /// In en, this message translates to:
  /// **'Back to Grid'**
  String get multiviewBackToGrid;

  /// No description provided for @multiviewMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get multiviewMute;

  /// No description provided for @multiviewUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get multiviewUnmute;

  /// No description provided for @multiviewRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from Multiview'**
  String get multiviewRemove;

  /// No description provided for @multiviewRetry.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play - select to retry'**
  String get multiviewRetry;

  /// No description provided for @multiviewCurrentSelection.
  ///
  /// In en, this message translates to:
  /// **'Current selection'**
  String get multiviewCurrentSelection;

  /// No description provided for @multiviewNew.
  ///
  /// In en, this message translates to:
  /// **'New multiview…'**
  String get multiviewNew;

  /// No description provided for @multiviewSaveSelection.
  ///
  /// In en, this message translates to:
  /// **'Save current selection…'**
  String get multiviewSaveSelection;

  /// No description provided for @multiviewSaveTo.
  ///
  /// In en, this message translates to:
  /// **'Save to a multiview…'**
  String get multiviewSaveTo;

  /// No description provided for @multiviewEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String multiviewEdit(String name);

  /// No description provided for @multiviewName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get multiviewName;

  /// No description provided for @multiviewNameTaken.
  ///
  /// In en, this message translates to:
  /// **'You already have a multiview with this name'**
  String get multiviewNameTaken;

  /// No description provided for @multiviewRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get multiviewRename;

  /// No description provided for @multiviewDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get multiviewDelete;

  /// No description provided for @multiviewDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String multiviewDeleteConfirm(String name);

  /// No description provided for @multiviewChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel} other{{count} channels}}'**
  String multiviewChannelCount(int count);

  /// No description provided for @multiviewUnavailableChannel.
  ///
  /// In en, this message translates to:
  /// **'Unavailable channel'**
  String get multiviewUnavailableChannel;

  /// No description provided for @multiviewMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move {channel} up'**
  String multiviewMoveUp(String channel);

  /// No description provided for @multiviewNoneAvailable.
  ///
  /// In en, this message translates to:
  /// **'None of this multiview\'s channels are available'**
  String get multiviewNoneAvailable;

  /// No description provided for @multiviewManageTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Multiview'**
  String get multiviewManageTitle;

  /// No description provided for @multiviewClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get multiviewClearAll;

  /// No description provided for @multiviewRemoveChannel.
  ///
  /// In en, this message translates to:
  /// **'Remove {channel}'**
  String multiviewRemoveChannel(String channel);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @catchupBadgeAvailable.
  ///
  /// In en, this message translates to:
  /// **'Catchup available'**
  String get catchupBadgeAvailable;

  /// No description provided for @catchupBadgeAvailableDays.
  ///
  /// In en, this message translates to:
  /// **'Catchup available: {days}d'**
  String catchupBadgeAvailableDays(int days);

  /// No description provided for @catchupProgramReplayable.
  ///
  /// In en, this message translates to:
  /// **'Catchup replay available'**
  String get catchupProgramReplayable;

  /// No description provided for @epgPreviousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get epgPreviousDay;

  /// No description provided for @epgNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get epgNow;

  /// No description provided for @epgNextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get epgNextDay;

  /// No description provided for @epgChannels.
  ///
  /// In en, this message translates to:
  /// **'CHANNELS'**
  String get epgChannels;

  /// No description provided for @epgNoData.
  ///
  /// In en, this message translates to:
  /// **'No EPG data'**
  String get epgNoData;

  /// No description provided for @epgProgramScheduledToRecord.
  ///
  /// In en, this message translates to:
  /// **'Scheduled to record'**
  String get epgProgramScheduledToRecord;

  /// No description provided for @epgProgramCurrentlyRecording.
  ///
  /// In en, this message translates to:
  /// **'Currently recording'**
  String get epgProgramCurrentlyRecording;

  /// No description provided for @epgToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get epgToday;

  /// No description provided for @epgTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get epgTomorrow;

  /// No description provided for @epgYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get epgYesterday;

  /// No description provided for @epgLiveBadge.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get epgLiveBadge;

  /// No description provided for @epgReplayBadge.
  ///
  /// In en, this message translates to:
  /// **'REPLAY'**
  String get epgReplayBadge;

  /// No description provided for @epgBadgeNew.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get epgBadgeNew;

  /// No description provided for @epgBadgePremiere.
  ///
  /// In en, this message translates to:
  /// **'PREMIERE'**
  String get epgBadgePremiere;

  /// No description provided for @epgBadgeRepeat.
  ///
  /// In en, this message translates to:
  /// **'REPEAT'**
  String get epgBadgeRepeat;

  /// Compact season/episode label shown in the programme guide, e.g. S2 E5.
  ///
  /// In en, this message translates to:
  /// **'S{season} E{episode}'**
  String epgSeasonEpisode(int season, int episode);

  /// No description provided for @epgSeasonNumber.
  ///
  /// In en, this message translates to:
  /// **'Season {season}'**
  String epgSeasonNumber(int season);

  /// No description provided for @epgEpisodeNumber.
  ///
  /// In en, this message translates to:
  /// **'Episode {episode}'**
  String epgEpisodeNumber(int episode);

  /// No description provided for @epgDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String epgDurationMinutes(int minutes);

  /// No description provided for @epgDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String epgDurationHours(int hours);

  /// No description provided for @epgDurationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String epgDurationHoursMinutes(int hours, int minutes);

  /// Remaining time of a live programme; duration is already formatted (e.g. 32 min).
  ///
  /// In en, this message translates to:
  /// **'{duration} left'**
  String epgTimeLeft(String duration);

  /// Time until an upcoming programme starts; duration is already formatted.
  ///
  /// In en, this message translates to:
  /// **'Starts in {duration}'**
  String epgStartsIn(String duration);

  /// No description provided for @epgEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get epgEnded;

  /// No description provided for @epgWatchLive.
  ///
  /// In en, this message translates to:
  /// **'Watch live'**
  String get epgWatchLive;

  /// No description provided for @epgPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get epgPreview;

  /// No description provided for @epgWatchReplay.
  ///
  /// In en, this message translates to:
  /// **'Watch replay'**
  String get epgWatchReplay;

  /// No description provided for @epgMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get epgMoreOptions;

  /// Remote-control select button label shown in the guide's key hints.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get epgKeyOk;

  /// Remote-control hint for long-pressing the select button.
  ///
  /// In en, this message translates to:
  /// **'Hold OK'**
  String get epgKeyHoldOk;

  /// Label on the compact guide sync indicator (a small pill in the corner on TV/desktop) that replaces the full progress toast. percent is 0-100.
  ///
  /// In en, this message translates to:
  /// **'Guide {percent}%'**
  String epgSweepCompactLabel(int percent);

  /// No description provided for @epgSweepLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Loading program guide'**
  String get epgSweepLoadingTitle;

  /// Body text on the in-app toast shown while the EPG background sweep fetches program guide data for the remaining channels after app start, so the user understands the app is not frozen. Non-blocking - dismisses automatically when the sweep finishes.
  ///
  /// In en, this message translates to:
  /// **'{loaded} of {total} channels'**
  String epgSweepLoadingBody(int loaded, int total);

  /// No description provided for @playerGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get playerGoBack;

  /// No description provided for @playerResumeWatching.
  ///
  /// In en, this message translates to:
  /// **'Resume Watching'**
  String get playerResumeWatching;

  /// No description provided for @playerContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get playerContinue;

  /// No description provided for @playerFromTime.
  ///
  /// In en, this message translates to:
  /// **'From {time}'**
  String playerFromTime(String time);

  /// No description provided for @playerStartFromBeginning.
  ///
  /// In en, this message translates to:
  /// **'Start from Beginning'**
  String get playerStartFromBeginning;

  /// No description provided for @playerWatchLive.
  ///
  /// In en, this message translates to:
  /// **'Watch Live'**
  String get playerWatchLive;

  /// No description provided for @dvrRecordingInProgress.
  ///
  /// In en, this message translates to:
  /// **'Recording in Progress'**
  String get dvrRecordingInProgress;

  /// No description provided for @dvrFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing recording…'**
  String get dvrFinishing;

  /// No description provided for @dvrStreamStopped.
  ///
  /// In en, this message translates to:
  /// **'Playback of this recording stopped.'**
  String get dvrStreamStopped;

  /// No description provided for @playerPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playerPlay;

  /// No description provided for @playerResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get playerResume;

  /// No description provided for @playerClearProgress.
  ///
  /// In en, this message translates to:
  /// **'Clear progress'**
  String get playerClearProgress;

  /// No description provided for @playerProgressCleared.
  ///
  /// In en, this message translates to:
  /// **'Progress cleared'**
  String get playerProgressCleared;

  /// No description provided for @playerSkipPreviousTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous channel'**
  String get playerSkipPreviousTooltip;

  /// No description provided for @playerSkipNextTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next channel'**
  String get playerSkipNextTooltip;

  /// No description provided for @playerEpisodesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get playerEpisodesTooltip;

  /// No description provided for @playerEpisodePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get playerEpisodePickerTitle;

  /// No description provided for @playerNowPlayingMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get playerNowPlayingMovie;

  /// No description provided for @playerNowPlayingSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get playerNowPlayingSeries;

  /// No description provided for @playerNowPlayingSeasonEpisode.
  ///
  /// In en, this message translates to:
  /// **'S{season} · E{episode}'**
  String playerNowPlayingSeasonEpisode(int season, int episode);

  /// No description provided for @playerCommercialSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped commercial'**
  String get playerCommercialSkipped;

  /// No description provided for @playerSkipCommercial.
  ///
  /// In en, this message translates to:
  /// **'Skip commercial'**
  String get playerSkipCommercial;

  /// No description provided for @playerSkipCredits.
  ///
  /// In en, this message translates to:
  /// **'Skip Credits'**
  String get playerSkipCredits;

  /// No description provided for @playerSkipIntro.
  ///
  /// In en, this message translates to:
  /// **'Skip Intro'**
  String get playerSkipIntro;

  /// No description provided for @playerUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get playerUpNext;

  /// No description provided for @playerEndsAt.
  ///
  /// In en, this message translates to:
  /// **'Ends at {time}'**
  String playerEndsAt(String time);

  /// No description provided for @playerUpNextPlay.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playerUpNextPlay;

  /// No description provided for @playerUpNextDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get playerUpNextDismiss;

  /// No description provided for @playerLiveStreamEnded.
  ///
  /// In en, this message translates to:
  /// **'Stream ended'**
  String get playerLiveStreamEnded;

  /// No description provided for @playerReturningToMenu.
  ///
  /// In en, this message translates to:
  /// **'Returning to the menu…'**
  String get playerReturningToMenu;

  /// No description provided for @playerLoadingStream.
  ///
  /// In en, this message translates to:
  /// **'Loading stream…'**
  String get playerLoadingStream;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search live TV, movies, and series...'**
  String get searchHint;

  /// No description provided for @searchSectionLiveTv.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get searchSectionLiveTv;

  /// No description provided for @searchSectionMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get searchSectionMovies;

  /// No description provided for @searchSectionSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get searchSectionSeries;

  /// No description provided for @searchSectionRecordings.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get searchSectionRecordings;

  /// No description provided for @vodSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get vodSearchHint;

  /// No description provided for @seriesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get seriesSearchHint;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsGeneralSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, connection, and account'**
  String get settingsGeneralSubtitle;

  /// No description provided for @settingsIntegrations.
  ///
  /// In en, this message translates to:
  /// **'Integrations'**
  String get settingsIntegrations;

  /// No description provided for @settingsIntegrationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'SIMKL, TheIntroDB, and more'**
  String get settingsIntegrationsSubtitle;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Layout, EPG, and display'**
  String get settingsAppearanceSubtitle;

  /// No description provided for @settingsPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsPlayback;

  /// No description provided for @settingsPlaybackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Player, proxy, and DVR'**
  String get settingsPlaybackSubtitle;

  /// No description provided for @settingsReleaseNotesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See what\'s new in this version'**
  String get settingsReleaseNotesSubtitle;

  /// No description provided for @settingsSectionLanguageRegion.
  ///
  /// In en, this message translates to:
  /// **'Language & Region'**
  String get settingsSectionLanguageRegion;

  /// No description provided for @settingsSectionLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get settingsSectionLayout;

  /// No description provided for @settingsSectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsSectionDisplay;

  /// No description provided for @settingsSectionAndroidHomeScreen.
  ///
  /// In en, this message translates to:
  /// **'Android TV home screen'**
  String get settingsSectionAndroidHomeScreen;

  /// No description provided for @settingsAndroidHomeWatchNext.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get settingsAndroidHomeWatchNext;

  /// No description provided for @settingsAndroidHomeWatchNextHint.
  ///
  /// In en, this message translates to:
  /// **'Show Continue Watching, Up Next episodes included, as an M3U TV row on the home screen and in its Watch Next row, with progress bars.'**
  String get settingsAndroidHomeWatchNextHint;

  /// No description provided for @settingsAndroidHomeOnNow.
  ///
  /// In en, this message translates to:
  /// **'On Now channel'**
  String get settingsAndroidHomeOnNow;

  /// No description provided for @settingsAndroidHomeOnNowHint.
  ///
  /// In en, this message translates to:
  /// **'Add a home screen row of your Live TV channels and what\'s airing on them, in your Live TV sort order. Kept up to date while the app is closed.'**
  String get settingsAndroidHomeOnNowHint;

  /// No description provided for @settingsAndroidHomeSports.
  ///
  /// In en, this message translates to:
  /// **'Sports channel'**
  String get settingsAndroidHomeSports;

  /// No description provided for @settingsAndroidHomeSportsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a home screen row of today\'s games that your channels carry, as Home\'s Sports row lists them.'**
  String get settingsAndroidHomeSportsHint;

  /// No description provided for @settingsSectionFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get settingsSectionFilters;

  /// No description provided for @settingsSectionStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get settingsSectionStreaming;

  /// No description provided for @settingsSectionLiveTv.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get settingsSectionLiveTv;

  /// No description provided for @settingsSectionServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get settingsSectionServices;

  /// No description provided for @settingsIntroDb.
  ///
  /// In en, this message translates to:
  /// **'TheIntroDB'**
  String get settingsIntroDb;

  /// No description provided for @settingsIntroDbSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show Skip Intro and Skip Credits prompts using community timestamps'**
  String get settingsIntroDbSubtitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLangEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLangEnglish;

  /// No description provided for @settingsLangGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get settingsLangGerman;

  /// No description provided for @settingsLangSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get settingsLangSpanish;

  /// No description provided for @settingsLangFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get settingsLangFrench;

  /// No description provided for @settingsLangChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Simplified)'**
  String get settingsLangChinese;

  /// No description provided for @settingsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get settingsConnection;

  /// No description provided for @settingsStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get settingsStatusConnected;

  /// No description provided for @settingsStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get settingsStatusUnavailable;

  /// No description provided for @settingsStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get settingsStatusLabel;

  /// No description provided for @settingsSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get settingsSourceLabel;

  /// No description provided for @settingsServerTimezone.
  ///
  /// In en, this message translates to:
  /// **'Server Timezone'**
  String get settingsServerTimezone;

  /// No description provided for @settingsLastError.
  ///
  /// In en, this message translates to:
  /// **'Last error'**
  String get settingsLastError;

  /// No description provided for @settingsRetryConnection.
  ///
  /// In en, this message translates to:
  /// **'Retry connection'**
  String get settingsRetryConnection;

  /// No description provided for @settingsEditServer.
  ///
  /// In en, this message translates to:
  /// **'Edit server settings'**
  String get settingsEditServer;

  /// No description provided for @settingsActiveViewer.
  ///
  /// In en, this message translates to:
  /// **'Active Viewer'**
  String get settingsActiveViewer;

  /// No description provided for @settingsClearCacheConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear & Refresh'**
  String get settingsClearCacheConfirm;

  /// No description provided for @settingsCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared. Content is refreshing in the background.'**
  String get settingsCacheCleared;

  /// No description provided for @settingsClearCacheEpgHint.
  ///
  /// In en, this message translates to:
  /// **'The current guide stays visible while it reloads'**
  String get settingsClearCacheEpgHint;

  /// No description provided for @settingsClearCacheImagesHint.
  ///
  /// In en, this message translates to:
  /// **'Posters and logos reload as you browse'**
  String get settingsClearCacheImagesHint;

  /// No description provided for @settingsEpgCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Guide data is refreshing in the background.'**
  String get settingsEpgCacheCleared;

  /// No description provided for @settingsImageCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Image cache cleared.'**
  String get settingsImageCacheCleared;

  /// No description provided for @settingsCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cached content loads instantly. Data refreshes automatically in the background.'**
  String get settingsCacheSubtitle;

  /// No description provided for @settingsStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get settingsStorage;

  /// No description provided for @settingsStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cached playlists, guide and artwork'**
  String get settingsStorageSubtitle;

  /// No description provided for @settingsStorageTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get settingsStorageTotal;

  /// No description provided for @settingsStorageGuide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get settingsStorageGuide;

  /// No description provided for @settingsStorageArtwork.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get settingsStorageArtwork;

  /// No description provided for @settingsStorageCalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating...'**
  String get settingsStorageCalculating;

  /// No description provided for @settingsStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get settingsStorageUnavailable;

  /// No description provided for @settingsStorageItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String settingsStorageItems(int count);

  /// No description provided for @settingsStorageNotStored.
  ///
  /// In en, this message translates to:
  /// **'Not stored on this device'**
  String get settingsStorageNotStored;

  /// No description provided for @settingsStorageKeepPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists kept on this device'**
  String get settingsStorageKeepPlaylists;

  /// No description provided for @settingsStorageKeepPlaylistsValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Only the active playlist} other{The {count} most recent}}'**
  String settingsStorageKeepPlaylistsValue(int count);

  /// No description provided for @settingsStorageClearPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear stored content?'**
  String get settingsStorageClearPlaylistTitle;

  /// No description provided for @settingsStorageClearPlaylistBody.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s channels, movies, series and guide are removed from this device. They download again the next time you switch to it.'**
  String settingsStorageClearPlaylistBody(String name);

  /// No description provided for @settingsStorageClearActiveBody.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s channels, movies and series are removed and downloaded again now.'**
  String settingsStorageClearActiveBody(String name);

  /// No description provided for @settingsStorageClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get settingsStorageClear;

  /// No description provided for @settingsStorageCleared.
  ///
  /// In en, this message translates to:
  /// **'Stored content cleared.'**
  String get settingsStorageCleared;

  /// No description provided for @settingsStorageGuideData.
  ///
  /// In en, this message translates to:
  /// **'Guide data'**
  String get settingsStorageGuideData;

  /// No description provided for @settingsStorageProgrammes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 programme} other{{count} programmes}}'**
  String settingsStorageProgrammes(int count);

  /// No description provided for @settingsStorageClearGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Refresh guide data?'**
  String get settingsStorageClearGuideTitle;

  /// No description provided for @settingsStorageArtworkCache.
  ///
  /// In en, this message translates to:
  /// **'Artwork cache'**
  String get settingsStorageArtworkCache;

  /// No description provided for @settingsStorageClearArtworkTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear artwork?'**
  String get settingsStorageClearArtworkTitle;

  /// No description provided for @settingsStorageClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear everything'**
  String get settingsStorageClearAll;

  /// No description provided for @settingsStorageClearAllBody.
  ///
  /// In en, this message translates to:
  /// **'Your other playlists\' stored content and all artwork are removed. The active playlist\'s channels, movies, series and guide download again now.'**
  String get settingsStorageClearAllBody;

  /// No description provided for @settingsEpgRefreshInterval.
  ///
  /// In en, this message translates to:
  /// **'EPG refresh interval'**
  String get settingsEpgRefreshInterval;

  /// No description provided for @settingsEpgDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String settingsEpgDurationMinutes(int count);

  /// No description provided for @settingsEpgDurationHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get settingsEpgDurationHour;

  /// No description provided for @settingsEpgDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{count} hours'**
  String settingsEpgDurationHours(int count);

  /// No description provided for @settingsManageViewers.
  ///
  /// In en, this message translates to:
  /// **'Manage Viewers'**
  String get settingsManageViewers;

  /// No description provided for @settingsAddViewer.
  ///
  /// In en, this message translates to:
  /// **'Add New Viewer'**
  String get settingsAddViewer;

  /// No description provided for @settingsSwitchViewer.
  ///
  /// In en, this message translates to:
  /// **'Switch Viewer'**
  String get settingsSwitchViewer;

  /// No description provided for @settingsViewerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Viewer name'**
  String get settingsViewerNameLabel;

  /// No description provided for @settingsCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get settingsCreate;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsProxyPlayback.
  ///
  /// In en, this message translates to:
  /// **'Proxy Playback'**
  String get settingsProxyPlayback;

  /// No description provided for @settingsProxyPlaybackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream through the m3u-editor proxy with an optional transcoding profile for this device.'**
  String get settingsProxyPlaybackSubtitle;

  /// No description provided for @settingsProxyUse.
  ///
  /// In en, this message translates to:
  /// **'Use proxy'**
  String get settingsProxyUse;

  /// No description provided for @settingsProxyForced.
  ///
  /// In en, this message translates to:
  /// **'The proxy is enabled at the playlist level and cannot be turned off.'**
  String get settingsProxyForced;

  /// No description provided for @settingsProxyLiveProfile.
  ///
  /// In en, this message translates to:
  /// **'Live transcoding profile'**
  String get settingsProxyLiveProfile;

  /// No description provided for @settingsProxyVodProfile.
  ///
  /// In en, this message translates to:
  /// **'VOD & Series transcoding profile'**
  String get settingsProxyVodProfile;

  /// No description provided for @settingsProxyProfileDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get settingsProxyProfileDefault;

  /// No description provided for @settingsProxyProfileDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct (no transcoding)'**
  String get settingsProxyProfileDirect;

  /// No description provided for @settingsProxyNoProfiles.
  ///
  /// In en, this message translates to:
  /// **'No transcoding profiles available — streams use the direct proxy.'**
  String get settingsProxyNoProfiles;

  /// No description provided for @settingsDvr.
  ///
  /// In en, this message translates to:
  /// **'DVR'**
  String get settingsDvr;

  /// No description provided for @settingsDvrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Settings for recorded content playback.'**
  String get settingsDvrSubtitle;

  /// No description provided for @settingsComskip.
  ///
  /// In en, this message translates to:
  /// **'Commercial Skipping'**
  String get settingsComskip;

  /// No description provided for @settingsComskipSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Controls how the player reacts to commercial breaks detected in DVR recordings.'**
  String get settingsComskipSubtitle;

  /// No description provided for @settingsComskipAutoSkip.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip commercials'**
  String get settingsComskipAutoSkip;

  /// No description provided for @settingsParentalControls.
  ///
  /// In en, this message translates to:
  /// **'Parental controls'**
  String get settingsParentalControls;

  /// No description provided for @settingsParentalControlsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide chosen categories behind a PIN'**
  String get settingsParentalControlsSubtitle;

  /// No description provided for @settingsParentalControlsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Lock categories with a PIN'**
  String get settingsParentalControlsEnabled;

  /// No description provided for @settingsParentalControlsEnabledHint.
  ///
  /// In en, this message translates to:
  /// **'Locked categories are hidden everywhere in the app until the PIN is entered.'**
  String get settingsParentalControlsEnabledHint;

  /// No description provided for @settingsParentalControlsChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get settingsParentalControlsChangePin;

  /// No description provided for @settingsParentalControlsAutoLockAdult.
  ///
  /// In en, this message translates to:
  /// **'Lock adult categories automatically'**
  String get settingsParentalControlsAutoLockAdult;

  /// No description provided for @settingsParentalControlsAutoLockAdultHint.
  ///
  /// In en, this message translates to:
  /// **'Categories named like 18+, XXX or Adults, new ones included'**
  String get settingsParentalControlsAutoLockAdultHint;

  /// No description provided for @settingsParentalControlsShowLocked.
  ///
  /// In en, this message translates to:
  /// **'Show locked content'**
  String get settingsParentalControlsShowLocked;

  /// No description provided for @settingsParentalControlsShowLockedHint.
  ///
  /// In en, this message translates to:
  /// **'Locks again when you leave the app or after 30 minutes without use'**
  String get settingsParentalControlsShowLockedHint;

  /// No description provided for @settingsParentalControlsLockedCategories.
  ///
  /// In en, this message translates to:
  /// **'Locked categories'**
  String get settingsParentalControlsLockedCategories;

  /// No description provided for @settingsParentalControlsLockedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{None locked} =1{1 locked} other{{count} locked}}'**
  String settingsParentalControlsLockedCount(int count);

  /// No description provided for @settingsParentalControlsAutoLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked automatically'**
  String get settingsParentalControlsAutoLocked;

  /// No description provided for @settingsParentalControlsNoCategories.
  ///
  /// In en, this message translates to:
  /// **'No categories in this playlist'**
  String get settingsParentalControlsNoCategories;

  /// No description provided for @settingsParentalPinEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get settingsParentalPinEnter;

  /// No description provided for @settingsParentalPinChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a PIN'**
  String get settingsParentalPinChoose;

  /// No description provided for @settingsParentalPinRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat the PIN'**
  String get settingsParentalPinRepeat;

  /// No description provided for @settingsParentalPinHint.
  ///
  /// In en, this message translates to:
  /// **'4 to 8 digits'**
  String get settingsParentalPinHint;

  /// No description provided for @settingsParentalPinWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get settingsParentalPinWrong;

  /// No description provided for @settingsParentalPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The PINs don\'t match'**
  String get settingsParentalPinMismatch;

  /// No description provided for @settingsParentalPinSubmit.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get settingsParentalPinSubmit;

  /// No description provided for @settingsParentalPinLockedOut.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{Too many wrong PINs. Try again in 1 minute.} other{Too many wrong PINs. Try again in {minutes} minutes.}}'**
  String settingsParentalPinLockedOut(int minutes);

  /// No description provided for @settingsDisconnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect?'**
  String get settingsDisconnectTitle;

  /// No description provided for @settingsDisconnectBody.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out and will need to re-enter your credentials to reconnect.'**
  String get settingsDisconnectBody;

  /// No description provided for @settingsDisconnectConfirm.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get settingsDisconnectConfirm;

  /// No description provided for @settingsPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get settingsPlaylists;

  /// No description provided for @settingsPlaylistActive.
  ///
  /// In en, this message translates to:
  /// **'Active playlist'**
  String get settingsPlaylistActive;

  /// No description provided for @settingsAddPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add Playlist'**
  String get settingsAddPlaylist;

  /// No description provided for @settingsSwitchPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Switch to Playlist'**
  String get settingsSwitchPlaylist;

  /// No description provided for @settingsRenamePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Rename Playlist'**
  String get settingsRenamePlaylist;

  /// No description provided for @settingsRemovePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove Playlist'**
  String get settingsRemovePlaylist;

  /// No description provided for @settingsRemovePlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove playlist?'**
  String get settingsRemovePlaylistTitle;

  /// No description provided for @settingsRemovePlaylistBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be removed from this device. You can add it again at any time.'**
  String settingsRemovePlaylistBody(String name);

  /// No description provided for @settingsDisconnectBodyOtherPlaylists.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out of this playlist and it will be removed from this device. Your other saved playlists stay available to reconnect.'**
  String get settingsDisconnectBodyOtherPlaylists;

  /// No description provided for @settingsPlaylistNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsPlaylistNameLabel;

  /// No description provided for @settingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSave;

  /// No description provided for @settingsSwitchPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t switch playlists: {error}'**
  String settingsSwitchPlaylistFailed(String error);

  /// No description provided for @settingsTabSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingsTabSaved;

  /// No description provided for @settingsSavedPlaylistsTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved Playlists'**
  String get settingsSavedPlaylistsTitle;

  /// No description provided for @settingsSavedPlaylistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reconnect to a playlist saved on this device, or add a new one from Pair or Sign In.'**
  String get settingsSavedPlaylistsSubtitle;

  /// No description provided for @settingsApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get settingsApp;

  /// No description provided for @settingsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsAppVersion;

  /// No description provided for @settingsAppUpdateStatus.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get settingsAppUpdateStatus;

  /// No description provided for @settingsAppVersionChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get settingsAppVersionChecking;

  /// No description provided for @settingsAppUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get settingsAppUpToDate;

  /// No description provided for @settingsAppUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available: {version}'**
  String settingsAppUpdateAvailable(String version);

  /// No description provided for @settingsAppUpdateNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'App update available'**
  String get settingsAppUpdateNoticeTitle;

  /// No description provided for @settingsAppUpdateNoticeBody.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready to install.'**
  String settingsAppUpdateNoticeBody(String version);

  /// No description provided for @appUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update M3U TV'**
  String get appUpdateTitle;

  /// No description provided for @appUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get appUpdateInstall;

  /// No description provided for @appUpdateNoticeInstallBody.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready. Select to download and install it.'**
  String appUpdateNoticeInstallBody(String version);

  /// No description provided for @appUpdatePermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'To update itself, M3U TV needs permission to install apps. Open settings, allow M3U TV to install unknown apps, then come back here.'**
  String get appUpdatePermissionMessage;

  /// No description provided for @appUpdateOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get appUpdateOpenSettings;

  /// No description provided for @appUpdateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading version {version}...'**
  String appUpdateDownloading(String version);

  /// No description provided for @appUpdateProgress.
  ///
  /// In en, this message translates to:
  /// **'{received} of {total} MB'**
  String appUpdateProgress(String received, String total);

  /// No description provided for @appUpdateProgressUnknown.
  ///
  /// In en, this message translates to:
  /// **'{received} MB'**
  String appUpdateProgressUnknown(String received);

  /// No description provided for @appUpdateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm the update when Android asks. M3U TV will close while it installs; open it again to use the new version.'**
  String get appUpdateConfirm;

  /// No description provided for @appUpdateRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get appUpdateRetry;

  /// No description provided for @appUpdateDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'The download failed. Check your connection and try again.'**
  String get appUpdateDownloadFailed;

  /// No description provided for @appUpdateChecksumFailed.
  ///
  /// In en, this message translates to:
  /// **'The download didn\'t match the published checksum, so it was discarded. Try again.'**
  String get appUpdateChecksumFailed;

  /// No description provided for @appUpdateCancelled.
  ///
  /// In en, this message translates to:
  /// **'The update was cancelled.'**
  String get appUpdateCancelled;

  /// No description provided for @appUpdateConflict.
  ///
  /// In en, this message translates to:
  /// **'Android won\'t update this copy of M3U TV in place because it was installed from a different source (such as Google Play). Uninstall it, then install the latest version from GitHub.'**
  String get appUpdateConflict;

  /// No description provided for @appUpdateStorage.
  ///
  /// In en, this message translates to:
  /// **'There isn\'t enough free space to install the update.'**
  String get appUpdateStorage;

  /// No description provided for @appUpdateInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'The update couldn\'t be installed: {reason}'**
  String appUpdateInstallFailed(String reason);

  /// No description provided for @settingsAppScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan to open on your phone'**
  String get settingsAppScanQr;

  /// No description provided for @settingsReleaseNotesTab.
  ///
  /// In en, this message translates to:
  /// **'What\'s New'**
  String get settingsReleaseNotesTab;

  /// No description provided for @settingsReleaseNotesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading release notes…'**
  String get settingsReleaseNotesLoading;

  /// No description provided for @settingsReleaseNotesError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load release notes. Check your connection and try again.'**
  String get settingsReleaseNotesError;

  /// No description provided for @settingsReleaseNotesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get settingsReleaseNotesRetry;

  /// No description provided for @settingsReleaseNotesCurrentBadge.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get settingsReleaseNotesCurrentBadge;

  /// No description provided for @settingsReleaseNotesNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get settingsReleaseNotesNewBadge;

  /// No description provided for @settingsReleaseNotesYouAreOn.
  ///
  /// In en, this message translates to:
  /// **'You\'re on {version}'**
  String settingsReleaseNotesYouAreOn(String version);

  /// No description provided for @settingsReleaseNotesNewerCount.
  ///
  /// In en, this message translates to:
  /// **'{count} newer'**
  String settingsReleaseNotesNewerCount(int count);

  /// No description provided for @settingsReleaseNotesUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version'**
  String get settingsReleaseNotesUpToDate;

  /// No description provided for @settingsReleaseNotesNoneForVersion.
  ///
  /// In en, this message translates to:
  /// **'No notes for this release.'**
  String get settingsReleaseNotesNoneForVersion;

  /// No description provided for @settingsReleaseNotesSelectVersion.
  ///
  /// In en, this message translates to:
  /// **'Select a version'**
  String get settingsReleaseNotesSelectVersion;

  /// No description provided for @settingsReleaseNotesFeatureCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 feature} other{{count} features}}'**
  String settingsReleaseNotesFeatureCount(int count);

  /// No description provided for @settingsReleaseNotesFixCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 fix} other{{count} fixes}}'**
  String settingsReleaseNotesFixCount(int count);

  /// No description provided for @settingsReleaseNotesOlder.
  ///
  /// In en, this message translates to:
  /// **'Older version'**
  String get settingsReleaseNotesOlder;

  /// No description provided for @settingsReleaseNotesNewer.
  ///
  /// In en, this message translates to:
  /// **'Newer version'**
  String get settingsReleaseNotesNewer;

  /// No description provided for @settingsReleaseNotesHintVersions.
  ///
  /// In en, this message translates to:
  /// **'Change version'**
  String get settingsReleaseNotesHintVersions;

  /// No description provided for @settingsReleaseNotesHintScroll.
  ///
  /// In en, this message translates to:
  /// **'Scroll'**
  String get settingsReleaseNotesHintScroll;

  /// No description provided for @settingsFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get settingsFillAllFields;

  /// No description provided for @settingsConnectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Connection Settings'**
  String get settingsConnectionSettings;

  /// No description provided for @settingsConnectionSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your Xtream codes details'**
  String get settingsConnectionSettingsSubtitle;

  /// No description provided for @settingsConnectionSettingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Use the playlist Xtream connection details from m3u-editor, not your m3u-editor web login. You need the server URL, Xtream username and Xtream password.'**
  String get settingsConnectionSettingsHelp;

  /// No description provided for @settingsServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get settingsServerUrl;

  /// No description provided for @settingsServerUrlLocked.
  ///
  /// In en, this message translates to:
  /// **'Using this app\'s own server'**
  String get settingsServerUrlLocked;

  /// No description provided for @settingsUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get settingsUsername;

  /// No description provided for @settingsPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get settingsPassword;

  /// No description provided for @settingsConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get settingsConnect;

  /// No description provided for @settingsPairWithCode.
  ///
  /// In en, this message translates to:
  /// **'Pair with code'**
  String get settingsPairWithCode;

  /// No description provided for @settingsTabPair.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get settingsTabPair;

  /// No description provided for @settingsTabSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get settingsTabSignIn;

  /// No description provided for @settingsPairTabSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your server address, then pair this TV using a code.'**
  String get settingsPairTabSubtitle;

  /// No description provided for @pairingEnterServerFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter your server URL first'**
  String get pairingEnterServerFirst;

  /// No description provided for @pairingErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Pairing failed or the code expired. Please try again.'**
  String get pairingErrorGeneric;

  /// No description provided for @pairingScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan to open the pairing page on your phone'**
  String get pairingScanQr;

  /// No description provided for @pairingCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get pairingCopyCode;

  /// No description provided for @pairingCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get pairingCodeCopied;

  /// No description provided for @pairingOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get pairingOpenBrowser;

  /// No description provided for @pairingPendingGoTo.
  ///
  /// In en, this message translates to:
  /// **'On your phone or computer, go to:'**
  String get pairingPendingGoTo;

  /// No description provided for @pairingPendingEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code:'**
  String get pairingPendingEnterCode;

  /// No description provided for @pairingPendingWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval…'**
  String get pairingPendingWaiting;

  /// No description provided for @homeContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get homeContinueWatching;

  /// No description provided for @homeNoContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'No Continue Watching available'**
  String get homeNoContinueWatching;

  /// No description provided for @homeViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get homeViewAll;

  /// Subtitle on the Continue Watching row's overflow tile, showing how many additional resumable titles exist beyond the ones shown directly in the row.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more} other{+{count} more}}'**
  String homeContinueWatchingMoreCount(int count);

  /// No description provided for @homeUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get homeUpNext;

  /// No description provided for @homeScreenOnNowChannel.
  ///
  /// In en, this message translates to:
  /// **'On Now'**
  String get homeScreenOnNowChannel;

  /// No description provided for @homeScreenOnNowDescription.
  ///
  /// In en, this message translates to:
  /// **'{channel} · {start} - {end}'**
  String homeScreenOnNowDescription(String channel, String start, String end);

  /// No description provided for @continueWatchingItemUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer available'**
  String get continueWatchingItemUnavailable;

  /// No description provided for @homeNoLiveTv.
  ///
  /// In en, this message translates to:
  /// **'No Live TV available'**
  String get homeNoLiveTv;

  /// No description provided for @homeFavoriteChannels.
  ///
  /// In en, this message translates to:
  /// **'Favorite Channels'**
  String get homeFavoriteChannels;

  /// No description provided for @homeNoFavoriteChannels.
  ///
  /// In en, this message translates to:
  /// **'No favorite channels available'**
  String get homeNoFavoriteChannels;

  /// No description provided for @homeNoMovies.
  ///
  /// In en, this message translates to:
  /// **'No Movies available'**
  String get homeNoMovies;

  /// No description provided for @homeMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get homeMovie;

  /// No description provided for @homeBrowseLiveTv.
  ///
  /// In en, this message translates to:
  /// **'Browse every channel'**
  String get homeBrowseLiveTv;

  /// No description provided for @homeBrowseSports.
  ///
  /// In en, this message translates to:
  /// **'Every game from your leagues, with live scores'**
  String get homeBrowseSports;

  /// Spotlight chip for a game yet to start.
  ///
  /// In en, this message translates to:
  /// **'Starts {time}'**
  String homeSportsStartsAt(String time);

  /// Spotlight footnote: the channels carrying a game.
  ///
  /// In en, this message translates to:
  /// **'On {channels}'**
  String homeSportsOnChannels(String channels);

  /// No description provided for @homeBrowseMovies.
  ///
  /// In en, this message translates to:
  /// **'Browse every movie'**
  String get homeBrowseMovies;

  /// No description provided for @homeBrowseSeries.
  ///
  /// In en, this message translates to:
  /// **'Browse every series'**
  String get homeBrowseSeries;

  /// Rich Home hero line for View all on a custom category row
  ///
  /// In en, this message translates to:
  /// **'Everything in {category}'**
  String homeBrowseCategory(String category);

  /// No description provided for @homeNothingToShow.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet'**
  String get homeNothingToShow;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsTabNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTabNotifications;

  /// No description provided for @notificationsTabChannelSettings.
  ///
  /// In en, this message translates to:
  /// **'Channel Settings'**
  String get notificationsTabChannelSettings;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get notificationsEmpty;

  /// No description provided for @notificationsEmptyFiltered.
  ///
  /// In en, this message translates to:
  /// **'No notifications for your subscribed channels'**
  String get notificationsEmptyFiltered;

  /// No description provided for @notificationsChannelSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Channel subscriptions'**
  String get notificationsChannelSubscriptions;

  /// No description provided for @notificationsChannelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select which channels you want to receive. Leave all unselected to receive everything.'**
  String get notificationsChannelSubtitle;

  /// No description provided for @notificationsAllChannels.
  ///
  /// In en, this message translates to:
  /// **'All channels'**
  String get notificationsAllChannels;

  /// No description provided for @notificationsNoChannels.
  ///
  /// In en, this message translates to:
  /// **'No channels seen yet — they appear here as notifications arrive.'**
  String get notificationsNoChannels;

  /// No description provided for @notificationsJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get notificationsJustNow;

  /// No description provided for @notificationsMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String notificationsMinutesAgo(int count);

  /// No description provided for @notificationsHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String notificationsHoursAgo(int count);

  /// No description provided for @notificationsDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String notificationsDaysAgo(int count);

  /// No description provided for @notificationsReceivedAt.
  ///
  /// In en, this message translates to:
  /// **'Received {time}'**
  String notificationsReceivedAt(String time);

  /// No description provided for @notificationsReadAt.
  ///
  /// In en, this message translates to:
  /// **'Read {time}'**
  String notificationsReadAt(String time);

  /// No description provided for @homeNoSeries.
  ///
  /// In en, this message translates to:
  /// **'No Series available'**
  String get homeNoSeries;

  /// No description provided for @homeDvrRecordings.
  ///
  /// In en, this message translates to:
  /// **'DVR Recordings'**
  String get homeDvrRecordings;

  /// No description provided for @homeDvrRecordingsBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse completed and in-progress recordings'**
  String get homeDvrRecordingsBrowse;

  /// No description provided for @homeSeason.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String homeSeason(int number);

  /// No description provided for @seriesSeasons.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get seriesSeasons;

  /// No description provided for @seriesCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get seriesCast;

  /// No description provided for @relatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Related'**
  String get relatedTitle;

  /// No description provided for @seriesEpisodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String seriesEpisodeCount(int count);

  /// No description provided for @seriesPlayEpisode.
  ///
  /// In en, this message translates to:
  /// **'Play S{season}E{episode}'**
  String seriesPlayEpisode(int season, int episode);

  /// No description provided for @seriesResumeEpisode.
  ///
  /// In en, this message translates to:
  /// **'Resume S{season}E{episode}'**
  String seriesResumeEpisode(int season, int episode);

  /// No description provided for @seriesMarkWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark watched'**
  String get seriesMarkWatched;

  /// No description provided for @seriesMarkUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Mark unwatched'**
  String get seriesMarkUnwatched;

  /// No description provided for @seriesMarkedWatched.
  ///
  /// In en, this message translates to:
  /// **'Marked as watched'**
  String get seriesMarkedWatched;

  /// No description provided for @seriesMarkedUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Marked as unwatched'**
  String get seriesMarkedUnwatched;

  /// No description provided for @seriesMarkSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t sync watched status'**
  String get seriesMarkSyncFailed;

  /// No description provided for @seriesMarkSeasonPrompt.
  ///
  /// In en, this message translates to:
  /// **'Update the watched status for every episode in Season {number}?'**
  String seriesMarkSeasonPrompt(int number);

  /// No description provided for @traktWatchHistory.
  ///
  /// In en, this message translates to:
  /// **'Watch History'**
  String get traktWatchHistory;

  /// No description provided for @traktWatchHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync your watch history with Trakt to track progress across apps and services.'**
  String get traktWatchHistorySubtitle;

  /// No description provided for @traktNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Trakt client credentials are not configured.'**
  String get traktNotConfigured;

  /// No description provided for @traktNotConfiguredHint.
  ///
  /// In en, this message translates to:
  /// **'Register an app at trakt.tv/oauth/applications and set the client ID and secret via --dart-define at build time.'**
  String get traktNotConfiguredHint;

  /// No description provided for @traktConnectPrompt.
  ///
  /// In en, this message translates to:
  /// **'Connect your Trakt account to automatically track what you watch.'**
  String get traktConnectPrompt;

  /// No description provided for @traktConnectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect with Trakt'**
  String get traktConnectButton;

  /// No description provided for @traktScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan to open on your phone'**
  String get traktScanQr;

  /// No description provided for @traktOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get traktOpenBrowser;

  /// No description provided for @traktPendingGoTo.
  ///
  /// In en, this message translates to:
  /// **'On your phone or computer, go to:'**
  String get traktPendingGoTo;

  /// No description provided for @traktPendingEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Then enter this code:'**
  String get traktPendingEnterCode;

  /// No description provided for @traktPendingWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for authorization…'**
  String get traktPendingWaiting;

  /// No description provided for @traktConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to Trakt'**
  String get traktConnected;

  /// No description provided for @traktConnectedAs.
  ///
  /// In en, this message translates to:
  /// **'Connected to Trakt as {account}'**
  String traktConnectedAs(String account);

  /// No description provided for @traktDisconnectButton.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Trakt'**
  String get traktDisconnectButton;

  /// No description provided for @traktName.
  ///
  /// In en, this message translates to:
  /// **'Trakt'**
  String get traktName;

  /// No description provided for @simklName.
  ///
  /// In en, this message translates to:
  /// **'Simkl'**
  String get simklName;

  /// No description provided for @serverWatchHistoryActive.
  ///
  /// In en, this message translates to:
  /// **'M3U Editor sends this login\'s watch progress to {service}.'**
  String serverWatchHistoryActive(String service);

  /// No description provided for @serverWatchHistoryActiveAs.
  ///
  /// In en, this message translates to:
  /// **'M3U Editor sends this login\'s watch progress to {service} as {account}.'**
  String serverWatchHistoryActiveAs(String service, String account);

  /// No description provided for @serverWatchHistoryOverrideHint.
  ///
  /// In en, this message translates to:
  /// **'Connect here to use your own {service} account on this device instead.'**
  String serverWatchHistoryOverrideHint(String service);

  /// No description provided for @serverWatchHistoryOverridden.
  ///
  /// In en, this message translates to:
  /// **'This device sends its playback to the account connected here instead. Disconnect to use the server account instead.'**
  String get serverWatchHistoryOverridden;

  /// No description provided for @simklConnectPrompt.
  ///
  /// In en, this message translates to:
  /// **'Connect your Simkl account to automatically track what you watch.'**
  String get simklConnectPrompt;

  /// No description provided for @simklConnectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect with Simkl'**
  String get simklConnectButton;

  /// No description provided for @simklConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to Simkl'**
  String get simklConnected;

  /// No description provided for @simklConnectedAs.
  ///
  /// In en, this message translates to:
  /// **'Connected to Simkl as {account}'**
  String simklConnectedAs(String account);

  /// No description provided for @simklDisconnectButton.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Simkl'**
  String get simklDisconnectButton;

  /// No description provided for @simklNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Simkl client ID is not configured.'**
  String get simklNotConfigured;

  /// No description provided for @simklNotConfiguredHint.
  ///
  /// In en, this message translates to:
  /// **'Register an app at simkl.com/settings/developer and set the client ID via --dart-define=SIMKL_CLIENT_ID.'**
  String get simklNotConfiguredHint;

  /// No description provided for @mdblistName.
  ///
  /// In en, this message translates to:
  /// **'MDBList'**
  String get mdblistName;

  /// No description provided for @mdblistConnectPrompt.
  ///
  /// In en, this message translates to:
  /// **'Connect your MDBList account to automatically track what you watch.'**
  String get mdblistConnectPrompt;

  /// No description provided for @mdblistConnectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect with MDBList'**
  String get mdblistConnectButton;

  /// No description provided for @mdblistConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to MDBList'**
  String get mdblistConnected;

  /// No description provided for @mdblistConnectedAs.
  ///
  /// In en, this message translates to:
  /// **'Connected to MDBList as {account}'**
  String mdblistConnectedAs(String account);

  /// No description provided for @mdblistDisconnectButton.
  ///
  /// In en, this message translates to:
  /// **'Disconnect MDBList'**
  String get mdblistDisconnectButton;

  /// No description provided for @mdblistNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'MDBList client ID is not configured.'**
  String get mdblistNotConfigured;

  /// No description provided for @mdblistNotConfiguredHint.
  ///
  /// In en, this message translates to:
  /// **'Register an app at mdblist.com/developer and set the client ID via --dart-define=MDBLIST_CLIENT_ID.'**
  String get mdblistNotConfiguredHint;

  /// No description provided for @vodAllMovies.
  ///
  /// In en, this message translates to:
  /// **'All Movies'**
  String get vodAllMovies;

  /// No description provided for @seriesAllSeries.
  ///
  /// In en, this message translates to:
  /// **'All Series'**
  String get seriesAllSeries;

  /// No description provided for @homeConnectedSource.
  ///
  /// In en, this message translates to:
  /// **'Connected source: {label}'**
  String homeConnectedSource(String label);

  /// No description provided for @searchTypeToSearch.
  ///
  /// In en, this message translates to:
  /// **'Type to search'**
  String get searchTypeToSearch;

  /// No description provided for @vodPlayMovie.
  ///
  /// In en, this message translates to:
  /// **'Play movie'**
  String get vodPlayMovie;

  /// No description provided for @vodContinueMovie.
  ///
  /// In en, this message translates to:
  /// **'Continue movie'**
  String get vodContinueMovie;

  /// No description provided for @vodCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get vodCast;

  /// No description provided for @vodDirector.
  ///
  /// In en, this message translates to:
  /// **'Director'**
  String get vodDirector;

  /// No description provided for @vodRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get vodRecorded;

  /// No description provided for @detailDvrBadge.
  ///
  /// In en, this message translates to:
  /// **'DVR'**
  String get detailDvrBadge;

  /// No description provided for @castShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all cast'**
  String get castShowAll;

  /// Trailing label inside the resume button on a VOD detail screen, showing time remaining under an hour.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{1 min left} other{{minutes} min left}}'**
  String vodTimeLeftMinutes(int minutes);

  /// Trailing label inside the resume button on a VOD detail screen, showing time remaining of an hour or more.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m left'**
  String vodTimeLeftHoursMinutes(int hours, int minutes);

  /// No description provided for @navAioStreams.
  ///
  /// In en, this message translates to:
  /// **'AIOStreams'**
  String get navAioStreams;

  /// No description provided for @aiostreamsGetStreams.
  ///
  /// In en, this message translates to:
  /// **'Get Streams'**
  String get aiostreamsGetStreams;

  /// No description provided for @aiostreamsLoadingStreams.
  ///
  /// In en, this message translates to:
  /// **'Loading streams…'**
  String get aiostreamsLoadingStreams;

  /// No description provided for @aiostreamsNoStreams.
  ///
  /// In en, this message translates to:
  /// **'No streams found'**
  String get aiostreamsNoStreams;

  /// No description provided for @aiostreamsSelectStream.
  ///
  /// In en, this message translates to:
  /// **'Select a stream'**
  String get aiostreamsSelectStream;

  /// No description provided for @aiostreamsLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get aiostreamsLoadMore;

  /// No description provided for @aiostreamsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search movies & series…'**
  String get aiostreamsSearchHint;

  /// No description provided for @aiostrreamsCatalogEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get aiostrreamsCatalogEmpty;

  /// No description provided for @aiostreamsToggleFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get aiostreamsToggleFavorite;

  /// No description provided for @aiostreamsMyFavorites.
  ///
  /// In en, this message translates to:
  /// **'My Favorites'**
  String get aiostreamsMyFavorites;

  /// No description provided for @aiostreamsContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get aiostreamsContinueWatching;

  /// No description provided for @aiostreamsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search AIOStreams'**
  String get aiostreamsSearch;

  /// No description provided for @aiostreamsSearchResults.
  ///
  /// In en, this message translates to:
  /// **'Search Results'**
  String get aiostreamsSearchResults;

  /// No description provided for @aiostreamsNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get aiostreamsNoResults;

  /// No description provided for @aiostreamsSearchAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get aiostreamsSearchAll;

  /// No description provided for @requestsTitle.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get requestsTitle;

  /// No description provided for @requestsTabSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get requestsTabSearch;

  /// No description provided for @requestsTabMyRequests.
  ///
  /// In en, this message translates to:
  /// **'My Requests'**
  String get requestsTabMyRequests;

  /// No description provided for @requestsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get requestsSearchHint;

  /// No description provided for @requestsNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get requestsNoResults;

  /// No description provided for @requestsAlreadyAvailable.
  ///
  /// In en, this message translates to:
  /// **'Already available'**
  String get requestsAlreadyAvailable;

  /// No description provided for @requestsAlreadyRequested.
  ///
  /// In en, this message translates to:
  /// **'Already requested'**
  String get requestsAlreadyRequested;

  /// No description provided for @requestsRequestButton.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get requestsRequestButton;

  /// No description provided for @requestsSeasonsHeading.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get requestsSeasonsHeading;

  /// No description provided for @requestsSeasonSpecials.
  ///
  /// In en, this message translates to:
  /// **'Specials'**
  String get requestsSeasonSpecials;

  /// No description provided for @requestsSelectAllSeasons.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get requestsSelectAllSeasons;

  /// No description provided for @requestsClearSeasons.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get requestsClearSeasons;

  /// No description provided for @requestsSubmitted.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" was requested'**
  String requestsSubmitted(String title);

  /// No description provided for @requestsSubmittedPendingApproval.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" was sent for approval'**
  String requestsSubmittedPendingApproval(String title);

  /// No description provided for @requestsSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not request \"{title}\": {error}'**
  String requestsSubmitFailed(String title, String error);

  /// No description provided for @requestsMyRequestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t requested anything yet'**
  String get requestsMyRequestsEmpty;

  /// No description provided for @requestsDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get requestsDismiss;

  /// No description provided for @requestsDismissFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not dismiss request: {error}'**
  String requestsDismissFailed(String error);

  /// No description provided for @requestsStatusPendingApproval.
  ///
  /// In en, this message translates to:
  /// **'Pending Approval'**
  String get requestsStatusPendingApproval;

  /// No description provided for @requestsStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get requestsStatusApproved;

  /// No description provided for @requestsStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get requestsStatusRejected;

  /// No description provided for @requestsStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get requestsStatusCompleted;

  /// No description provided for @requestsStatusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get requestsStatusUnknown;

  /// No description provided for @dvrRecordingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get dvrRecordingsTitle;

  /// No description provided for @dvrRecordingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Completed recordings and currently recording programmes'**
  String get dvrRecordingsSubtitle;

  /// No description provided for @dvrNoRecordings.
  ///
  /// In en, this message translates to:
  /// **'No DVR recordings available'**
  String get dvrNoRecordings;

  /// No description provided for @dvrNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Please connect to your service in Settings'**
  String get dvrNotConfigured;

  /// No description provided for @dvrCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dvrCancel;

  /// No description provided for @dvrDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get dvrDelete;

  /// No description provided for @dvrStopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop recording — {title}'**
  String dvrStopTitle(String title);

  /// No description provided for @dvrStopMessage.
  ///
  /// In en, this message translates to:
  /// **'Keep it in your recordings list, or delete it now?'**
  String get dvrStopMessage;

  /// No description provided for @dvrStopKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep recording'**
  String get dvrStopKeep;

  /// No description provided for @dvrStopDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get dvrStopDelete;

  /// No description provided for @dvrStopBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get dvrStopBack;

  /// No description provided for @dvrCancelSuccess.
  ///
  /// In en, this message translates to:
  /// **'Recording cancelled'**
  String get dvrCancelSuccess;

  /// No description provided for @dvrCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel recording'**
  String get dvrCancelFailed;

  /// No description provided for @dvrDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete recording?'**
  String get dvrDeleteTitle;

  /// No description provided for @dvrDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This recording will be deleted permanently.'**
  String get dvrDeleteMessage;

  /// No description provided for @dvrDeleteDismiss.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get dvrDeleteDismiss;

  /// No description provided for @dvrDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get dvrDeleteConfirm;

  /// No description provided for @dvrDeleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Recording deleted'**
  String get dvrDeleteSuccess;

  /// No description provided for @dvrDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete recording'**
  String get dvrDeleteFailed;

  /// No description provided for @liveTvStopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop Recording'**
  String get liveTvStopRecording;

  /// No description provided for @playerEnterFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get playerEnterFullscreen;

  /// No description provided for @playerExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get playerExitFullscreen;

  /// No description provided for @playerMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get playerMinimize;

  /// No description provided for @playerExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get playerExpand;

  /// No description provided for @playerSeekUnavailableTranscoding.
  ///
  /// In en, this message translates to:
  /// **'Seeking isn\'t available while transcoding'**
  String get playerSeekUnavailableTranscoding;

  /// No description provided for @playerRecordNowTooltip.
  ///
  /// In en, this message translates to:
  /// **'Record current program'**
  String get playerRecordNowTooltip;

  /// No description provided for @playerStopRecordingTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get playerStopRecordingTooltip;

  /// No description provided for @dvrMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get dvrMoreActions;

  /// No description provided for @dvrPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get dvrPlay;

  /// No description provided for @dvrSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get dvrSelect;

  /// No description provided for @dvrStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get dvrStop;

  /// No description provided for @dvrStatusRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get dvrStatusRecording;

  /// No description provided for @dvrStatusScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get dvrStatusScheduled;

  /// No description provided for @dvrStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get dvrStatusFailed;

  /// No description provided for @dvrExitSelection.
  ///
  /// In en, this message translates to:
  /// **'Exit selection'**
  String get dvrExitSelection;

  /// No description provided for @dvrSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items selected} one{1 item selected} other{{count} items selected}}'**
  String dvrSelectedCount(int count);

  /// No description provided for @dvrStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'DVR Storage'**
  String get dvrStorageTitle;

  /// No description provided for @dvrStorageUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get dvrStorageUnlimited;

  /// No description provided for @dvrStorageUsedUnlimited.
  ///
  /// In en, this message translates to:
  /// **'{used} used'**
  String dvrStorageUsedUnlimited(String used);

  /// No description provided for @dvrStorageUsedWithQuota.
  ///
  /// In en, this message translates to:
  /// **'{used} of {quota} used'**
  String dvrStorageUsedWithQuota(String used, String quota);

  /// No description provided for @dvrStorageRecordingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} recordings'**
  String dvrStorageRecordingCount(int count);

  /// No description provided for @dvrSeriesChannel.
  ///
  /// In en, this message translates to:
  /// **'Channel'**
  String get dvrSeriesChannel;

  /// No description provided for @dvrSeriesStartEarly.
  ///
  /// In en, this message translates to:
  /// **'Start early'**
  String get dvrSeriesStartEarly;

  /// No description provided for @dvrSeriesUseDefault.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get dvrSeriesUseDefault;

  /// No description provided for @dvrEpisodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String dvrEpisodeCount(int count);

  /// No description provided for @dvrDeleteSeriesRule.
  ///
  /// In en, this message translates to:
  /// **'Delete rule'**
  String get dvrDeleteSeriesRule;

  /// No description provided for @dvrEditSeriesRule.
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get dvrEditSeriesRule;

  /// No description provided for @dvrUpdateSeriesRuleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update series rule'**
  String get dvrUpdateSeriesRuleFailed;

  /// No description provided for @dvrSeriesSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get dvrSeriesSave;

  /// No description provided for @dvrSeriesSecondsSuffix.
  ///
  /// In en, this message translates to:
  /// **'sec'**
  String get dvrSeriesSecondsSuffix;

  /// No description provided for @dvrSeriesMode.
  ///
  /// In en, this message translates to:
  /// **'Series mode'**
  String get dvrSeriesMode;

  /// No description provided for @dvrUpdateSeriesRuleSuccess.
  ///
  /// In en, this message translates to:
  /// **'Series rule updated'**
  String get dvrUpdateSeriesRuleSuccess;

  /// No description provided for @dvrSeriesModeAll.
  ///
  /// In en, this message translates to:
  /// **'All episodes'**
  String get dvrSeriesModeAll;

  /// No description provided for @dvrSeriesMatchModeStartsWith.
  ///
  /// In en, this message translates to:
  /// **'Starts with'**
  String get dvrSeriesMatchModeStartsWith;

  /// No description provided for @dvrDeleteSeriesRuleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this series rule?'**
  String get dvrDeleteSeriesRuleConfirm;

  /// No description provided for @dvrSeriesCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dvrSeriesCancel;

  /// No description provided for @dvrDeleteSeriesRuleSuccess.
  ///
  /// In en, this message translates to:
  /// **'Series rule deleted'**
  String get dvrDeleteSeriesRuleSuccess;

  /// No description provided for @dvrSeriesRulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get dvrSeriesRulesTitle;

  /// No description provided for @dvrSeriesMatchModeContains.
  ///
  /// In en, this message translates to:
  /// **'Contains'**
  String get dvrSeriesMatchModeContains;

  /// No description provided for @dvrSeriesMatchModeExact.
  ///
  /// In en, this message translates to:
  /// **'Exact'**
  String get dvrSeriesMatchModeExact;

  /// No description provided for @dvrSeriesModeUseDefault.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get dvrSeriesModeUseDefault;

  /// No description provided for @dvrSeriesModeNewFlag.
  ///
  /// In en, this message translates to:
  /// **'New only'**
  String get dvrSeriesModeNewFlag;

  /// No description provided for @dvrDeleteSeriesRuleFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete series rule'**
  String get dvrDeleteSeriesRuleFailed;

  /// No description provided for @dvrSeriesKeepLast.
  ///
  /// In en, this message translates to:
  /// **'Keep last'**
  String get dvrSeriesKeepLast;

  /// No description provided for @dvrSeriesModeUniqueSe.
  ///
  /// In en, this message translates to:
  /// **'Unique S-E'**
  String get dvrSeriesModeUniqueSe;

  /// No description provided for @dvrSeriesAnyChannel.
  ///
  /// In en, this message translates to:
  /// **'Any channel'**
  String get dvrSeriesAnyChannel;

  /// No description provided for @dvrSeriesMatchMode.
  ///
  /// In en, this message translates to:
  /// **'Match mode'**
  String get dvrSeriesMatchMode;

  /// No description provided for @dvrSeriesEndLate.
  ///
  /// In en, this message translates to:
  /// **'End late'**
  String get dvrSeriesEndLate;

  /// No description provided for @dvrSeriesOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get dvrSeriesOptions;

  /// No description provided for @dvrSeriesOptionsFor.
  ///
  /// In en, this message translates to:
  /// **'Options: {title}'**
  String dvrSeriesOptionsFor(String title);

  /// No description provided for @dvrSeriesAllEpisodesWarning.
  ///
  /// In en, this message translates to:
  /// **'Recording all episodes on any channel may create duplicates — use New only or Unique S-E to deduplicate.'**
  String get dvrSeriesAllEpisodesWarning;

  /// No description provided for @dvrSeriesRulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No series rules'**
  String get dvrSeriesRulesEmpty;

  /// No description provided for @dvrSeriesPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get dvrSeriesPriority;

  /// No description provided for @epgRecordSeries.
  ///
  /// In en, this message translates to:
  /// **'Record Series'**
  String get epgRecordSeries;

  /// No description provided for @epgRecordSeriesSuccess.
  ///
  /// In en, this message translates to:
  /// **'Series recording set for {title}'**
  String epgRecordSeriesSuccess(String title);

  /// No description provided for @epgRecordSeriesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not set series recording'**
  String get epgRecordSeriesFailed;

  /// No description provided for @epgRecordSeriesDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Series recording already set'**
  String get epgRecordSeriesDuplicate;

  /// No description provided for @navShows.
  ///
  /// In en, this message translates to:
  /// **'Shows'**
  String get navShows;

  /// No description provided for @showAiringNext.
  ///
  /// In en, this message translates to:
  /// **'Next airing'**
  String get showAiringNext;

  /// No description provided for @showAiringNone.
  ///
  /// In en, this message translates to:
  /// **'No upcoming episodes in EPG'**
  String get showAiringNone;

  /// No description provided for @showChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel} other{{count} channels}}'**
  String showChannelCount(int count);

  /// No description provided for @showDeleteRule.
  ///
  /// In en, this message translates to:
  /// **'Delete series rule'**
  String get showDeleteRule;

  /// No description provided for @showDeleteRuleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the series rule for {title}? Future episodes will not be recorded. Recordings already made will not be deleted.'**
  String showDeleteRuleConfirm(String title);

  /// No description provided for @showSeriesRuleActive.
  ///
  /// In en, this message translates to:
  /// **'Series rule active'**
  String get showSeriesRuleActive;

  /// No description provided for @showScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get showScheduled;

  /// No description provided for @showBatchRecord.
  ///
  /// In en, this message translates to:
  /// **'Record ({count})'**
  String showBatchRecord(int count);

  /// No description provided for @showBatchScheduleSummary.
  ///
  /// In en, this message translates to:
  /// **'{scheduled, plural, =1{Recorded 1 episode} other{Recorded {scheduled} episodes}}. {failed, plural, =0{All succeeded.} =1{1 failed.} other{{failed} failed.}}'**
  String showBatchScheduleSummary(int scheduled, int failed);

  /// No description provided for @showBatchScheduleFailures.
  ///
  /// In en, this message translates to:
  /// **'Failed: {titles}'**
  String showBatchScheduleFailures(String titles);

  /// No description provided for @showDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Show details'**
  String get showDetailTitle;

  /// No description provided for @showEpisodesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String showEpisodesCount(int count);

  /// No description provided for @showRecordSeries.
  ///
  /// In en, this message translates to:
  /// **'Record Series'**
  String get showRecordSeries;

  /// No description provided for @showRecordSeriesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Record every episode of {title} on {channel}?'**
  String showRecordSeriesConfirm(String title, String channel);

  /// No description provided for @showRecordSeriesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not set series recording for {title}'**
  String showRecordSeriesFailed(String title);

  /// No description provided for @showRecordSeriesSuccess.
  ///
  /// In en, this message translates to:
  /// **'Series recording set for {title}'**
  String showRecordSeriesSuccess(String title);

  /// No description provided for @showRecordSeriesDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Series recording already set for {title}'**
  String showRecordSeriesDuplicate(String title);

  /// No description provided for @showsError.
  ///
  /// In en, this message translates to:
  /// **'Could not search shows'**
  String get showsError;

  /// No description provided for @showsNoResults.
  ///
  /// In en, this message translates to:
  /// **'No shows match your search'**
  String get showsNoResults;

  /// No description provided for @showsSearchError.
  ///
  /// In en, this message translates to:
  /// **'Search failed'**
  String get showsSearchError;

  /// No description provided for @showsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search shows by title'**
  String get showsSearchHint;

  /// No description provided for @showsTitle.
  ///
  /// In en, this message translates to:
  /// **'Shows'**
  String get showsTitle;

  /// No description provided for @showNotFound.
  ///
  /// In en, this message translates to:
  /// **'Show \"{title}\" not found'**
  String showNotFound(String title);

  /// No description provided for @settingsView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get settingsView;

  /// No description provided for @mediaBrowseTab.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get mediaBrowseTab;

  /// No description provided for @settingsMediaBrowseLayout.
  ///
  /// In en, this message translates to:
  /// **'Movies and Series layout'**
  String get settingsMediaBrowseLayout;

  /// No description provided for @settingsMediaBrowseLayoutList.
  ///
  /// In en, this message translates to:
  /// **'Category list'**
  String get settingsMediaBrowseLayoutList;

  /// No description provided for @settingsMediaBrowseLayoutRows.
  ///
  /// In en, this message translates to:
  /// **'Category rows'**
  String get settingsMediaBrowseLayoutRows;

  /// No description provided for @settingsPosterSize.
  ///
  /// In en, this message translates to:
  /// **'Poster size'**
  String get settingsPosterSize;

  /// No description provided for @settingsPosterSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get settingsPosterSizeLarge;

  /// No description provided for @settingsPosterSizeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsPosterSizeNormal;

  /// No description provided for @settingsPosterSizeCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get settingsPosterSizeCompact;

  /// No description provided for @settingsLiveTvLayout.
  ///
  /// In en, this message translates to:
  /// **'Live TV layout'**
  String get settingsLiveTvLayout;

  /// No description provided for @settingsLiveTvLayoutList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get settingsLiveTvLayoutList;

  /// No description provided for @settingsLiveTvLayoutGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get settingsLiveTvLayoutGrid;

  /// No description provided for @settingsLiveTvLayoutTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get settingsLiveTvLayoutTimeline;

  /// No description provided for @settingsLiveTvChannelColumn.
  ///
  /// In en, this message translates to:
  /// **'Live TV channels column'**
  String get settingsLiveTvChannelColumn;

  /// No description provided for @settingsLiveTvChannelColumnLogoTitle.
  ///
  /// In en, this message translates to:
  /// **'Logo + Title'**
  String get settingsLiveTvChannelColumnLogoTitle;

  /// No description provided for @settingsLiveTvChannelColumnLogoOnly.
  ///
  /// In en, this message translates to:
  /// **'Logo Only'**
  String get settingsLiveTvChannelColumnLogoOnly;

  /// No description provided for @settingsLiveTvChannelColumnTitleOnly.
  ///
  /// In en, this message translates to:
  /// **'Title Only'**
  String get settingsLiveTvChannelColumnTitleOnly;

  /// No description provided for @settingsEpgStartView.
  ///
  /// In en, this message translates to:
  /// **'EPG starts at'**
  String get settingsEpgStartView;

  /// No description provided for @settingsEpgStartViewCurrentTime.
  ///
  /// In en, this message translates to:
  /// **'Current time'**
  String get settingsEpgStartViewCurrentTime;

  /// No description provided for @settingsEpgStartViewPrimeTime.
  ///
  /// In en, this message translates to:
  /// **'Prime time'**
  String get settingsEpgStartViewPrimeTime;

  /// No description provided for @settingsEpgPreviewPlayback.
  ///
  /// In en, this message translates to:
  /// **'Guide preview playback'**
  String get settingsEpgPreviewPlayback;

  /// No description provided for @settingsEpgPreviewPlaybackOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsEpgPreviewPlaybackOff;

  /// No description provided for @settingsEpgPreviewPlaybackPauseToPlay.
  ///
  /// In en, this message translates to:
  /// **'Play after pausing'**
  String get settingsEpgPreviewPlaybackPauseToPlay;

  /// No description provided for @settingsEpgPreviewPlaybackClickToPreview.
  ///
  /// In en, this message translates to:
  /// **'Press OK to preview'**
  String get settingsEpgPreviewPlaybackClickToPreview;

  /// Settings row choosing how the background program guide sync shows its progress: a full toast, a compact indicator, or nothing.
  ///
  /// In en, this message translates to:
  /// **'Guide sync progress'**
  String get settingsGuideSyncIndicator;

  /// No description provided for @settingsGuideSyncIndicatorFull.
  ///
  /// In en, this message translates to:
  /// **'Full notification'**
  String get settingsGuideSyncIndicatorFull;

  /// No description provided for @settingsGuideSyncIndicatorCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get settingsGuideSyncIndicatorCompact;

  /// No description provided for @settingsGuideSyncIndicatorOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsGuideSyncIndicatorOff;

  /// No description provided for @settingsEpgPreviewDelay.
  ///
  /// In en, this message translates to:
  /// **'Preview delay'**
  String get settingsEpgPreviewDelay;

  /// No description provided for @settingsEpgPreviewDelaySeconds.
  ///
  /// In en, this message translates to:
  /// **'{count} seconds'**
  String settingsEpgPreviewDelaySeconds(int count);

  /// No description provided for @settingsFilterPersistence.
  ///
  /// In en, this message translates to:
  /// **'Filter Persistence'**
  String get settingsFilterPersistence;

  /// No description provided for @settingsFilterPersistenceRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember'**
  String get settingsFilterPersistenceRemember;

  /// No description provided for @settingsFilterPersistenceReset.
  ///
  /// In en, this message translates to:
  /// **'Reset Each Time'**
  String get settingsFilterPersistenceReset;

  /// No description provided for @vodSortDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort Movies By'**
  String get vodSortDialogTitle;

  /// No description provided for @seriesSortDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort Series By'**
  String get seriesSortDialogTitle;

  /// No description provided for @mediaSortDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get mediaSortDefault;

  /// No description provided for @mediaSortRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get mediaSortRating;

  /// No description provided for @mediaSortReleaseDateNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest First'**
  String get mediaSortReleaseDateNewest;

  /// No description provided for @mediaSortReleaseDateOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest First'**
  String get mediaSortReleaseDateOldest;

  /// No description provided for @mediaSortTitleAsc.
  ///
  /// In en, this message translates to:
  /// **'Title (A-Z)'**
  String get mediaSortTitleAsc;

  /// No description provided for @mediaSortTitleDesc.
  ///
  /// In en, this message translates to:
  /// **'Title (Z-A)'**
  String get mediaSortTitleDesc;

  /// No description provided for @mediaSortFavoritesFirst.
  ///
  /// In en, this message translates to:
  /// **'Favorites First'**
  String get mediaSortFavoritesFirst;

  /// No description provided for @liveTvSortDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort Channels By'**
  String get liveTvSortDialogTitle;

  /// No description provided for @channelSortPlaylistOrder.
  ///
  /// In en, this message translates to:
  /// **'Playlist Order'**
  String get channelSortPlaylistOrder;

  /// No description provided for @channelSortChannelNumber.
  ///
  /// In en, this message translates to:
  /// **'Channel Number'**
  String get channelSortChannelNumber;

  /// No description provided for @channelSortAlphabeticalAsc.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical (A-Z)'**
  String get channelSortAlphabeticalAsc;

  /// No description provided for @channelSortAlphabeticalDesc.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical (Z-A)'**
  String get channelSortAlphabeticalDesc;

  /// No description provided for @settingsDefaultStartPage.
  ///
  /// In en, this message translates to:
  /// **'Default start page'**
  String get settingsDefaultStartPage;

  /// No description provided for @settingsHomeScreenStyle.
  ///
  /// In en, this message translates to:
  /// **'Home screen'**
  String get settingsHomeScreenStyle;

  /// No description provided for @settingsHomeScreenStyleSimplified.
  ///
  /// In en, this message translates to:
  /// **'Simplified'**
  String get settingsHomeScreenStyleSimplified;

  /// No description provided for @settingsHomeScreenStyleRich.
  ///
  /// In en, this message translates to:
  /// **'Spotlight'**
  String get settingsHomeScreenStyleRich;

  /// No description provided for @settingsMobileHomeSpotlight.
  ///
  /// In en, this message translates to:
  /// **'Home spotlight'**
  String get settingsMobileHomeSpotlight;

  /// No description provided for @settingsMobileHomeSpotlightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Swipe through featured titles at the top of Home'**
  String get settingsMobileHomeSpotlightSubtitle;

  /// No description provided for @settingsSectionPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get settingsSectionPlayer;

  /// No description provided for @settingsVodPlayer.
  ///
  /// In en, this message translates to:
  /// **'Movies and series player'**
  String get settingsVodPlayer;

  /// No description provided for @settingsVodPlayerExoPlayerFirst.
  ///
  /// In en, this message translates to:
  /// **'Try ExoPlayer first'**
  String get settingsVodPlayerExoPlayerFirst;

  /// No description provided for @settingsVodPlayerMpv.
  ///
  /// In en, this message translates to:
  /// **'Use mpv'**
  String get settingsVodPlayerMpv;

  /// No description provided for @settingsHdrMode.
  ///
  /// In en, this message translates to:
  /// **'HDR mode'**
  String get settingsHdrMode;

  /// No description provided for @settingsHdrModeHint.
  ///
  /// In en, this message translates to:
  /// **'Let HDR videos switch the display into HDR mode. Windows and Linux only.'**
  String get settingsHdrModeHint;

  /// No description provided for @settingsMatchRefreshRate.
  ///
  /// In en, this message translates to:
  /// **'Match display refresh rate'**
  String get settingsMatchRefreshRate;

  /// No description provided for @settingsMatchRefreshRateHint.
  ///
  /// In en, this message translates to:
  /// **'Switch the display to the video\'s frame rate when playback starts. Can briefly flash or blank the screen.'**
  String get settingsMatchRefreshRateHint;

  /// No description provided for @settingsDeinterlace.
  ///
  /// In en, this message translates to:
  /// **'Deinterlace video'**
  String get settingsDeinterlace;

  /// No description provided for @settingsDeinterlaceHint.
  ///
  /// In en, this message translates to:
  /// **'Smooth out the comb lines on interlaced channels (such as 1080i and 576i). Uses more CPU.'**
  String get settingsDeinterlaceHint;

  /// No description provided for @settingsSurroundSound.
  ///
  /// In en, this message translates to:
  /// **'Surround sound (HDMI 5.1)'**
  String get settingsSurroundSound;

  /// No description provided for @settingsSurroundSoundHint.
  ///
  /// In en, this message translates to:
  /// **'Output up to 5.1 channels for a surround receiver connected over HDMI. Applies from the next stream you play.'**
  String get settingsSurroundSoundHint;

  /// No description provided for @settingsAudioPassthrough.
  ///
  /// In en, this message translates to:
  /// **'Dolby Digital and DTS passthrough'**
  String get settingsAudioPassthrough;

  /// No description provided for @settingsAudioPassthroughHint.
  ///
  /// In en, this message translates to:
  /// **'Send Dolby Digital and DTS to the receiver undecoded. The receiver then controls the volume, and other formats still play as PCM. Turn off if you hear no sound.'**
  String get settingsAudioPassthroughHint;

  /// No description provided for @settingsHideOverlayOnStart.
  ///
  /// In en, this message translates to:
  /// **'Hide player overlay on start'**
  String get settingsHideOverlayOnStart;

  /// No description provided for @settingsHideOverlayOnStartHint.
  ///
  /// In en, this message translates to:
  /// **'Open streams on just the picture, without the controls and channel info. Press any button or tap the screen to show them.'**
  String get settingsHideOverlayOnStartHint;

  /// No description provided for @settingsBackMinimizesPlayer.
  ///
  /// In en, this message translates to:
  /// **'Back minimizes the player'**
  String get settingsBackMinimizesPlayer;

  /// No description provided for @settingsBackMinimizesPlayerHint.
  ///
  /// In en, this message translates to:
  /// **'Back shrinks playback to a floating window so you can keep browsing, instead of stopping it. Close the floating window to stop.'**
  String get settingsBackMinimizesPlayerHint;

  /// No description provided for @settingsLiveUpDownKeys.
  ///
  /// In en, this message translates to:
  /// **'Up and Down on live TV'**
  String get settingsLiveUpDownKeys;

  /// No description provided for @settingsLiveUpDownKeysShowControls.
  ///
  /// In en, this message translates to:
  /// **'Show the controls'**
  String get settingsLiveUpDownKeysShowControls;

  /// No description provided for @settingsLiveUpDownKeysChangeChannel.
  ///
  /// In en, this message translates to:
  /// **'Change channel (Up for next)'**
  String get settingsLiveUpDownKeysChangeChannel;

  /// No description provided for @settingsLiveUpDownKeysChangeChannelReversed.
  ///
  /// In en, this message translates to:
  /// **'Change channel (Down for next)'**
  String get settingsLiveUpDownKeysChangeChannelReversed;

  /// No description provided for @settingsBackgroundAudio.
  ///
  /// In en, this message translates to:
  /// **'Background audio'**
  String get settingsBackgroundAudio;

  /// No description provided for @settingsBackgroundAudioHint.
  ///
  /// In en, this message translates to:
  /// **'Keep playing audio, with playback controls on the lock screen and in notifications, when you leave the app or lock the screen.'**
  String get settingsBackgroundAudioHint;

  /// No description provided for @settingsPrebufferLive.
  ///
  /// In en, this message translates to:
  /// **'Buffer live streams before playing'**
  String get settingsPrebufferLive;

  /// No description provided for @settingsPrebufferLiveHint.
  ///
  /// In en, this message translates to:
  /// **'Wait for a few seconds of video before a channel starts moving, so streams that arrive unevenly stop pausing to buffer. Channel changes take a few seconds longer.'**
  String get settingsPrebufferLiveHint;

  /// No description provided for @settingsNavigationSound.
  ///
  /// In en, this message translates to:
  /// **'Navigation sound'**
  String get settingsNavigationSound;

  /// No description provided for @settingsNavigationSoundHint.
  ///
  /// In en, this message translates to:
  /// **'Play a click sound when moving focus with the remote or keyboard.'**
  String get settingsNavigationSoundHint;

  /// No description provided for @settingsToggleOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingsToggleOn;

  /// No description provided for @settingsToggleOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsToggleOff;

  /// No description provided for @settingsOptimizeFor.
  ///
  /// In en, this message translates to:
  /// **'Optimize for'**
  String get settingsOptimizeFor;

  /// No description provided for @settingsOptimizeForQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get settingsOptimizeForQuality;

  /// No description provided for @settingsOptimizeForQualityHint.
  ///
  /// In en, this message translates to:
  /// **'Sharper images, higher memory usage.'**
  String get settingsOptimizeForQualityHint;

  /// No description provided for @settingsOptimizeForSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get settingsOptimizeForSpeed;

  /// No description provided for @settingsOptimizeForSpeedHint.
  ///
  /// In en, this message translates to:
  /// **'Faster loading, lower image quality.'**
  String get settingsOptimizeForSpeedHint;

  /// No description provided for @settingsFontSize.
  ///
  /// In en, this message translates to:
  /// **'Display size'**
  String get settingsFontSize;

  /// No description provided for @settingsFontSizeVerySmall.
  ///
  /// In en, this message translates to:
  /// **'Very Small'**
  String get settingsFontSizeVerySmall;

  /// No description provided for @settingsFontSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get settingsFontSizeSmall;

  /// No description provided for @settingsFontSizeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsFontSizeNormal;

  /// No description provided for @settingsFontSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get settingsFontSizeLarge;

  /// No description provided for @settingsFontSizeVeryLarge.
  ///
  /// In en, this message translates to:
  /// **'Very Large'**
  String get settingsFontSizeVeryLarge;

  /// No description provided for @settingsColorTheme.
  ///
  /// In en, this message translates to:
  /// **'Color theme'**
  String get settingsColorTheme;

  /// No description provided for @settingsColorThemePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get settingsColorThemePreview;

  /// No description provided for @settingsColorThemePresets.
  ///
  /// In en, this message translates to:
  /// **'Presets'**
  String get settingsColorThemePresets;

  /// No description provided for @settingsColorThemeTv.
  ///
  /// In en, this message translates to:
  /// **'M3U TV'**
  String get settingsColorThemeTv;

  /// No description provided for @settingsColorThemeEditor.
  ///
  /// In en, this message translates to:
  /// **'M3U Editor'**
  String get settingsColorThemeEditor;

  /// No description provided for @settingsColorThemeProxy.
  ///
  /// In en, this message translates to:
  /// **'M3U Proxy'**
  String get settingsColorThemeProxy;

  /// No description provided for @settingsColorThemeOled.
  ///
  /// In en, this message translates to:
  /// **'OLED Black'**
  String get settingsColorThemeOled;

  /// No description provided for @settingsColorThemeDracula.
  ///
  /// In en, this message translates to:
  /// **'Dracula'**
  String get settingsColorThemeDracula;

  /// No description provided for @settingsColorThemeCyberpunk.
  ///
  /// In en, this message translates to:
  /// **'Cyberpunk'**
  String get settingsColorThemeCyberpunk;

  /// No description provided for @settingsColorPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get settingsColorPrimary;

  /// No description provided for @settingsColorIcons.
  ///
  /// In en, this message translates to:
  /// **'Icons'**
  String get settingsColorIcons;

  /// No description provided for @settingsColorSecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary'**
  String get settingsColorSecondary;

  /// No description provided for @settingsColorSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get settingsColorSelected;

  /// No description provided for @settingsColorSurface.
  ///
  /// In en, this message translates to:
  /// **'Surface'**
  String get settingsColorSurface;

  /// No description provided for @settingsColorCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get settingsColorCard;

  /// No description provided for @personDetailsFilmography.
  ///
  /// In en, this message translates to:
  /// **'Filmography'**
  String get personDetailsFilmography;

  /// No description provided for @personDetailsBioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No biography available.'**
  String get personDetailsBioUnavailable;

  /// No description provided for @personDetailsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No filmography available.'**
  String get personDetailsEmpty;

  /// No description provided for @personDetailsError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this actor\'s filmography.'**
  String get personDetailsError;

  /// No description provided for @personDetailsFilterInLibrary.
  ///
  /// In en, this message translates to:
  /// **'In Library'**
  String get personDetailsFilterInLibrary;

  /// No description provided for @personDetailsNoLibraryMatches.
  ///
  /// In en, this message translates to:
  /// **'None of this actor\'s filmography is in your library.'**
  String get personDetailsNoLibraryMatches;

  /// No description provided for @settingsLogsDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Logs & Diagnostics'**
  String get settingsLogsDiagnostics;

  /// No description provided for @settingsLogsDiagnosticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Device details and this session\'s logs, for troubleshooting'**
  String get settingsLogsDiagnosticsSubtitle;

  /// No description provided for @settingsPlaybackDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Show playback diagnostics'**
  String get settingsPlaybackDiagnostics;

  /// No description provided for @settingsPlaybackDiagnosticsHint.
  ///
  /// In en, this message translates to:
  /// **'Show the active player and why it switched in the player\'s controls, for troubleshooting.'**
  String get settingsPlaybackDiagnosticsHint;

  /// No description provided for @diagnosticsUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload to server'**
  String get diagnosticsUpload;

  /// No description provided for @diagnosticsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get diagnosticsRefresh;

  /// No description provided for @diagnosticsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get diagnosticsClear;

  /// No description provided for @diagnosticsUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading logs...'**
  String get diagnosticsUploading;

  /// No description provided for @diagnosticsUploaded.
  ///
  /// In en, this message translates to:
  /// **'Logs uploaded (#{id}). An admin can view them in m3u-editor under Devices > Registered Devices.'**
  String diagnosticsUploaded(int id);

  /// No description provided for @diagnosticsUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload logs: {error}'**
  String diagnosticsUploadFailed(String error);

  /// No description provided for @diagnosticsNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Connect to a server to upload logs.'**
  String get diagnosticsNotConnected;

  /// No description provided for @diagnosticsDeviceHeading.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get diagnosticsDeviceHeading;

  /// No description provided for @diagnosticsLogsHeading.
  ///
  /// In en, this message translates to:
  /// **'Logs ({count})'**
  String diagnosticsLogsHeading(int count);

  /// No description provided for @diagnosticsNoLogs.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet this session.'**
  String get diagnosticsNoLogs;

  /// No description provided for @trailerButton.
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get trailerButton;

  /// No description provided for @trailerSeasonButton.
  ///
  /// In en, this message translates to:
  /// **'Season {season} Trailer'**
  String trailerSeasonButton(int season);

  /// No description provided for @trailerWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch Trailer'**
  String get trailerWatch;

  /// No description provided for @mediaSortRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get mediaSortRecentlyAdded;

  /// No description provided for @mediaSortRecentlyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recently Updated'**
  String get mediaSortRecentlyUpdated;

  /// No description provided for @playerTrackAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get playerTrackAudio;

  /// No description provided for @playerTrackSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get playerTrackSubtitles;

  /// No description provided for @playerTrackAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Track'**
  String get playerTrackAudioTitle;

  /// No description provided for @playerTrackSubtitleTitle.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Track'**
  String get playerTrackSubtitleTitle;

  /// No description provided for @playerTrackAudioDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get playerTrackAudioDisabled;

  /// No description provided for @playerTrackSubtitlesOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerTrackSubtitlesOff;

  /// No description provided for @playerOnlineSubtitlesSearch.
  ///
  /// In en, this message translates to:
  /// **'Search online'**
  String get playerOnlineSubtitlesSearch;

  /// No description provided for @playerOnlineSubtitlesTitle.
  ///
  /// In en, this message translates to:
  /// **'Online subtitles'**
  String get playerOnlineSubtitlesTitle;

  /// No description provided for @playerOnlineSubtitlesSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching for subtitles…'**
  String get playerOnlineSubtitlesSearching;

  /// No description provided for @playerOnlineSubtitlesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading subtitle…'**
  String get playerOnlineSubtitlesLoading;

  /// No description provided for @playerOnlineSubtitlesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No subtitles found for this title.'**
  String get playerOnlineSubtitlesEmpty;

  /// No description provided for @playerOnlineSubtitlesFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load subtitles. Check your connection and try again.'**
  String get playerOnlineSubtitlesFailed;

  /// No description provided for @playerOnlineSubtitlesRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get playerOnlineSubtitlesRetry;

  /// No description provided for @playerOnlineSubtitlesAllLanguages.
  ///
  /// In en, this message translates to:
  /// **'All languages'**
  String get playerOnlineSubtitlesAllLanguages;

  /// No description provided for @settingsOnlineSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Online subtitles'**
  String get settingsOnlineSubtitles;

  /// No description provided for @settingsOnlineSubtitlesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find subtitles for movies and episodes from the player\'s subtitle menu.'**
  String get settingsOnlineSubtitlesSubtitle;

  /// No description provided for @settingsOnlineSubtitlesAddress.
  ///
  /// In en, this message translates to:
  /// **'Subtitle source'**
  String get settingsOnlineSubtitlesAddress;

  /// No description provided for @settingsOnlineSubtitlesAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Stremio subtitle add-on address'**
  String get settingsOnlineSubtitlesAddressHint;

  /// No description provided for @settingsOnlineSubtitlesAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http or https address.'**
  String get settingsOnlineSubtitlesAddressInvalid;

  /// No description provided for @settingsOnlineSubtitlesUseDefault.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get settingsOnlineSubtitlesUseDefault;

  /// No description provided for @playerHdrOn.
  ///
  /// In en, this message translates to:
  /// **'HDR On'**
  String get playerHdrOn;

  /// No description provided for @playerHdrOff.
  ///
  /// In en, this message translates to:
  /// **'HDR Off'**
  String get playerHdrOff;

  /// No description provided for @playerStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start Over'**
  String get playerStartOver;

  /// No description provided for @playerDiagBackend.
  ///
  /// In en, this message translates to:
  /// **'Backend'**
  String get playerDiagBackend;

  /// No description provided for @playerDiagFallback.
  ///
  /// In en, this message translates to:
  /// **'Fallback'**
  String get playerDiagFallback;

  /// No description provided for @playerDiagCodec.
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get playerDiagCodec;

  /// No description provided for @playerDiagTranscode.
  ///
  /// In en, this message translates to:
  /// **'Transcode'**
  String get playerDiagTranscode;

  /// No description provided for @playerDiagCleanup.
  ///
  /// In en, this message translates to:
  /// **'Cleanup'**
  String get playerDiagCleanup;

  /// No description provided for @metaWriter.
  ///
  /// In en, this message translates to:
  /// **'Writer'**
  String get metaWriter;

  /// No description provided for @mediaClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get mediaClearSearch;

  /// No description provided for @seriesEpisodesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load episodes: {error}'**
  String seriesEpisodesLoadFailed(String error);

  /// No description provided for @seriesNoEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No episodes available'**
  String get seriesNoEpisodes;

  /// No description provided for @settingsConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get settingsConnecting;

  /// No description provided for @favoritesNoChannels.
  ///
  /// In en, this message translates to:
  /// **'No favorite channels'**
  String get favoritesNoChannels;

  /// No description provided for @favoritesNoMovies.
  ///
  /// In en, this message translates to:
  /// **'No favorite movies'**
  String get favoritesNoMovies;

  /// No description provided for @favoritesNoSeries.
  ///
  /// In en, this message translates to:
  /// **'No favorite series'**
  String get favoritesNoSeries;

  /// No description provided for @seriesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load series'**
  String get seriesLoadFailed;

  /// No description provided for @vodLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load movies'**
  String get vodLoadFailed;

  /// No description provided for @vodNoSynopsis.
  ///
  /// In en, this message translates to:
  /// **'No synopsis available.'**
  String get vodNoSynopsis;

  /// No description provided for @settingsConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed. Please check your credentials.'**
  String get settingsConnectionFailed;

  /// No description provided for @settingsConnectingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please wait while we connect to your service'**
  String get settingsConnectingSubtitle;

  /// No description provided for @settingsCreateViewerFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create viewer. Please try again.'**
  String get settingsCreateViewerFailed;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get searchNoResults;

  /// No description provided for @playerLoadTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Stream loading timed out. The server may be unreachable or the stream URL is invalid.'**
  String get playerLoadTimedOut;

  /// No description provided for @playerErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback error'**
  String get playerErrorTitle;

  /// No description provided for @navSports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get navSports;

  /// No description provided for @sportsScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All Leagues'**
  String get sportsScopeAll;

  /// No description provided for @sportsScopeMyTeams.
  ///
  /// In en, this message translates to:
  /// **'My Teams'**
  String get sportsScopeMyTeams;

  /// No description provided for @sportsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search teams'**
  String get sportsSearchHint;

  /// No description provided for @sportsLeaguesButton.
  ///
  /// In en, this message translates to:
  /// **'Leagues'**
  String get sportsLeaguesButton;

  /// No description provided for @sportsLeaguesTitle.
  ///
  /// In en, this message translates to:
  /// **'Show leagues'**
  String get sportsLeaguesTitle;

  /// Under a sport in the Sports league picker: how many of its leagues are shown.
  ///
  /// In en, this message translates to:
  /// **'{shown} of {total} shown'**
  String sportsLeaguesShownCount(int shown, int total);

  /// No description provided for @sportsDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get sportsDone;

  /// No description provided for @sportsLiveNow.
  ///
  /// In en, this message translates to:
  /// **'Live Now'**
  String get sportsLiveNow;

  /// No description provided for @sportsLiveBadge.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get sportsLiveBadge;

  /// No description provided for @sportsFinal.
  ///
  /// In en, this message translates to:
  /// **'Final'**
  String get sportsFinal;

  /// No description provided for @sportsPostponed.
  ///
  /// In en, this message translates to:
  /// **'Postponed'**
  String get sportsPostponed;

  /// No description provided for @sportsNoGames.
  ///
  /// In en, this message translates to:
  /// **'No games on this day'**
  String get sportsNoGames;

  /// No description provided for @sportsNoLeagues.
  ///
  /// In en, this message translates to:
  /// **'No leagues selected. Choose some with Leagues.'**
  String get sportsNoLeagues;

  /// No description provided for @sportsMyTeamsEmpty.
  ///
  /// In en, this message translates to:
  /// **'You aren\'t following any teams yet. Use Teams to pick yours, or long-press a game.'**
  String get sportsMyTeamsEmpty;

  /// No description provided for @sportsMyTeamsNoGames.
  ///
  /// In en, this message translates to:
  /// **'None of your teams play on this day'**
  String get sportsMyTeamsNoGames;

  /// No description provided for @sportsChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel} other{{count} channels}}'**
  String sportsChannelCount(int count);

  /// No description provided for @playerSportsScore.
  ///
  /// In en, this message translates to:
  /// **'{firstTeam} {firstScore} - {secondScore} {secondTeam}'**
  String playerSportsScore(
    String firstTeam,
    String firstScore,
    String secondScore,
    String secondTeam,
  );

  /// No description provided for @sportsNoChannel.
  ///
  /// In en, this message translates to:
  /// **'No channel'**
  String get sportsNoChannel;

  /// No description provided for @sportsEventChannel.
  ///
  /// In en, this message translates to:
  /// **'Event channel'**
  String get sportsEventChannel;

  /// No description provided for @sportsWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get sportsWatch;

  /// No description provided for @sportsViewDetails.
  ///
  /// In en, this message translates to:
  /// **'Game details'**
  String get sportsViewDetails;

  /// No description provided for @sportsDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Game'**
  String get sportsDetailsTitle;

  /// No description provided for @sportsFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get sportsFollow;

  /// No description provided for @sportsFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get sportsFollowing;

  /// No description provided for @sportsDetailsOnYourChannels.
  ///
  /// In en, this message translates to:
  /// **'On Your Channels'**
  String get sportsDetailsOnYourChannels;

  /// No description provided for @sportsDetailsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load game details. Retrying shortly.'**
  String get sportsDetailsLoadFailed;

  /// No description provided for @sportsDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No more details are available for this game yet.'**
  String get sportsDetailsUnavailable;

  /// No description provided for @sportsDetailsLineScore.
  ///
  /// In en, this message translates to:
  /// **'Score by period'**
  String get sportsDetailsLineScore;

  /// No description provided for @sportsDetailsTotalShort.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get sportsDetailsTotalShort;

  /// No description provided for @sportsDetailsEvents.
  ///
  /// In en, this message translates to:
  /// **'Key moments'**
  String get sportsDetailsEvents;

  /// No description provided for @sportsDetailsStats.
  ///
  /// In en, this message translates to:
  /// **'Team stats'**
  String get sportsDetailsStats;

  /// No description provided for @sportsDetailsSeasonStats.
  ///
  /// In en, this message translates to:
  /// **'Season stats'**
  String get sportsDetailsSeasonStats;

  /// No description provided for @sportsDetailsLeaders.
  ///
  /// In en, this message translates to:
  /// **'Top performers'**
  String get sportsDetailsLeaders;

  /// No description provided for @sportsDetailsSeasonLeaders.
  ///
  /// In en, this message translates to:
  /// **'Season leaders'**
  String get sportsDetailsSeasonLeaders;

  /// No description provided for @sportsDetailsInfo.
  ///
  /// In en, this message translates to:
  /// **'Game info'**
  String get sportsDetailsInfo;

  /// No description provided for @sportsDetailsStart.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get sportsDetailsStart;

  /// No description provided for @sportsDetailsVenue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get sportsDetailsVenue;

  /// No description provided for @sportsDetailsAttendance.
  ///
  /// In en, this message translates to:
  /// **'Attendance'**
  String get sportsDetailsAttendance;

  /// No description provided for @sportsDetailsOfficials.
  ///
  /// In en, this message translates to:
  /// **'Officials'**
  String get sportsDetailsOfficials;

  /// No description provided for @sportsDetailsSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get sportsDetailsSeries;

  /// No description provided for @sportsDetailsBroadcast.
  ///
  /// In en, this message translates to:
  /// **'Broadcast'**
  String get sportsDetailsBroadcast;

  /// No description provided for @sportsFollowTeam.
  ///
  /// In en, this message translates to:
  /// **'Follow {team}'**
  String sportsFollowTeam(String team);

  /// No description provided for @sportsUnfollowTeam.
  ///
  /// In en, this message translates to:
  /// **'Unfollow {team}'**
  String sportsUnfollowTeam(String team);

  /// No description provided for @sportsFollowingTeam.
  ///
  /// In en, this message translates to:
  /// **'Following {team}'**
  String sportsFollowingTeam(String team);

  /// No description provided for @sportsUnfollowedTeam.
  ///
  /// In en, this message translates to:
  /// **'Stopped following {team}'**
  String sportsUnfollowedTeam(String team);

  /// No description provided for @sportsAddedToMultiview.
  ///
  /// In en, this message translates to:
  /// **'Added {channel} to Multiview'**
  String sportsAddedToMultiview(String channel);

  /// No description provided for @sportsFixtureAt.
  ///
  /// In en, this message translates to:
  /// **'{away} at {home}'**
  String sportsFixtureAt(String away, String home);

  /// No description provided for @sportsFixtureVs.
  ///
  /// In en, this message translates to:
  /// **'{home} vs {away}'**
  String sportsFixtureVs(String home, String away);

  /// No description provided for @sportsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Sports isn\'t turned on for this server. An admin can enable it in M3U Editor under Settings > Integrations > Sports.'**
  String get sportsUnavailable;

  /// No description provided for @sportsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load games. Retrying shortly.'**
  String get sportsLoadFailed;

  /// No description provided for @sportsTeamsButton.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get sportsTeamsButton;

  /// No description provided for @sportsTeamsTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick your teams'**
  String get sportsTeamsTitle;

  /// No description provided for @sportsTeamsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load teams. Choose the league again to retry.'**
  String get sportsTeamsLoadFailed;

  /// No description provided for @sportsNoTeams.
  ///
  /// In en, this message translates to:
  /// **'No teams found'**
  String get sportsNoTeams;

  /// No description provided for @homeAioStreamsBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse your AIOStreams catalogs'**
  String get homeAioStreamsBrowse;

  /// No description provided for @homeRequestsBrowse.
  ///
  /// In en, this message translates to:
  /// **'Search for and request movies and shows'**
  String get homeRequestsBrowse;

  /// No description provided for @settingsNavLayout.
  ///
  /// In en, this message translates to:
  /// **'Navigation & Home'**
  String get settingsNavLayout;

  /// No description provided for @settingsNavLayoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder or hide sections in the nav and on Home'**
  String get settingsNavLayoutSubtitle;

  /// No description provided for @settingsManagedByServer.
  ///
  /// In en, this message translates to:
  /// **'Managed by your server. Ask your admin to change it.'**
  String get settingsManagedByServer;

  /// No description provided for @settingsNavLayoutHintRemote.
  ///
  /// In en, this message translates to:
  /// **'Press OK on a row to pick it up, move it with Up and Down, then press OK to drop it. Back cancels.'**
  String get settingsNavLayoutHintRemote;

  /// No description provided for @settingsNavLayoutHintTouch.
  ///
  /// In en, this message translates to:
  /// **'Drag a row by its handle to move it.'**
  String get settingsNavLayoutHintTouch;

  /// No description provided for @settingsNavLayoutPinned.
  ///
  /// In en, this message translates to:
  /// **'Home and Search stay at the top, Notifications and Settings stay at the bottom, and Continue Watching stays first on Home.'**
  String get settingsNavLayoutPinned;

  /// No description provided for @settingsNavLayoutColumnNav.
  ///
  /// In en, this message translates to:
  /// **'Nav'**
  String get settingsNavLayoutColumnNav;

  /// No description provided for @settingsNavLayoutReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get settingsNavLayoutReset;

  /// No description provided for @settingsNavLayoutResetMessage.
  ///
  /// In en, this message translates to:
  /// **'This restores the original order and visibility of these sections.'**
  String get settingsNavLayoutResetMessage;

  /// No description provided for @settingsNavLayoutResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get settingsNavLayoutResetConfirm;

  /// No description provided for @dvrStatusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get dvrStatusProcessing;

  /// No description provided for @dvrStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get dvrStatusCompleted;

  /// No description provided for @dvrStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get dvrStatusCancelled;

  /// No description provided for @dvrFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get dvrFilterAll;

  /// No description provided for @dvrFilterWithCount.
  ///
  /// In en, this message translates to:
  /// **'{label} ({count})'**
  String dvrFilterWithCount(String label, int count);

  /// No description provided for @dvrFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recordings match this filter'**
  String get dvrFilterEmpty;

  /// No description provided for @dvrSortButton.
  ///
  /// In en, this message translates to:
  /// **'Sort: {option}'**
  String dvrSortButton(String option);

  /// No description provided for @dvrSortDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort recordings'**
  String get dvrSortDialogTitle;

  /// No description provided for @dvrSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get dvrSortNewest;

  /// No description provided for @dvrSortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get dvrSortOldest;

  /// No description provided for @dvrSortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title (A-Z)'**
  String get dvrSortTitle;

  /// No description provided for @dvrLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your recordings. The server returned an error.'**
  String get dvrLoadError;

  /// No description provided for @dvrLoadOffline.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach your server. Check your connection and try again.'**
  String get dvrLoadOffline;

  /// No description provided for @dvrLoadPartial.
  ///
  /// In en, this message translates to:
  /// **'Some older recordings couldn\'t be loaded.'**
  String get dvrLoadPartial;

  /// No description provided for @dvrLoadRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh your recordings. Showing the last list loaded.'**
  String get dvrLoadRefreshFailed;

  /// No description provided for @dvrRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get dvrRetry;

  /// No description provided for @requestsProviderHeading.
  ///
  /// In en, this message translates to:
  /// **'Request from'**
  String get requestsProviderHeading;

  /// No description provided for @playerAudioSync.
  ///
  /// In en, this message translates to:
  /// **'Audio sync'**
  String get playerAudioSync;

  /// No description provided for @playerSubtitleSync.
  ///
  /// In en, this message translates to:
  /// **'Subtitle sync'**
  String get playerSubtitleSync;

  /// No description provided for @playerSyncRow.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String playerSyncRow(String label, String value);

  /// No description provided for @playerSyncMilliseconds.
  ///
  /// In en, this message translates to:
  /// **'{value} ms'**
  String playerSyncMilliseconds(String value);

  /// No description provided for @playerSyncSeconds.
  ///
  /// In en, this message translates to:
  /// **'{value} s'**
  String playerSyncSeconds(String value);

  /// No description provided for @playerSyncReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get playerSyncReset;

  /// No description provided for @playerSyncDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get playerSyncDone;

  /// No description provided for @playerAudioSyncHint.
  ///
  /// In en, this message translates to:
  /// **'Plus delays the audio, minus plays it earlier. Saved for this channel or title.'**
  String get playerAudioSyncHint;

  /// No description provided for @playerSubtitleSyncHint.
  ///
  /// In en, this message translates to:
  /// **'Plus delays the subtitles, minus shows them earlier. Saved for this channel or title.'**
  String get playerSubtitleSyncHint;

  /// No description provided for @carPlayFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get carPlayFavorites;

  /// No description provided for @carPlayNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite channels yet'**
  String get carPlayNoFavorites;

  /// No description provided for @carPlayNoFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Favorite channels in M3U TV on your iPhone to see them here.'**
  String get carPlayNoFavoritesHint;

  /// No description provided for @carPlaySignInHint.
  ///
  /// In en, this message translates to:
  /// **'Open M3U TV on your iPhone to sign in.'**
  String get carPlaySignInHint;

  /// No description provided for @homeSpotlightMoreInfo.
  ///
  /// In en, this message translates to:
  /// **'More info'**
  String get homeSpotlightMoreInfo;

  /// No description provided for @subtitleStyleTitle.
  ///
  /// In en, this message translates to:
  /// **'Subtitle style'**
  String get subtitleStyleTitle;

  /// No description provided for @settingsSubtitleStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Size, color, edge, background and position'**
  String get settingsSubtitleStyleSubtitle;

  /// No description provided for @subtitleStyleSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get subtitleStyleSize;

  /// No description provided for @subtitleStyleTextColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get subtitleStyleTextColor;

  /// No description provided for @subtitleStyleTextOpacity.
  ///
  /// In en, this message translates to:
  /// **'Text opacity'**
  String get subtitleStyleTextOpacity;

  /// No description provided for @subtitleStyleWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get subtitleStyleWeight;

  /// No description provided for @subtitleStyleWeightRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get subtitleStyleWeightRegular;

  /// No description provided for @subtitleStyleWeightBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get subtitleStyleWeightBold;

  /// No description provided for @subtitleStyleEdge.
  ///
  /// In en, this message translates to:
  /// **'Edge'**
  String get subtitleStyleEdge;

  /// No description provided for @subtitleStyleEdgeOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get subtitleStyleEdgeOutline;

  /// No description provided for @subtitleStyleEdgeShadow.
  ///
  /// In en, this message translates to:
  /// **'Drop shadow'**
  String get subtitleStyleEdgeShadow;

  /// No description provided for @subtitleStyleEdgeNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get subtitleStyleEdgeNone;

  /// No description provided for @subtitleStyleBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get subtitleStyleBackground;

  /// No description provided for @subtitleStyleBackgroundOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get subtitleStyleBackgroundOff;

  /// No description provided for @subtitleStyleBackgroundColor.
  ///
  /// In en, this message translates to:
  /// **'Background color'**
  String get subtitleStyleBackgroundColor;

  /// No description provided for @subtitleStylePosition.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get subtitleStylePosition;

  /// No description provided for @subtitleStylePositionDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get subtitleStylePositionDefault;

  /// No description provided for @subtitleStyleColorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get subtitleStyleColorWhite;

  /// No description provided for @subtitleStyleColorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get subtitleStyleColorYellow;

  /// No description provided for @subtitleStyleColorCyan.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get subtitleStyleColorCyan;

  /// No description provided for @subtitleStyleColorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get subtitleStyleColorGreen;

  /// No description provided for @subtitleStyleColorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get subtitleStyleColorBlack;

  /// No description provided for @subtitleStyleColorGray.
  ///
  /// In en, this message translates to:
  /// **'Gray'**
  String get subtitleStyleColorGray;

  /// No description provided for @subtitleStyleReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get subtitleStyleReset;

  /// No description provided for @subtitleStyleDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get subtitleStyleDone;

  /// No description provided for @subtitleStyleHint.
  ///
  /// In en, this message translates to:
  /// **'For text subtitles. Styled subtitles (ASS) keep their own look and take only the size. Reset goes back to the player\'s own look.'**
  String get subtitleStyleHint;

  /// No description provided for @subtitleStylePreviewSample.
  ///
  /// In en, this message translates to:
  /// **'This is how your subtitles will look.'**
  String get subtitleStylePreviewSample;

  /// No description provided for @subtitleStylePercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String subtitleStylePercent(int percent);

  /// No description provided for @subtitleStylePositionRaised.
  ///
  /// In en, this message translates to:
  /// **'+{percent}%'**
  String subtitleStylePositionRaised(int percent);

  /// No description provided for @subtitleStyleColorLightGray.
  ///
  /// In en, this message translates to:
  /// **'Light gray'**
  String get subtitleStyleColorLightGray;

  /// No description provided for @subtitleStyleColorDarkGray.
  ///
  /// In en, this message translates to:
  /// **'Dark gray'**
  String get subtitleStyleColorDarkGray;

  /// No description provided for @subtitleStyleColorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get subtitleStyleColorOrange;

  /// No description provided for @subtitleStyleColorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get subtitleStyleColorRed;

  /// No description provided for @subtitleStyleColorMagenta.
  ///
  /// In en, this message translates to:
  /// **'Magenta'**
  String get subtitleStyleColorMagenta;

  /// No description provided for @subtitleStyleColorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get subtitleStyleColorBlue;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'es', 'fr', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
