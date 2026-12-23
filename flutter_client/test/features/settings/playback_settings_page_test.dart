import 'package:dpad/dpad.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/features/settings/sections/playback_settings_page.dart';
import 'package:m3u_tv/l10n/app_localizations.dart';
import 'package:m3u_tv/services/view_settings_service.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ViewSettingsService service;

  setUp(() => service = ViewSettingsService());

  Future<AppLocalizations> pump(
    WidgetTester tester, {
    bool showVodPlayer = true,
    bool showHdr = true,
    bool showRefreshRate = true,
    bool showDeinterlace = true,
    bool showBackMinimizes = true,
    bool showLiveUpDownKeys = true,
    bool showSurroundSound = false,
  }) async {
    await tester.pumpWidget(
      Dpad(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: service,
                builder: (context, _) => PlayerSettingsGroup(
                  service: service,
                  showVodPlayer: showVodPlayer,
                  showHdr: showHdr,
                  showRefreshRate: showRefreshRate,
                  showDeinterlace: showDeinterlace,
                  showBackMinimizes: showBackMinimizes,
                  showLiveUpDownKeys: showLiveUpDownKeys,
                  showSurroundSound: showSurroundSound,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(const Locale('en'));
  }

  testWidgets('passthrough appears only with surround sound on', (
    tester,
  ) async {
    var l = await pump(tester);
    expect(find.text(l.settingsSurroundSound), findsNothing);

    l = await pump(tester, showSurroundSound: true);
    expect(find.text(l.settingsAudioPassthrough), findsNothing);
    await tester.tap(find.text(l.settingsSurroundSound));
    await tester.pumpAndSettle();
    expect(service.surroundSoundSync, isTrue);

    await tester.tap(find.text(l.settingsAudioPassthrough));
    await tester.pumpAndSettle();
    expect(service.audioPassthroughSync, isTrue);
  });

  testWidgets('shows only the rows the platform supports', (tester) async {
    final l = await pump(
      tester,
      showVodPlayer: false,
      showHdr: false,
      showDeinterlace: false,
    );

    expect(find.text(l.settingsVodPlayer), findsNothing);
    expect(find.text(l.settingsHdrMode), findsNothing);
    expect(find.text(l.settingsDeinterlace), findsNothing);
    expect(find.text(l.settingsMatchRefreshRate), findsOneWidget);
  });

  testWidgets('picks mpv for movies and series', (tester) async {
    final l = await pump(tester);
    expect(find.text(l.settingsVodPlayerExoPlayerFirst), findsOneWidget);

    await tester.tap(find.text(l.settingsVodPlayer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.settingsVodPlayerMpv));
    await tester.pumpAndSettle();

    expect(service.vodPlayerSync, VodPlayerPreference.mpv);
    expect(find.text(l.settingsVodPlayerMpv), findsOneWidget);
  });

  testWidgets('moved switches still change their settings', (tester) async {
    final l = await pump(tester);
    expect(service.hdrEnabledSync, isTrue);
    expect(service.matchRefreshRateSync, isFalse);
    expect(service.deinterlaceSync, isFalse);

    await tester.tap(find.text(l.settingsHdrMode));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.settingsMatchRefreshRate));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.settingsDeinterlace));
    await tester.pumpAndSettle();

    expect(service.hdrEnabledSync, isFalse);
    expect(service.matchRefreshRateSync, isTrue);
    expect(service.deinterlaceSync, isTrue);
  });

  testWidgets('hide overlay on start shows on every platform and toggles', (
    tester,
  ) async {
    final l = await pump(
      tester,
      showVodPlayer: false,
      showHdr: false,
      showRefreshRate: false,
      showDeinterlace: false,
    );
    expect(service.hideOverlayOnStartSync, isFalse);

    await tester.tap(find.text(l.settingsHideOverlayOnStart));
    await tester.pumpAndSettle();

    expect(service.hideOverlayOnStartSync, isTrue);
  });

  testWidgets('Back minimizes is hidden where there is no floating player', (
    tester,
  ) async {
    var l = await pump(tester);
    expect(find.text(l.settingsBackMinimizesPlayer), findsOneWidget);

    l = await pump(tester, showBackMinimizes: false);
    expect(find.text(l.settingsBackMinimizesPlayer), findsNothing);
  });

  testWidgets('picks Up and Down to change channel on live TV', (
    tester,
  ) async {
    final l = await pump(tester);
    expect(service.liveUpDownKeysSync, LiveUpDownKeys.showControls);

    await tester.ensureVisible(find.text(l.settingsLiveUpDownKeys));
    await tester.tap(find.text(l.settingsLiveUpDownKeys));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.settingsLiveUpDownKeysChangeChannel));
    await tester.pumpAndSettle();

    expect(service.liveUpDownKeysSync, LiveUpDownKeys.changeChannel);
    expect(find.text(l.settingsLiveUpDownKeysChangeChannel), findsOneWidget);

    await pump(tester, showLiveUpDownKeys: false);
    expect(find.text(l.settingsLiveUpDownKeys), findsNothing);
  });
}
