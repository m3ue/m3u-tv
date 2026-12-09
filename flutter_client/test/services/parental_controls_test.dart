import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m3u_tv/services/catalog_db/catalog_codec.dart';
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/parental_controls.dart';
import 'package:m3u_tv/services/secure_storage.dart';

void main() {
  group('ParentalControls', () {
    test('recognizes adult category names, not look-alikes', () {
      for (final name in [
        '⚧️FOR ADULTS (18+)',
        '(V|XXX) For Adults +18 - 4K',
        'Adult',
        'Erotik Filme',
        'PORN',
      ]) {
        expect(
          ParentalControls.looksLikeAdultCategory(name),
          isTrue,
          reason: name,
        );
      }
      for (final name in [
        'DE KINDER',
        'DE KINO 24 - 7',
        'Maxxx Sport',
        'Classics from 1918',
        'Kids 3+',
      ]) {
        expect(
          ParentalControls.looksLikeAdultCategory(name),
          isFalse,
          reason: name,
        );
      }
    });

    test('accepts only 4 to 8 digit PINs', () {
      expect(ParentalControls.isValidPin('1234'), isTrue);
      expect(ParentalControls.isValidPin('12345678'), isTrue);
      expect(ParentalControls.isValidPin('123'), isFalse);
      expect(ParentalControls.isValidPin('123456789'), isFalse);
      expect(ParentalControls.isValidPin('12a4'), isFalse);
      expect(() => ParentalControls().setPin('12'), throwsArgumentError);
    });

    test('locks only while on with a PIN, until the right PIN', () async {
      final controls = ParentalControls();
      expect(
        () => controls.setEnabled(enabled: true),
        throwsStateError,
        reason: 'turning on needs a PIN first',
      );

      await controls.setPin('2468');
      expect(controls.isLocked, isFalse);
      await controls.setEnabled(enabled: true);
      expect(controls.isLocked, isTrue);

      expect(controls.unlock('1357'), isFalse);
      expect(controls.isLocked, isTrue);
      expect(controls.unlock('2468'), isTrue);
      expect(controls.isLocked, isFalse);

      controls.lock();
      expect(controls.isLocked, isTrue);
    });

    test(
      'locks picked categories per playlist and kind, plus adult ones',
      () async {
        final controls = ParentalControls();
        const adult = Category(id: '7', name: 'FOR ADULTS (18+)');
        const news = Category(id: '8', name: 'News');
        const kids = Category(id: '9', name: 'Kids');

        await controls.setCategoryLocked(
          source: 'a',
          kind: kCatalogKindLive,
          categoryId: '8',
          locked: true,
        );

        expect(
          controls.lockedCategoryIds(
            source: 'a',
            kind: kCatalogKindLive,
            categories: [adult, news, kids],
          ),
          {'7', '8'},
        );
        expect(
          controls.lockedCategoryIds(
            source: 'b',
            kind: kCatalogKindLive,
            categories: [adult, news, kids],
          ),
          {'7'},
          reason: 'another playlist keeps its own picks',
        );
        expect(
          controls.lockedCategoryIds(
            source: 'a',
            kind: kCatalogKindVod,
            categories: [news],
          ),
          isEmpty,
          reason: 'a movie category with the same id is a different one',
        );

        await controls.setLockAdultCategories(enabled: false);
        expect(
          controls.lockedCategoryIds(
            source: 'a',
            kind: kCatalogKindLive,
            categories: [adult, news, kids],
          ),
          {'8'},
        );
      },
    );

    test('keeps only a PIN hash, and comes back locked', () async {
      final storage = InMemorySecureStorage();
      final controls = ParentalControls(storage: storage);
      await controls.setPin('97531');
      await controls.setEnabled(enabled: true);
      await controls.setLockAdultCategories(enabled: false);
      await controls.setCategoryLocked(
        source: 'a',
        kind: kCatalogKindSeries,
        categoryId: '42',
        locked: true,
      );
      expect(controls.unlock('97531'), isTrue);

      final stored = await storage.read('m3ue_tv_parental_controls');
      expect(stored, isNotNull);
      expect(stored, isNot(contains('97531')));

      final restored = ParentalControls(storage: storage);
      await restored.load();
      expect(restored.enabled, isTrue);
      expect(restored.isLocked, isTrue);
      expect(restored.lockAdultCategories, isFalse);
      expect(restored.verifyPin('97531'), isTrue);
      expect(restored.verifyPin('97530'), isFalse);
      expect(
        restored.isManuallyLocked(
          source: 'a',
          kind: kCatalogKindSeries,
          categoryId: '42',
        ),
        isTrue,
      );
    });

    test(
      'locks PIN entry out after too many wrong PINs, across restarts',
      () async {
        var now = DateTime(2026, 12, 9, 20);
        await withClock(Clock(() => now), () async {
          final storage = InMemorySecureStorage();
          final controls = ParentalControls(storage: storage);
          await controls.setPin('1357');

          for (var i = 1; i < ParentalControls.freeAttempts; i++) {
            expect(
              await controls.attemptPin('0000'),
              ParentalPinAttempt.rejected,
            );
          }
          expect(
            await controls.attemptPin('0000'),
            ParentalPinAttempt.lockedOut,
          );
          expect(controls.lockoutRemaining, ParentalControls.firstLockout);
          expect(
            await controls.attemptPin('1357'),
            ParentalPinAttempt.lockedOut,
            reason: 'not even the right PIN is checked while locked out',
          );

          final restarted = ParentalControls(storage: storage);
          await restarted.load();
          expect(restarted.lockoutRemaining, ParentalControls.firstLockout);

          now = now.add(ParentalControls.firstLockout);
          expect(
            await restarted.attemptPin('0000'),
            ParentalPinAttempt.lockedOut,
          );
          expect(
            restarted.lockoutRemaining,
            ParentalControls.firstLockout * 2,
            reason: 'each wrong PIN past the limit doubles the wait',
          );

          now = now.add(ParentalControls.maxLockout);
          expect(
            await restarted.attemptPin('1357'),
            ParentalPinAttempt.accepted,
          );
          expect(
            await restarted.attemptPin('0000'),
            ParentalPinAttempt.rejected,
            reason: 'the right PIN starts the count again',
          );
        });
      },
    );

    test('caps the lockout', () async {
      var now = DateTime(2026, 12, 9, 20);
      await withClock(Clock(() => now), () async {
        final controls = ParentalControls();
        await controls.setPin('1357');
        for (var i = 0; i < 20; i++) {
          await controls.attemptPin('0000');
          // Waits each lockout out, so every attempt counts.
          now = now.add(controls.lockoutRemaining);
        }
        await controls.attemptPin('0000');
        expect(controls.lockoutRemaining, ParentalControls.maxLockout);
      });
    });

    test('locks again after a while without use', () {
      fakeAsync((async) {
        final controls = ParentalControls();
        _enableWithPin(controls, async);
        expect(controls.unlock('1357'), isTrue);

        async.elapse(ParentalControls.idleRelockAfter - _minute);
        controls.noteActivity();
        async.elapse(ParentalControls.idleRelockAfter - _minute);
        expect(controls.isLocked, isFalse, reason: 'used a minute ago');

        async.elapse(_minute * 2);
        expect(controls.isLocked, isTrue);

        controls.noteActivity();
        expect(controls.isLocked, isTrue, reason: 'only a PIN unlocks');
      });
    });
  });

  test('does not lock while something is being watched', () {
    fakeAsync((async) {
      final controls = ParentalControls();
      _enableWithPin(controls, async);
      expect(controls.unlock('1357'), isTrue);

      controls.setPlaybackActive(active: true);
      async.elapse(ParentalControls.idleRelockAfter * 4);
      expect(controls.isLocked, isFalse, reason: 'a long film, no key presses');

      controls.setPlaybackActive(active: false);
      async.elapse(ParentalControls.idleRelockAfter - _minute);
      expect(
        controls.isLocked,
        isFalse,
        reason: 'the idle time counts from when watching stopped',
      );

      async.elapse(_minute * 2);
      expect(controls.isLocked, isTrue);
    });
  });

  group('EpgShow.withoutChannels', () {
    EpgShowEpisode episode(int channelId) => EpgShowEpisode(
      channelId: channelId,
      title: 'Ep',
      startTime: DateTime(2026),
      endTime: DateTime(2026, 1, 1, 1),
    );
    final show = EpgShow(
      normalizedTitle: 'show',
      displayTitle: 'Show',
      channelCount: 2,
      channels: const [
        EpgShowChannel(channelId: 1, channelName: 'Kids'),
        EpgShowChannel(channelId: 2, channelName: 'Locked'),
      ],
      episodeCount: 2,
      recentEpisodes: [episode(1), episode(2)],
      airingNow: [episode(2)],
    );

    test('drops the hidden channels and their airings', () {
      final shown = show.withoutChannels({2})!;
      expect(shown.channels.map((c) => c.channelId), [1]);
      expect(shown.channelCount, 1);
      expect(shown.recentEpisodes.map((e) => e.channelId), [1]);
      expect(shown.airingNow, isEmpty);
    });

    test('drops a show left with no channels, keeps an untouched one', () {
      expect(show.withoutChannels({1, 2}), isNull);
      expect(show.withoutChannels({3}), same(show));
    });
  });
}

const _minute = Duration(minutes: 1);

/// Sets a PIN and turns parental controls on inside [async]'s zone.
void _enableWithPin(ParentalControls controls, FakeAsync async) {
  controls
    ..setPin('1357').ignore()
    ..setEnabled(enabled: true).ignore();
  async.flushMicrotasks();
}
