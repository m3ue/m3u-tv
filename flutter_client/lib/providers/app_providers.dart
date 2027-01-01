import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:m3u_tv/app/floating_player_host.dart';
import 'package:m3u_tv/features/epg/epg_recording_index.dart';
import 'package:m3u_tv/features/multiview/multiview_controller.dart';
import 'package:m3u_tv/playback/editor_stream_session_gateway.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/services/app_state_controller.dart';
import 'package:m3u_tv/services/app_version_service.dart';
import 'package:m3u_tv/services/catalog_db/catalog_repository.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/epg_service.dart';
import 'package:m3u_tv/services/favorites_service.dart';
import 'package:m3u_tv/services/saved_multiviews_service.dart';
import 'package:m3u_tv/services/sports_models.dart';
import 'package:m3u_tv/services/sports_service.dart';
import 'package:m3u_tv/services/sports_settings.dart';
import 'package:m3u_tv/services/tv_notification_service.dart'
    show TvNotificationItem;
import 'package:m3u_tv/services/tv_notification_store.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:m3u_tv/services/xtream_service.dart' show RequestsCapability;

// ---------------------------------------------------------------------------
// Proxy: wraps AppStateController and forwards ChangeNotifier notifications.
//
// Riverpod owns the proxy's lifecycle — it disposes the proxy when the
// ProviderScope tears down. The proxy's dispose() removes the forwarding
// listener but deliberately does NOT call appState.dispose(), so the caller
// retains full lifecycle ownership of the underlying AppStateController.
// ---------------------------------------------------------------------------

class _AppStateProxy extends ChangeNotifier {
  _AppStateProxy(this.appState) {
    appState.addListener(notifyListeners);
  }

  final AppStateController appState;

  @override
  void dispose() {
    appState.removeListener(notifyListeners);
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Injection point. Override via [overrideAppState] inside ProviderScope to
// inject an AppStateController without transferring disposal ownership to
// Riverpod.
// ---------------------------------------------------------------------------

final appStateControllerProvider = ChangeNotifierProvider<_AppStateProxy>((_) {
  throw UnimplementedError(
    'appStateControllerProvider must be overridden via ProviderScope. '
    'Call overrideAppState(yourController) in the overrides list.',
  );
});

/// Creates an [Override] that injects [appState] into the Riverpod
/// provider tree without transferring disposal ownership to Riverpod.
///
/// ```dart
/// ProviderScope(
///   overrides: [overrideAppState(myController)],
///   child: ...,
/// )
/// ```
Override overrideAppState(AppStateController appState) =>
    appStateControllerProvider.overrideWith(
      (ref) => _AppStateProxy(appState),
    );

// EpgService is its own ChangeNotifier — this provider subscribes directly to
// EpgService.notifyListeners(), which fires only when EPG data loads.
// Widgets watching this will NOT rebuild on unrelated AppStateController
// notifications (channel refreshes, progress updates, etc.).
final epgServiceProvider = ChangeNotifierProvider<EpgService>((ref) {
  return ref.read(appStateControllerProvider).appState.epgService;
});

// ---------------------------------------------------------------------------
// Reactive data providers. These use ref.watch(appStateControllerProvider)
// so they subscribe to the proxy's notifications and rebuild whenever
// AppStateController.notifyListeners() fires.
// ---------------------------------------------------------------------------

final liveCategoriesProvider = Provider<List<Category>>((ref) {
  return ref.watch(appStateControllerProvider).appState.liveCategories;
});

final vodCategoriesProvider = Provider<List<Category>>((ref) {
  return ref.watch(appStateControllerProvider).appState.vodCategories;
});

/// SQLite catalog store (always present). Surfaces that have moved to windowed
/// loading read pages from here.
final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return ref.watch(appStateControllerProvider).appState.catalogRepository;
});

final seriesCategoriesProvider = Provider<List<Category>>((ref) {
  return ref.watch(appStateControllerProvider).appState.seriesCategories;
});

final isLoadingContentProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.isLoadingContent;
});

final isConfiguredProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.isConfigured;
});

final isBootstrappingProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.isBootstrapping;
});

final progressListProvider = Provider<List<Progress>>((ref) {
  return ref.watch(appStateControllerProvider).appState.progressList;
});

final dvrRecordingsProvider = Provider<List<DvrRecording>>((ref) {
  return ref.watch(appStateControllerProvider).appState.dvrRecordings;
});

/// How the last full DVR library load went (loaded, partial, error...).
final dvrRecordingsLoadStateProvider = Provider<DvrRecordingsLoadState>((ref) {
  return ref.watch(appStateControllerProvider).appState.dvrRecordingsLoadState;
});

/// Recording badges for guide and show rows. Rebuilt only when the
/// recordings list itself changes, not on every app-state notification, since
/// the list holds the whole DVR library.
final epgRecordingIndexProvider = Provider<EpgRecordingIndex>((ref) {
  return EpgRecordingIndex.fromRecordings(ref.watch(dvrRecordingsProvider));
});

final dvrStorageInfoProvider = Provider<DvrStorageInfo?>((ref) {
  return ref.watch(appStateControllerProvider).appState.dvrStorageInfo;
});

final dvrSeriesRulesProvider = Provider<List<DvrSeriesRule>>((ref) {
  return ref.watch(appStateControllerProvider).appState.dvrSeriesRules;
});

final recordingChannelIdsProvider = Provider<Set<int>>((ref) {
  return ref.watch(appStateControllerProvider).appState.recordingChannelIds;
});

/// Changes when a DVR recording lands in, or is deleted from, the movie or
/// series catalog. Rows that read a catalog page once include it in their
/// fetch key so they read again.
final dvrContentRevisionProvider = Provider<int>((ref) {
  return ref.watch(appStateControllerProvider).appState.dvrContentRevision;
});

final sourceLabelProvider = Provider<String>((ref) {
  return ref.watch(appStateControllerProvider).appState.sourceLabel;
});

final shownPlaylistKeyProvider = Provider<String?>((ref) {
  return ref.watch(appStateControllerProvider).appState.shownPlaylistKey;
});

final sourceErrorProvider = Provider<String?>((ref) {
  return ref.watch(appStateControllerProvider).appState.error;
});

final hasDvrFeatureProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.hasDvrFeature;
});

final hasRequestsFeatureProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.hasRequestsFeature;
});

final hasAioStreamsProvider = Provider<bool>((ref) {
  return ref.watch(appStateControllerProvider).appState.hasAioStreams;
});

/// See [AppStateController.availableMainRoutes].
final availableMainRoutesProvider = Provider<List<String>>((ref) {
  return ref.watch(appStateControllerProvider).appState.availableMainRoutes;
});

final requestsCapabilityProvider = Provider<RequestsCapability?>((ref) {
  return ref.watch(appStateControllerProvider).appState.requestsCapability;
});

final mediaRequestsProvider = Provider<List<MediaRequestSummary>>((ref) {
  return ref.watch(appStateControllerProvider).appState.mediaRequests;
});

// Favorites services are stable ChangeNotifier instances — they notify on
// their own channel (not through AppStateController). Widgets that need to
// react to favorites changes addListener() in initState as before; these
// providers are here so AppShell can pass them without coupling to _appState.
final liveFavoritesServiceProvider = Provider<FavoritesService>((ref) {
  return ref.read(appStateControllerProvider).appState.favoritesService;
});

final vodFavoritesServiceProvider = Provider<FavoritesService>((ref) {
  return ref.read(appStateControllerProvider).appState.vodFavoritesService;
});

final seriesFavoritesServiceProvider = Provider<FavoritesService>((ref) {
  return ref.read(appStateControllerProvider).appState.seriesFavoritesService;
});

final appUpdateNoticeProvider = Provider<AppUpdateNotice?>((ref) {
  return ref.watch(appStateControllerProvider).appState.appUpdateNotice;
});

final notificationStoreProvider = Provider<TvNotificationStore>((ref) {
  return ref.read(appStateControllerProvider).appState.notificationStore;
});

// Exposes the live notification broadcast stream so screens can subscribe
// directly in initState — bypasses Riverpod change-detection timing issues
// with ChangeNotifierProvider when the widget hasn't been built yet.
final tvNotificationsStreamProvider = Provider<Stream<TvNotificationItem>>(
  (ref) {
    return ref.read(appStateControllerProvider).appState.tvNotifications;
  },
);

/// Exposes the persisted view settings service so settings and feature screens
/// can read and update layout preferences without touching credentials.
final viewSettingsServiceProvider = Provider<ViewSettingsService>((ref) {
  return ref.read(appStateControllerProvider).appState.viewSettingsService;
});

/// Sports preferences (listed competitions, followed teams). Its own
/// ChangeNotifier, so watchers rebuild only on a Sports change.
final sportsSettingsProvider = ChangeNotifierProvider<SportsSettings>((ref) {
  return ref.read(appStateControllerProvider).appState.sportsSettings;
});

/// Fixtures from M3U Editor's Sports integration (it reads ESPN for us).
final sportsServiceProvider = Provider<SportsService>((ref) {
  return SportsService(
    ref.read(appStateControllerProvider).appState.xtreamService,
  );
});

/// What the editor's Sports integration offers; null while it's off.
final sportsCapabilityProvider = Provider<SportsCapability?>((ref) {
  return ref.watch(appStateControllerProvider).appState.sportsCapability;
});

/// Shared by every player's orchestrator (full-screen and Multiview tiles) so
/// each playback session's editor proxy stream is stopped as soon as the
/// session ends.
final streamSessionGatewayProvider = Provider<PlaybackStreamSessionGateway>((
  ref,
) {
  final appState = ref.read(appStateControllerProvider).appState;
  return EditorStreamSessionGateway(
    serverBase: () => appState.xtreamService.credentials?.server,
    stopPlayerStream: appState.stopPlayerStream,
  );
});

/// Rewrites an editor stream URL with this device's proxy playback settings
/// (see `AppStateController.applyProxyPlayback`), for players other than
/// AppShell's that must request the same proxy stream.
final applyProxyPlaybackProvider =
    Provider<String Function(String streamUrl, {required String type})>((ref) {
      return ref.read(appStateControllerProvider).appState.applyProxyPlayback;
    });

/// The live channel the Live TV guide handed from its preview player to the
/// full-screen player, and will resume in the preview when that closes.
/// AppShell leaves that channel's proxy stream running on close (see
/// `PlaybackOrchestrator.detachStreamSession`) so the preview rejoins it warm.
final epgPreviewHandoffProvider = StateProvider<Channel?>((ref) => null);

/// A section screen (Live TV, Movies, Series) asked to open on one category:
/// Home's View all on a server category row. The section screen applies it
/// when it is for its route, then clears it.
typedef CategoryOpenRequest = ({String route, String categoryId});

final categoryOpenRequestProvider = StateProvider<CategoryOpenRequest?>(
  (ref) => null,
);

// ---------------------------------------------------------------------------
// Multiview: standalone session state, not backed by AppStateController (it
// tracks an in-memory grid selection, not fetched domain data).
// ---------------------------------------------------------------------------

// Whether AppShell's single-player overlay (the normal full-screen
// PlayerScreen) is currently showing - set by AppShell around
// `_playerArgs`/`_closePlayer`. Flips back to false only once the player's
// native teardown has finished, so the Live TV guide can safely resume its
// preview player when it does.
final playerOverlayActiveProvider = StateProvider<bool>((ref) => false);

/// Whether the open player is floating over the app (minimized) rather
/// than full screen. [playerOverlayActiveProvider] stays true meanwhile.
final playerMinimizedProvider = StateProvider<bool>((ref) => false);

/// Where AppShell draws its player while it floats (see
/// FloatingPlayerHost), above the pages pushed over the shell.
final floatingPlayerSlotProvider = Provider<FloatingPlayerSlot>((ref) {
  final slot = FloatingPlayerSlot();
  ref.onDispose(slot.dispose);
  return slot;
});

final multiviewControllerProvider = ChangeNotifierProvider<MultiviewController>(
  (ref) => MultiviewController(),
);

final multiviewChannelsProvider = Provider<List<Channel>>((ref) {
  return ref.watch(multiviewControllerProvider).channels;
});

/// The Multiview grid on screen, if any, so a link can close it before it
/// opens something else: its players must not run beneath another one.
class OpenMultiview {
  Future<void> Function()? close;
}

final openMultiviewProvider = Provider<OpenMultiview>((ref) => OpenMultiview());

/// Channels Live TV should open in the Multiview grid (a deep link). It
/// clears this when it takes them.
typedef MultiviewOpenRequest = ({String? title, List<Channel> channels});

final multiviewOpenRequestProvider = StateProvider<MultiviewOpenRequest?>(
  (ref) => null,
);

final savedMultiviewsServiceProvider = Provider<SavedMultiviewsService>((ref) {
  return ref.read(appStateControllerProvider).appState.savedMultiviews;
});

/// The shown playlist's saved multiviews.
final savedMultiviewsProvider = FutureProvider<List<SavedMultiview>>(
  (ref) {
    ref.watch(shownPlaylistKeyProvider);
    final service = ref.watch(savedMultiviewsServiceProvider)
      ..addListener(ref.invalidateSelf);
    ref.onDispose(() => service.removeListener(ref.invalidateSelf));
    return service.all();
  },
  retry: (_, _) => null,
);
