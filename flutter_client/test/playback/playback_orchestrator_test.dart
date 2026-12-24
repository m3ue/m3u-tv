import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/playback/desktop_libmpv_backend.dart';
import 'package:m3u_tv/playback/playback_capabilities.dart';
import 'package:m3u_tv/playback/playback_orchestrator.dart';
import 'package:m3u_tv/playback/player_adapter.dart';
import 'package:m3u_tv/playback/subtitle_style.dart';
import 'package:m3u_tv/transcoding/transcoding.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlaybackOrchestrator', () {
    const methodChannel = MethodChannel('m3u_tv/desktop_libmpv');
    const eventChannel = EventChannel('m3u_tv/desktop_libmpv/events');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventChannel, null);
    });

    test(
      'plays directly when the preferred backend can load the stream',
      () async {
        // androidExoPlayer is the primary Android backend (tried before
        // androidMpv, which mpv-vs-Tegra-GPU-driver crashes on real Shield
        // hardware moved back to fallback -- see
        // PlaybackCapabilities.forPlatform(android)).
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: direct,
            PlaybackBackend.androidMpv: fallback,
          },
          transcodeGateway: transcode,
        );

        await orchestrator.open(_source(videoCodec: 'h264'));
        await orchestrator.play();

        expect(direct.commands, <String>[
          'load:https://provider.example/live/news.ts',
          'play',
        ]);
        expect(fallback.commands, isEmpty);
        expect(transcode.startedServerRequests, isEmpty);
        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);
        expect(
          orchestrator.diagnostics,
          contains('direct:androidExoPlayer:ready'),
        );

        await orchestrator.dispose();
      },
    );

    group('sync offsets', () {
      Future<void> settle() async {
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
      }

      test('applies saved offsets once a backend has loaded', () async {
        final exoPlayer = _SyncOffsetFakeAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.setSyncOffsets(
          audio: const Duration(milliseconds: 120),
          subtitle: Duration.zero,
        );
        await orchestrator.open(_source(isLive: false));
        await settle();

        expect(exoPlayer.syncCommands, ['audio:120']);
        expect(orchestrator.activeSyncOffsetProvider, same(exoPlayer));
      });

      test('carries offsets over to a fallback backend', () async {
        final exoPlayer = _SyncOffsetFakeAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final mpv = _SyncOffsetFakeAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
            PlaybackBackend.androidMpv: mpv,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.open(_source(isLive: false));
        await orchestrator.setSyncOffsets(
          subtitle: const Duration(milliseconds: -500),
        );
        exoPlayer.emitError(
          const PlaybackError(
            backend: PlaybackBackend.androidExoPlayer,
            message: 'Repeated audio timestamp discontinuities',
            code: 'AUDIO_TIMESTAMP_DISCONTINUITY',
            recoverable: true,
            position: Duration(minutes: 3),
          ),
        );
        await settle();

        expect(orchestrator.activeBackend, PlaybackBackend.androidMpv);
        expect(exoPlayer.syncCommands, ['subtitle:-500']);
        expect(mpv.syncCommands, ['subtitle:-500']);
      });

      test('a backend without sync support is simply skipped', () async {
        final plain = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: plain,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.open(_source(isLive: false));
        await orchestrator.setSyncOffsets(
          audio: const Duration(milliseconds: 40),
        );

        expect(orchestrator.activeSyncOffsetProvider, isNull);
      });
    });

    group('subtitle style', () {
      Future<void> settle() async {
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
      }

      const large = SubtitleStyle(size: 1.5);

      test('leaves a backend alone until a style is set', () async {
        final exoPlayer = _SubtitleStyleFakeAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.setSubtitleStyle(null);
        await orchestrator.open(_source(isLive: false));
        await settle();

        expect(exoPlayer.styles, isEmpty);
        expect(orchestrator.activeSubtitleStyleProvider, same(exoPlayer));
      });

      test('applies a style set before loading, and each change after, '
          'including a reset', () async {
        final exoPlayer = _SubtitleStyleFakeAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.setSubtitleStyle(large);
        await orchestrator.open(_source(isLive: false));
        await settle();
        await orchestrator.setSubtitleStyle(large);
        await orchestrator.setSubtitleStyle(null);

        expect(exoPlayer.styles, [large, null]);
      });

      test('carries the style over to a fallback backend', () async {
        final exoPlayer = _SubtitleStyleFakeAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final mpv = _SubtitleStyleFakeAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
            PlaybackBackend.androidMpv: mpv,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.open(_source(isLive: false));
        await orchestrator.setSubtitleStyle(large);
        exoPlayer.emitError(
          const PlaybackError(
            backend: PlaybackBackend.androidExoPlayer,
            message: 'Repeated audio timestamp discontinuities',
            code: 'AUDIO_TIMESTAMP_DISCONTINUITY',
            recoverable: true,
            position: Duration(minutes: 3),
          ),
        );
        await settle();

        expect(orchestrator.activeBackend, PlaybackBackend.androidMpv);
        expect(mpv.styles, [large]);
      });
    });

    group('audio timing failure', () {
      const audioTiming = PlaybackError(
        backend: PlaybackBackend.androidExoPlayer,
        message: 'Repeated audio timestamp discontinuities',
        code: 'AUDIO_TIMESTAMP_DISCONTINUITY',
        recoverable: true,
        position: Duration(minutes: 20),
      );
      late _FakePlayerAdapter exoPlayer;
      late _FakePlayerAdapter mpv;

      setUp(() {
        exoPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        mpv = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
      });

      PlaybackOrchestrator withBoth() => _orchestrator(
        adapters: <PlaybackBackend, PlayerAdapter>{
          PlaybackBackend.androidExoPlayer: exoPlayer,
          PlaybackBackend.androidMpv: mpv,
        },
        transcodeGateway: _FakeTranscodeGateway(),
      );

      Future<void> settle() async {
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
      }

      test('moves to mpv at the current position', () async {
        final orchestrator = withBoth();

        await orchestrator.open(_source(isLive: false));
        exoPlayer.emitError(audioTiming);
        await settle();

        expect(orchestrator.activeBackend, PlaybackBackend.androidMpv);
        expect(mpv.loadedSources.single.startPosition, audioTiming.position);
        expect(exoPlayer.commands, contains('stop'));

        await orchestrator.dispose();
      });

      test('a catch-up programme keeps its own start', () async {
        final orchestrator = withBoth();
        final source = _source(isLive: false).copyWith(isCatchup: true);

        await orchestrator.open(source);
        exoPlayer.emitError(audioTiming);
        await settle();

        expect(mpv.loadedSources.single.startPosition, source.startPosition);

        await orchestrator.dispose();
      });

      test('keeps playing when ExoPlayer is the last option', () async {
        final failingMpv = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
          loadFailure: const PlaybackException(
            message: 'mpv failed',
            backend: PlaybackBackend.androidMpv,
            code: 'load_failed',
            recoverable: true,
          ),
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
            PlaybackBackend.androidMpv: failingMpv,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );
        final errors = <PlaybackError>[];
        final subscription = orchestrator.onError.listen(errors.add);

        await orchestrator.open(
          _source(isLive: false).copyWith(preferMpv: true),
        );
        exoPlayer.emitError(audioTiming);
        await settle();

        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);
        expect(exoPlayer.commands, isNot(contains('stop')));
        expect(errors, isEmpty);

        await subscription.cancel();
        await orchestrator.dispose();
      });
    });

    group('preferMpv', () {
      late _FakePlayerAdapter exoPlayer;

      PlaybackOrchestrator androidOrchestrator(_FakePlayerAdapter mpv) =>
          _orchestrator(
            adapters: <PlaybackBackend, PlayerAdapter>{
              PlaybackBackend.androidExoPlayer: exoPlayer,
              PlaybackBackend.androidMpv: mpv,
            },
            transcodeGateway: _FakeTranscodeGateway(),
          );

      setUp(() {
        exoPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
      });

      test('starts with mpv and leaves ExoPlayer untouched', () async {
        final mpv = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final orchestrator = androidOrchestrator(mpv);

        await orchestrator.open(
          _source(isLive: false).copyWith(preferMpv: true),
        );

        expect(orchestrator.activeBackend, PlaybackBackend.androidMpv);
        expect(exoPlayer.commands, isEmpty);
        expect(orchestrator.diagnostics, contains('direct:androidMpv:ready'));

        await orchestrator.dispose();
      });

      test('falls back to ExoPlayer when mpv cannot load', () async {
        final mpv = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
          loadFailure: const PlaybackException(
            message: 'mpv failed',
            backend: PlaybackBackend.androidMpv,
            code: 'load_failed',
            recoverable: true,
          ),
        );
        final orchestrator = androidOrchestrator(mpv);

        await orchestrator.open(
          _source(isLive: false).copyWith(preferMpv: true),
        );

        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);

        await orchestrator.dispose();
      });

      test('a mid-stream decoder failure on mpv moves to ExoPlayer', () async {
        final mpv = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final orchestrator = androidOrchestrator(mpv);

        await orchestrator.open(
          _source(isLive: false).copyWith(preferMpv: true),
        );
        mpv.emitError(
          const PlaybackError(
            backend: PlaybackBackend.androidMpv,
            message: 'decoder failed',
            code: 'ERROR_CODE_DECODER_INIT_FAILED',
            recoverable: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);

        await orchestrator.dispose();
      });

      test('has no effect where mpv is not registered', () async {
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: exoPlayer,
          },
          transcodeGateway: _FakeTranscodeGateway(),
        );

        await orchestrator.open(
          _source(isLive: false).copyWith(preferMpv: true),
        );

        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);

        await orchestrator.dispose();
      });
    });

    test(
      'switches to the next backend on a mid-stream decoder failure '
      'instead of retrying the one that just failed',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: direct,
            PlaybackBackend.androidMpv: fallback,
          },
          transcodeGateway: transcode,
        );

        await orchestrator.open(_source(videoCodec: 'h264'));
        await orchestrator.play();
        expect(orchestrator.activeBackend, PlaybackBackend.androidExoPlayer);

        // ExoPlayer loaded fine but then failed mid-stream on an EAC3 audio
        // track it has no on-device decoder for -- this can't be fixed by
        // retrying ExoPlayer again, so the orchestrator should switch to
        // androidMpv instead.
        direct.emitError(
          const PlaybackError(
            backend: PlaybackBackend.androidExoPlayer,
            message: 'MediaCodecAudioRenderer error',
            code: 'ERROR_CODE_DECODER_INIT_FAILED',
            recoverable: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(orchestrator.activeBackend, PlaybackBackend.androidMpv);
        expect(fallback.commands, <String>[
          'load:https://provider.example/live/news.ts',
        ]);
        expect(
          direct.commands,
          <String>[
            'load:https://provider.example/live/news.ts',
            'play',
            'stop',
          ],
        );
        expect(transcode.startedServerRequests, isEmpty);
        expect(
          orchestrator.diagnostics,
          contains(
            'decoder-fallback:ERROR_CODE_DECODER_INIT_FAILED:'
            'androidExoPlayer->androidMpv',
          ),
        );

        await orchestrator.dispose();
      },
    );

    test(
      'falls back to the native platform backend before transcoding',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.appleMpvNative,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.appleAvKit,
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.apple,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.appleMpvNative: direct,
            PlaybackBackend.appleAvKit: fallback,
          },
          transcodeGateway: transcode,
        );

        await orchestrator.open(_source(videoCodec: 'hevc'));
        await orchestrator.play();

        expect(direct.commands, <String>[
          'load:https://provider.example/live/news.ts',
        ]);
        expect(fallback.commands, <String>[
          'load:https://provider.example/live/news.ts',
          'play',
        ]);
        expect(transcode.startedServerRequests, isEmpty);
        expect(orchestrator.activeBackend, PlaybackBackend.appleAvKit);
        expect(
          orchestrator.diagnostics,
          contains('fallback:appleAvKit:preferred appleMpvNative unsupported'),
        );

        await orchestrator.dispose();
      },
    );

    test(
      'uses server transcode when direct and native fallback are unsupported',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final serverPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.serverTranscode,
        );
        final transcode = _FakeTranscodeGateway(
          serverResponse: const TranscodeResponse(
            streamId: 'transcode-1',
            streamUrl:
                'https://m3u-editor.example/hls/transcode-1/playlist.m3u8',
            mode: TranscodeMode.server,
            status: 'running',
            sessionId: 'plex-session-1',
          ),
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: direct,
            PlaybackBackend.androidMpv: fallback,
            PlaybackBackend.serverTranscode: serverPlayer,
          },
          transcodeGateway: transcode,
        );

        await orchestrator.open(
          _source(
            videoCodec: 'hevc',
          ).copyWith(deinterlace: true, prebufferLive: true),
        );
        await orchestrator.play();

        expect(transcode.startedServerRequests.single.videoCodec, 'hevc');
        expect(
          transcode.startedServerRequests.single.mode,
          TranscodeMode.server,
        );
        expect(serverPlayer.commands, <String>[
          'load:https://m3u-editor.example/hls/transcode-1/playlist.m3u8',
          'play',
        ]);
        expect(
          serverPlayer.loadedSources.single.startPosition,
          const Duration(minutes: 3),
        );
        // The transcoded stream keeps the player settings the source carried.
        expect(serverPlayer.loadedSources.single.deinterlace, isTrue);
        expect(serverPlayer.loadedSources.single.prebufferLive, isTrue);
        expect(orchestrator.activeBackend, PlaybackBackend.serverTranscode);
        expect(
          orchestrator.diagnostics,
          contains('server-transcode:transcode-1:plex-session-1'),
        );

        await orchestrator.dispose();
      },
    );

    test(
      'emits one recoverable error when server transcode is unavailable',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final serverPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.serverTranscode,
        );
        final transcode = _FakeTranscodeGateway(
          serverError: const TranscodeUnavailableException(
            'm3u-editor offline',
          ),
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: direct,
            PlaybackBackend.androidMpv: fallback,
            PlaybackBackend.serverTranscode: serverPlayer,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final sub = orchestrator.onError.listen(errors.add);

        await orchestrator.open(_source(videoCodec: 'hevc'));
        await pumpEventQueue();

        expect(errors, hasLength(1));
        expect(errors.single.recoverable, isTrue);
        expect(errors.single.code, 'server_transcode_unavailable');
        expect(serverPlayer.commands, isEmpty);
        expect(transcode.stoppedServerTranscodes, isEmpty);
        expect(
          orchestrator.diagnostics,
          contains('error:server_transcode_unavailable:m3u-editor offline'),
        );

        await sub.cancel();
        await orchestrator.dispose();
      },
    );

    test(
      'desktop without server adapter emits the native libmpv failure',
      () async {
        final desktop = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.desktopLibmpv,
          loadFailure: const PlaybackException(
            message: 'libmpv render context failed to initialize',
            backend: PlaybackBackend.desktopLibmpv,
            code: 'desktop-libmpv-render-context-failed',
            recoverable: true,
          ),
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.desktop,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.desktopLibmpv: desktop,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final sub = orchestrator.onError.listen(errors.add);

        await orchestrator.open(_source(videoCodec: 'hevc'));
        await pumpEventQueue();

        expect(errors, hasLength(1));
        expect(errors.single.backend, PlaybackBackend.desktopLibmpv);
        expect(errors.single.code, 'desktop-libmpv-render-context-failed');
        expect(
          errors.single.message,
          'libmpv render context failed to initialize',
        );
        expect(transcode.startedServerRequests, isEmpty);
        expect(
          orchestrator.diagnostics,
          contains(
            'error:desktop-libmpv-render-context-failed:libmpv render context failed to initialize',
          ),
        );

        await sub.cancel();
        await orchestrator.dispose();
      },
    );

    test(
      'treats stalled transcode as recoverable and cancels its server session',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final fallback = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidMpv,
          unsupportedVideoCodecs: <String>{'hevc'},
        );
        final serverPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.serverTranscode,
        );
        final transcode = _FakeTranscodeGateway(
          serverResponse: const TranscodeResponse(
            streamId: 'transcode-stalled',
            streamUrl:
                'https://m3u-editor.example/hls/transcode-stalled/playlist.m3u8',
            mode: TranscodeMode.server,
            status: 'stalled',
            sessionId: 'plex-session-stalled',
            errorCode: 'transcode_stalled',
            message: 'No HLS segments arrived',
          ),
        );
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: direct,
            PlaybackBackend.androidMpv: fallback,
            PlaybackBackend.serverTranscode: serverPlayer,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final sub = orchestrator.onError.listen(errors.add);

        await orchestrator.open(_source(videoCodec: 'hevc'));
        await pumpEventQueue();

        expect(serverPlayer.commands, isEmpty);
        expect(transcode.stoppedServerTranscodes, <String>[
          'transcode-stalled:plex-session-stalled',
        ]);
        expect(errors.single.code, 'transcode_stalled');
        expect(errors.single.recoverable, isTrue);

        await sub.cancel();
        await orchestrator.dispose();
      },
    );

    test('cancels broadcast and server transcode sessions on stop', () async {
      final direct = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.androidExoPlayer,
        unsupportedVideoCodecs: <String>{'hevc'},
      );
      final fallback = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.androidMpv,
        unsupportedVideoCodecs: <String>{'hevc'},
      );
      final serverPlayer = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.serverTranscode,
      );
      final transcode = _FakeTranscodeGateway(
        serverResponse: const TranscodeResponse(
          streamId: 'transcode-live',
          streamUrl:
              'https://m3u-editor.example/hls/transcode-live/playlist.m3u8',
          mode: TranscodeMode.server,
          status: 'running',
          sessionId: 'plex-live-session',
        ),
        broadcastSession: const BroadcastSession(
          networkId: 'network-1',
          status: BroadcastStatus.running,
          playlistUrl:
              'https://m3u-editor.example/broadcast/network-1/live.m3u8',
          transcodeSessionId: 'plex-live-session',
        ),
      );
      final orchestrator = _orchestrator(
        adapters: <PlaybackBackend, PlayerAdapter>{
          PlaybackBackend.androidExoPlayer: direct,
          PlaybackBackend.androidMpv: fallback,
          PlaybackBackend.serverTranscode: serverPlayer,
        },
        transcodeGateway: transcode,
      );

      await orchestrator.open(
        _source(
          videoCodec: 'hevc',
          metadata: const <String, Object?>{
            'broadcast_network_id': 'network-1',
          },
        ),
      );
      await orchestrator.stop();

      expect(serverPlayer.commands.last, 'stop');
      expect(transcode.stoppedBroadcasts, <String>['network-1']);
      expect(transcode.stoppedServerTranscodes, <String>[
        'transcode-live:plex-live-session',
      ]);

      await orchestrator.dispose();
    });

    test('preserves resume seek when loading a server transcode URL', () async {
      final direct = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.appleMpvNative,
        unsupportedVideoCodecs: <String>{'hevc'},
      );
      final fallback = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.appleAvKit,
        unsupportedVideoCodecs: <String>{'hevc'},
      );
      final serverPlayer = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.serverTranscode,
      );
      final transcode = _FakeTranscodeGateway(
        serverResponse: const TranscodeResponse(
          streamId: 'transcode-vod',
          streamUrl:
              'https://m3u-editor.example/hls/transcode-vod/playlist.m3u8',
          mode: TranscodeMode.server,
          status: 'running',
          sessionId: 'plex-vod-session',
        ),
      );
      final orchestrator = PlaybackOrchestrator(
        platform: PlaybackPlatform.apple,
        adapters: <PlaybackBackend, PlayerAdapter>{
          PlaybackBackend.appleMpvNative: direct,
          PlaybackBackend.appleAvKit: fallback,
          PlaybackBackend.serverTranscode: serverPlayer,
        },
        transcodeGateway: transcode,
      );

      await orchestrator.open(
        _source(
          isLive: false,
          videoCodec: 'hevc',
          startPosition: const Duration(minutes: 12, seconds: 34),
        ),
      );

      expect(
        serverPlayer.loadedSources.single.uri,
        'https://m3u-editor.example/hls/transcode-vod/playlist.m3u8',
      );
      expect(
        serverPlayer.loadedSources.single.startPosition,
        const Duration(minutes: 12, seconds: 34),
      );
      expect(
        transcode.startedServerRequests.single.metadata['resume_seconds'],
        754,
      );

      await orchestrator.dispose();
    });

    test(
      'desktop without server transcode reports the libmpv load failure',
      () async {
        final desktop = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.desktopLibmpv,
          loadFailure: const PlaybackException(
            message: 'libmpv shared library not found; tried libmpv.so.2',
            backend: PlaybackBackend.desktopLibmpv,
            code: 'backend_unavailable',
            recoverable: true,
          ),
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.desktop,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.desktopLibmpv: desktop,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final sub = orchestrator.onError.listen(errors.add);

        await orchestrator.open(_source(isLive: false));
        await pumpEventQueue();

        expect(desktop.commands, <String>[
          'load:https://provider.example/live/news.ts',
        ]);
        expect(transcode.startedServerRequests, isEmpty);
        expect(errors, hasLength(1));
        expect(errors.single.backend, PlaybackBackend.desktopLibmpv);
        expect(errors.single.code, 'backend_unavailable');
        expect(
          errors.single.message,
          'libmpv shared library not found; tried libmpv.so.2',
        );
        expect(
          errors.single.message,
          isNot(contains('No server transcode playback backend is registered')),
        );
        expect(
          orchestrator.diagnostics,
          contains(
            'error:backend_unavailable:libmpv shared library not found; tried libmpv.so.2',
          ),
        );

        await sub.cancel();
        await orchestrator.dispose();
      },
    );

    test(
      'web without server transcode reports the browser video load failure',
      () async {
        final web = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.webVideo,
          loadFailure: const PlaybackException(
            message: "This browser can't play this video format.",
            backend: PlaybackBackend.webVideo,
            code: 'web_video_unsupported',
            recoverable: true,
          ),
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.server,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.webVideo: web,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final sub = orchestrator.onError.listen(errors.add);

        await orchestrator.open(_source(isLive: false));
        await pumpEventQueue();

        expect(transcode.startedServerRequests, isEmpty);
        expect(errors, hasLength(1));
        expect(errors.single.backend, PlaybackBackend.webVideo);
        expect(errors.single.code, 'web_video_unsupported');
        expect(
          errors.single.message,
          "This browser can't play this video format.",
        );

        await sub.cancel();
        await orchestrator.dispose();
      },
    );

    test(
      'deterministic desktop dead URL emits one final load error',
      () async {
        final events = _setUpDesktopEvents(eventChannel);
        const sourceUri = 'http://127.0.0.1:9/fixture/dead-stream/master.m3u8';
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, (call) async {
              if (call.method != 'load') return null;
              final arguments = Map<String, Object?>.from(
                call.arguments as Map<Object?, Object?>,
              );
              expect(arguments['uri'], sourceUri);
              return <String, Object?>{
                'ok': false,
                'code': 'stream_not_found',
                'error': 'Fixture stream is intentionally unavailable',
              };
            });

        final desktop = DesktopLibmpvBackend();
        final adapterErrors = <PlaybackError>[];
        final adapterSubscription = desktop.onError.listen(adapterErrors.add);
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.desktop,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.desktopLibmpv: desktop,
          },
          transcodeGateway: transcode,
        );
        final errors = <PlaybackError>[];
        final subscription = orchestrator.onError.listen(errors.add);

        await orchestrator
            .open(const PlaybackSource(uri: sourceUri, isLive: true))
            .timeout(const Duration(seconds: 1));
        await pumpEventQueue();

        expect(adapterErrors, isEmpty);
        expect(errors, hasLength(1));
        expect(errors.single.code, 'stream_not_found');
        expect(orchestrator.activeBackend, isNull);
        expect(desktop.textureId, isNull);
        expect(transcode.startedServerRequests, isEmpty);

        await adapterSubscription.cancel();
        await subscription.cancel();
        await orchestrator.dispose();
        await events.close();
      },
      timeout: const Timeout(Duration(seconds: 3)),
    );

    test(
      'pre-ready desktop terminal cleanup completes before server fallback',
      () async {
        final events = _setUpDesktopEvents(eventChannel);
        final methodCalls = <MethodCall>[];
        var nativeDisposed = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, (call) async {
              methodCalls.add(call);
              if (call.method == 'dispose') {
                await Future<void>.delayed(const Duration(milliseconds: 20));
                nativeDisposed = true;
                return null;
              }
              if (call.method != 'load') return null;
              scheduleMicrotask(() {
                events.add(<String, Object?>{
                  'schemaVersion': 1,
                  'handle': 61,
                  'sequence': 0,
                  'kind': 'ERROR',
                  'message': 'desktop demuxer rejected fixture',
                  'code': 'mpv-end-file-error',
                  'recoverable': true,
                });
              });
              return <String, Object?>{
                'ok': true,
                'handle': 61,
                'textureId': 6100,
              };
            });

        final desktop = DesktopLibmpvBackend();
        final serverPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.serverTranscode,
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.desktop,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.desktopLibmpv: desktop,
            PlaybackBackend.serverTranscode: serverPlayer,
          },
          transcodeGateway: transcode,
        );

        await orchestrator
            .open(
              const PlaybackSource(
                uri: 'https://provider.example/live/fallback.ts',
                isLive: true,
              ),
            )
            .timeout(const Duration(seconds: 1));

        expect(nativeDisposed, isTrue);
        expect(desktop.textureId, isNull);
        expect(orchestrator.activeBackend, PlaybackBackend.serverTranscode);
        expect(transcode.startedServerRequests, hasLength(1));
        final disposeCalls = methodCalls
            .where((call) => call.method == 'dispose')
            .toList();
        expect(disposeCalls, hasLength(1));
        expect(disposeCalls.single.arguments, <String, Object?>{'handle': 61});

        await orchestrator.dispose();
        await events.close();
      },
      timeout: const Timeout(Duration(seconds: 3)),
    );

    test(
      'post-ready desktop failure retries once then releases final handle',
      () async {
        final events = _setUpDesktopEvents(eventChannel);
        final methodCalls = <MethodCall>[];
        var loadCount = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, (call) async {
              methodCalls.add(call);
              if (call.method != 'load') return null;
              loadCount += 1;
              final handle = 70 + loadCount;
              scheduleMicrotask(() {
                events.add(<String, Object?>{
                  'schemaVersion': 1,
                  'handle': handle,
                  'sequence': 0,
                  'kind': 'FILE_LOADED',
                });
              });
              return <String, Object?>{
                'ok': true,
                'handle': handle,
                'textureId': handle * 100,
              };
            });

        final desktop = DesktopLibmpvBackend();
        final transcode = _FakeTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.desktop,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.desktopLibmpv: desktop,
          },
          transcodeGateway: transcode,
          retryDelay: Duration.zero,
        );
        final errors = <PlaybackError>[];
        final subscription = orchestrator.onError.listen(errors.add);

        await orchestrator
            .open(
              const PlaybackSource(
                uri: 'https://provider.example/live/runtime.ts',
                isLive: true,
              ),
            )
            .timeout(const Duration(seconds: 1));
        events.add(<String, Object?>{
          'schemaVersion': 1,
          'handle': 71,
          'sequence': 1,
          'kind': 'ERROR',
          'message': 'desktop stream failed after ready',
          'code': 'network_unavailable',
          'recoverable': true,
        });
        await pumpEventQueue();

        expect(loadCount, 2);
        expect(desktop.textureId, 7200);

        events.add(<String, Object?>{
          'schemaVersion': 1,
          'handle': 72,
          'sequence': 1,
          'kind': 'ERROR',
          'message': 'desktop stream failed after retry',
          'code': 'network_unavailable',
          'recoverable': true,
        });
        await pumpEventQueue();

        expect(errors, hasLength(1));
        expect(errors.single.code, 'network_unavailable');
        expect(orchestrator.activeBackend, isNull);
        expect(desktop.textureId, isNull);
        final disposeCalls = methodCalls
            .where((call) => call.method == 'dispose')
            .toList();
        expect(disposeCalls, hasLength(2));
        expect(disposeCalls[0].arguments, <String, Object?>{'handle': 71});
        expect(disposeCalls[1].arguments, <String, Object?>{'handle': 72});
        expect(transcode.startedServerRequests, isEmpty);

        await subscription.cancel();
        await orchestrator.dispose();
        await events.close();
      },
      timeout: const Timeout(Duration(seconds: 3)),
    );

    test(
      'a slower older open() cannot win after a faster newer one completes',
      () async {
        // Regression test for a race a reviewer found: rapid channel
        // switching starts a second open() before the first's adapter.load()
        // resolves. If the first call's late success is allowed to run its
        // normal "activate" path, it silently replaces the channel the user
        // switched to with the one they switched away from.
        final adapter = _GatedPlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final transcode = _FakeTranscodeGateway();
        final orchestrator = _orchestrator(
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.androidExoPlayer: adapter,
          },
          transcodeGateway: transcode,
        );

        const older = PlaybackSource(
          uri: 'https://provider.example/live/older.ts',
          isLive: true,
        );
        const newer = PlaybackSource(
          uri: 'https://provider.example/live/newer.ts',
          isLive: true,
        );

        adapter.holdLoad(older.uri);
        final olderOpen = orchestrator.open(older);
        await pumpEventQueue();
        expect(adapter.loadedUris, <String>[older.uri]);

        // A newer open() call for a different channel starts and completes
        // in full while the older one is still stuck loading.
        await orchestrator.open(newer);
        expect(adapter.loadedUris, <String>[older.uri, newer.uri]);
        final diagnosticsAfterNewer = List<String>.from(
          orchestrator.diagnostics,
        );

        // Only now does the older call's load() finally resolve.
        adapter.releaseLoad(older.uri);
        await olderOpen;
        await pumpEventQueue();

        // The older load succeeded on the adapter, but arrived stale: the
        // orchestrator must stop it rather than let it silently become
        // "active" again, and must not re-run the activation diagnostics
        // newer() already recorded.
        expect(adapter.stoppedUris, contains(older.uri));
        expect(orchestrator.diagnostics, diagnosticsAfterNewer);

        await orchestrator.dispose();
      },
    );

    test(
      'a slower older server-transcode response cannot win after a faster '
      'newer one loads',
      () async {
        // Regression test for the same race in the server-transcode
        // fallback path: _openServerTranscode previously never checked the
        // generation at all, so a delayed startServerTranscode() response
        // for an abandoned channel could still get loaded after a newer
        // channel's transcode had already started playing.
        final serverPlayer = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.serverTranscode,
        );
        final transcode = _GatedTranscodeGateway();
        final orchestrator = PlaybackOrchestrator(
          platform: PlaybackPlatform.android,
          adapters: <PlaybackBackend, PlayerAdapter>{
            PlaybackBackend.serverTranscode: serverPlayer,
          },
          transcodeGateway: transcode,
        );

        const older = PlaybackSource(
          uri: 'https://provider.example/live/older-source.ts',
          isLive: true,
        );
        const newer = PlaybackSource(
          uri: 'https://provider.example/live/newer-source.ts',
          isLive: true,
        );

        final olderOpen = orchestrator.open(older);
        await pumpEventQueue();
        expect(transcode.startedUrls, <String>[older.uri]);

        final newerOpen = orchestrator.open(newer);
        await pumpEventQueue();
        transcode.resolve(
          newer.uri,
          const TranscodeResponse(
            streamId: 'newest-hls',
            streamUrl:
                'https://m3u-editor.example/hls/newest-hls/playlist.m3u8',
            mode: TranscodeMode.server,
            status: 'running',
            sessionId: 'session-newest',
          ),
        );
        await newerOpen;
        await pumpEventQueue();

        expect(serverPlayer.loadedSources, hasLength(1));
        expect(
          serverPlayer.loadedSources.single.uri,
          'https://m3u-editor.example/hls/newest-hls/playlist.m3u8',
        );

        // Now resolve the older (stale) transcode request.
        transcode.resolve(
          older.uri,
          const TranscodeResponse(
            streamId: 'older-hls',
            streamUrl: 'https://m3u-editor.example/hls/older-hls/playlist.m3u8',
            mode: TranscodeMode.server,
            status: 'running',
            sessionId: 'session-older',
          ),
        );
        await olderOpen;
        await pumpEventQueue();

        // The stale response must never reach the adapter — only
        // "newest-hls" should ever have been loaded — and its now-orphaned
        // server-transcode session must be torn down.
        expect(serverPlayer.loadedSources, hasLength(1));
        expect(
          serverPlayer.loadedSources.single.uri,
          'https://m3u-editor.example/hls/newest-hls/playlist.m3u8',
        );
        expect(
          transcode.stoppedServerTranscodes,
          contains('older-hls:session-older'),
        );

        await orchestrator.dispose();
      },
    );
  });

  group('stream sessions', () {
    PlaybackOrchestrator sessionOrchestrator(
      _FakePlayerAdapter adapter,
      _FakeStreamSessionGateway sessions,
    ) {
      return PlaybackOrchestrator(
        platform: PlaybackPlatform.android,
        adapters: <PlaybackBackend, PlayerAdapter>{
          PlaybackBackend.androidExoPlayer: adapter,
        },
        transcodeGateway: _FakeTranscodeGateway(),
        streamSessionGateway: sessions,
      );
    }

    test(
      'loads each source tagged with a fresh client id and releases it when the session ends',
      () async {
        final direct = _FakePlayerAdapter(
          capabilities: PlaybackCapabilities.androidExoPlayer,
        );
        final sessions = _FakeStreamSessionGateway(log: direct.commands);
        final orchestrator = sessionOrchestrator(direct, sessions);

        await orchestrator.open(_source(isLive: false));
        await orchestrator.open(_source(isLive: false));
        await orchestrator.stop();

        final [first, second] = sessions.attached;
        expect(first.clientId, matches(RegExp(r'^m3utv-[0-9a-f]{16}$')));
        expect(second.clientId, isNot(first.clientId));
        expect(sessions.released, <String>[first.clientId, second.clientId]);
        // The previous session is released before the next source loads, so
        // the server frees its stream before the new request arrives.
        expect(
          direct.commands.where(
            (command) =>
                command.startsWith('load:') || command.startsWith('release:'),
          ),
          <String>[
            'load:${first.source.uri}',
            'release:${first.clientId}',
            'load:${second.source.uri}',
            'release:${second.clientId}',
          ],
        );

        await orchestrator.dispose();
      },
    );

    test('a failed release does not block the next source', () async {
      final direct = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.androidExoPlayer,
      );
      final sessions = _FakeStreamSessionGateway(failRelease: true);
      final orchestrator = sessionOrchestrator(direct, sessions);

      await orchestrator.open(_source(isLive: false));
      await orchestrator.open(_source(isLive: false));

      expect(
        direct.commands.where((command) => command.startsWith('load:')),
        hasLength(2),
      );
      expect(
        orchestrator.diagnostics,
        contains(
          'cleanup:stream-session:failed:${sessions.attached.first.clientId}',
        ),
      );

      await orchestrator.dispose();
    });

    test('a detached session is left running when the player stops', () async {
      final direct = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.androidExoPlayer,
      );
      final sessions = _FakeStreamSessionGateway();
      final orchestrator = sessionOrchestrator(direct, sessions);

      await orchestrator.open(_source());
      orchestrator.detachStreamSession();
      await orchestrator.dispose();

      expect(sessions.attached, hasLength(1));
      expect(sessions.released, isEmpty);
      expect(
        orchestrator.diagnostics,
        contains(
          'cleanup:stream-session:detached:${sessions.attached.first.clientId}',
        ),
      );
    });

    test('sources the gateway does not track load unchanged', () async {
      final direct = _FakePlayerAdapter(
        capabilities: PlaybackCapabilities.androidExoPlayer,
      );
      final sessions = _FakeStreamSessionGateway(tracks: false);
      final orchestrator = sessionOrchestrator(direct, sessions);

      await orchestrator.open(_source(isLive: false));
      await orchestrator.stop();

      expect(direct.commands, contains('load:${_source().uri}'));
      expect(sessions.released, isEmpty);

      await orchestrator.dispose();
    });
  });
}

StreamController<Map<String, Object?>> _setUpDesktopEvents(
  EventChannel eventChannel,
) {
  final events = StreamController<Map<String, Object?>>.broadcast();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(
          onListen: (arguments, eventSink) {
            events.stream.listen(eventSink.success);
          },
        ),
      );
  return events;
}

PlaybackOrchestrator _orchestrator({
  required Map<PlaybackBackend, PlayerAdapter> adapters,
  required PlaybackTranscodeGateway transcodeGateway,
}) {
  return PlaybackOrchestrator(
    platform: PlaybackPlatform.android,
    adapters: adapters,
    transcodeGateway: transcodeGateway,
  );
}

PlaybackSource _source({
  bool isLive = true,
  String? videoCodec,
  Duration startPosition = const Duration(minutes: 3),
  Map<String, Object?> metadata = const <String, Object?>{},
}) {
  return PlaybackSource(
    uri: 'https://provider.example/live/news.ts',
    title: 'News',
    isLive: isLive,
    startPosition: startPosition,
    videoCodec: videoCodec,
    audioCodec: 'aac',
    userAgent: 'm3u-tv/flutter-test',
    headers: const <String, String>{'Referer': 'https://provider.example'},
    metadata: metadata,
  );
}

class _FakeTranscodeGateway implements PlaybackTranscodeGateway {
  _FakeTranscodeGateway({
    this.serverResponse,
    this.serverError,
    this.broadcastSession,
  });

  final TranscodeResponse? serverResponse;
  final Exception? serverError;
  final BroadcastSession? broadcastSession;
  final List<StreamRequest> startedServerRequests = <StreamRequest>[];
  final List<StreamRequest> startedBroadcastRequests = <StreamRequest>[];
  final List<String> stoppedServerTranscodes = <String>[];
  final List<String> stoppedBroadcasts = <String>[];

  @override
  Future<TranscodeResponse> startServerTranscode(StreamRequest request) async {
    startedServerRequests.add(request);
    final error = serverError;
    if (error != null) throw error;
    return serverResponse ??
        const TranscodeResponse(
          streamId: 'transcode-default',
          streamUrl: 'https://m3u-editor.example/hls/default/playlist.m3u8',
          mode: TranscodeMode.server,
          status: 'running',
          sessionId: 'plex-default-session',
        );
  }

  @override
  Future<BroadcastSession?> startBroadcast(StreamRequest request) async {
    startedBroadcastRequests.add(request);
    return broadcastSession;
  }

  @override
  Future<void> stopBroadcast(String networkId) async {
    stoppedBroadcasts.add(networkId);
  }

  @override
  Future<void> stopServerTranscode({
    required String streamId,
    required String? sessionId,
  }) async {
    stoppedServerTranscodes.add('$streamId:$sessionId');
  }
}

/// Gateway whose startServerTranscode() blocks per-URL until the test calls
/// [resolve], so overlapping open() calls can be raced deterministically.
class _GatedTranscodeGateway implements PlaybackTranscodeGateway {
  final Map<String, Completer<TranscodeResponse>> _gates =
      <String, Completer<TranscodeResponse>>{};
  final List<String> startedUrls = <String>[];
  final List<String> stoppedServerTranscodes = <String>[];
  final List<String> stoppedBroadcasts = <String>[];

  Completer<TranscodeResponse> _gateFor(String url) =>
      _gates.putIfAbsent(url, Completer<TranscodeResponse>.new);

  void resolve(String url, TranscodeResponse response) =>
      _gateFor(url).complete(response);

  @override
  Future<TranscodeResponse> startServerTranscode(StreamRequest request) {
    startedUrls.add(request.url);
    return _gateFor(request.url).future;
  }

  @override
  Future<BroadcastSession?> startBroadcast(StreamRequest request) async => null;

  @override
  Future<void> stopBroadcast(String networkId) async {
    stoppedBroadcasts.add(networkId);
  }

  @override
  Future<void> stopServerTranscode({
    required String streamId,
    required String? sessionId,
  }) async {
    stoppedServerTranscodes.add('$streamId:$sessionId');
  }
}

/// Player adapter whose load() blocks per-URI until the test calls
/// [releaseLoad], so overlapping open() calls can be raced deterministically.
class _GatedPlayerAdapter implements PlayerAdapter {
  _GatedPlayerAdapter({required this.capabilities});

  @override
  final PlaybackCapabilities capabilities;

  final List<String> loadedUris = <String>[];
  final List<String> stoppedUris = <String>[];
  final Map<String, Completer<void>> _gates = <String, Completer<void>>{};
  final Set<String> _held = <String>{};
  String? _loadedUri;

  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();

  PlaybackState _state = const PlaybackState.idle(
    backend: PlaybackBackend.androidExoPlayer,
  );

  @override
  Stream<PlaybackState> get onState => _stateController.stream;

  @override
  Stream<PlaybackError> get onError => _errorController.stream;

  Completer<void> _gateFor(String uri) =>
      _gates.putIfAbsent(uri, Completer<void>.new);

  // Only URIs explicitly held block inside load() — every other URI
  // resolves immediately, so a test only needs to gate the specific call
  // it wants to race.
  void holdLoad(String uri) {
    _held.add(uri);
    _gateFor(uri);
  }

  void releaseLoad(String uri) => _gateFor(uri).complete();

  @override
  Future<void> load(PlaybackSource source) async {
    loadedUris.add(source.uri);
    if (_held.contains(source.uri)) {
      await _gateFor(source.uri).future;
    }
    _loadedUri = source.uri;
    _emit(
      PlaybackState(
        backend: capabilities.backend,
        status: PlaybackStatus.ready,
        source: source,
        position: source.startPosition,
      ),
    );
  }

  @override
  Future<void> play() async =>
      _emit(_state.copyWith(status: PlaybackStatus.playing));

  @override
  Future<void> pause() async =>
      _emit(_state.copyWith(status: PlaybackStatus.paused));

  @override
  Future<void> seek(Duration position) async =>
      _emit(_state.copyWith(position: position));

  @override
  Future<void> stop() async {
    if (_loadedUri != null) stoppedUris.add(_loadedUri!);
    _loadedUri = null;
    _emit(_state.copyWith(status: PlaybackStatus.stopped));
  }

  @override
  Future<void> setAudioTrack(String? trackId) async {}

  @override
  Future<void> setSubtitleTrack(String? trackId) async {}

  @override
  Future<void> setPlaybackSpeed(double speed) async {}

  @override
  Future<void> dispose() async {
    await _stateController.close();
    await _errorController.close();
  }

  void _emit(PlaybackState state) {
    _state = state;
    _stateController.add(state);
  }
}

class _SyncOffsetFakeAdapter extends _FakePlayerAdapter
    implements SyncOffsetProvider {
  _SyncOffsetFakeAdapter({required super.capabilities});

  final List<String> syncCommands = <String>[];

  @override
  Future<void> setAudioDelay(Duration delay) async =>
      syncCommands.add('audio:${delay.inMilliseconds}');

  @override
  Future<void> setSubtitleDelay(Duration delay) async =>
      syncCommands.add('subtitle:${delay.inMilliseconds}');
}

class _SubtitleStyleFakeAdapter extends _FakePlayerAdapter
    implements SubtitleStyleProvider {
  _SubtitleStyleFakeAdapter({required super.capabilities});

  final List<SubtitleStyle?> styles = <SubtitleStyle?>[];

  @override
  Future<void> setSubtitleStyle(SubtitleStyle? style) async =>
      styles.add(style);
}

class _FakePlayerAdapter implements PlayerAdapter {
  _FakePlayerAdapter({
    required this.capabilities,
    this.loadFailure,
    this.unsupportedVideoCodecs = const <String>{},
  });

  @override
  final PlaybackCapabilities capabilities;
  final PlaybackException? loadFailure;
  final Set<String> unsupportedVideoCodecs;
  final List<String> commands = <String>[];
  final List<PlaybackSource> loadedSources = <PlaybackSource>[];
  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final StreamController<PlaybackError> _errorController =
      StreamController<PlaybackError>.broadcast();

  PlaybackState _state = const PlaybackState.idle(
    backend: PlaybackBackend.serverTranscode,
  );

  @override
  Stream<PlaybackState> get onState => _stateController.stream;

  @override
  Stream<PlaybackError> get onError => _errorController.stream;

  @override
  Future<void> load(PlaybackSource source) async {
    commands.add('load:${source.uri}');
    loadedSources.add(source);
    final failure = loadFailure;
    if (failure != null) {
      throw failure;
    }
    if (source.videoCodec != null &&
        unsupportedVideoCodecs.contains(source.videoCodec)) {
      throw PlaybackException.unsupported(
        'Unsupported video codec: ${source.videoCodec}',
        backend: capabilities.backend,
      );
    }
    _emit(
      PlaybackState(
        backend: capabilities.backend,
        status: PlaybackStatus.ready,
        source: source,
        position: source.startPosition,
        duration: source.isLive ? null : const Duration(hours: 2),
      ),
    );
  }

  @override
  Future<void> play() async {
    commands.add('play');
    _emit(_state.copyWith(status: PlaybackStatus.playing));
  }

  @override
  Future<void> pause() async {
    commands.add('pause');
    _emit(_state.copyWith(status: PlaybackStatus.paused));
  }

  @override
  Future<void> seek(Duration position) async {
    commands.add('seek:${position.inSeconds}');
    _emit(_state.copyWith(position: position));
  }

  @override
  Future<void> stop() async {
    commands.add('stop');
    _emit(_state.copyWith(status: PlaybackStatus.stopped));
  }

  @override
  Future<void> setAudioTrack(String? trackId) async {
    commands.add('audio:$trackId');
    _emit(_state.copyWith(selectedAudioTrackId: trackId));
  }

  @override
  Future<void> setSubtitleTrack(String? trackId) async {
    commands.add('subtitle:$trackId');
    _emit(_state.copyWith(selectedSubtitleTrackId: trackId));
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    commands.add('speed:$speed');
    _emit(_state.copyWith(playbackSpeed: speed));
  }

  @override
  Future<void> dispose() async {
    await _stateController.close();
    await _errorController.close();
  }

  void emitError(PlaybackError error) {
    _errorController.add(error);
  }

  void _emit(PlaybackState state) {
    _state = state;
    _stateController.add(state);
  }
}

class _FakeStreamSessionGateway implements PlaybackStreamSessionGateway {
  _FakeStreamSessionGateway({
    this.log,
    this.tracks = true,
    this.failRelease = false,
  });

  final List<String>? log;
  final bool tracks;
  final bool failRelease;
  final List<({PlaybackSource source, String clientId})> attached =
      <({PlaybackSource source, String clientId})>[];
  final List<String> released = <String>[];

  @override
  PlaybackSource attachClientId(PlaybackSource source, String clientId) {
    if (!tracks) return source;
    final tagged = source.copyWith(uri: '${source.uri}?client_id=$clientId');
    attached.add((source: tagged, clientId: clientId));
    return tagged;
  }

  @override
  Future<void> releaseStream(PlaybackSource source, String clientId) async {
    log?.add('release:$clientId');
    if (failRelease) throw StateError('editor unreachable');
    released.add(clientId);
  }
}
