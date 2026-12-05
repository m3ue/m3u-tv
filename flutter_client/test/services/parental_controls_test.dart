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
  });
}
