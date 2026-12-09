// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:m3u_tv/services/domain_models.dart';
import 'package:m3u_tv/services/secure_storage.dart';

/// What [ParentalControls.attemptPin] made of a PIN typed in.
enum ParentalPinAttempt {
  accepted,
  rejected,

  /// Too many wrong PINs: [ParentalControls.lockoutRemaining] says for how
  /// long no PIN is checked.
  lockedOut,
}

/// Per-device parental controls: a PIN that hides chosen categories - and,
/// optionally, every category named like adult content - everywhere in the
/// app until it is entered again.
///
/// Locked categories are kept per playlist source and catalog kind, since a
/// category id is only unique within one playlist's live, movie or series
/// list. Unlocking lasts until [lock] runs again, which the app does when it
/// leaves the foreground. Kept in secure storage, as it holds the PIN's hash.
class ParentalControls extends ChangeNotifier {
  ParentalControls({SecureStorage? storage, Random? random})
    : _storage = storage,
      _random = random ?? Random.secure();

  static const _storeKey = 'm3ue_tv_parental_controls';

  static const int minPinLength = 4;
  static const int maxPinLength = 8;

  /// Wrong PINs allowed in a row before entry locks out for
  /// [firstLockout], doubling with every wrong PIN after that up to
  /// [maxLockout]. A 4-digit PIN otherwise takes minutes to guess.
  static const int freeAttempts = 5;
  static const Duration firstLockout = Duration(minutes: 1);
  static const Duration maxLockout = Duration(minutes: 15);

  /// How long showing locked content lasts without any key press or touch
  /// ([noteActivity]): a TV or desktop window left on doesn't stay unlocked
  /// for whoever comes along next. Time spent watching doesn't count
  /// ([setPlaybackActive]). Leaving the app locks again sooner.
  static const Duration idleRelockAfter = Duration(minutes: 30);

  static final RegExp _digits = RegExp(r'^\d+$');

  // "18+", "+18", or a whole word like "XXX", "Adults", "Porn", "Erotik".
  static final RegExp _adultName = RegExp(
    r'18\s*\+|\+\s*18|(?<![a-z0-9])(xxx|adults?|porn\w*|erotic\w*|erotik\w*)(?![a-z0-9])',
    caseSensitive: false,
  );

  final SecureStorage? _storage;
  final Random _random;

  bool _enabled = false;
  bool _lockAdultCategories = true;
  String? _pinSalt;
  String? _pinHash;
  Map<String, Map<String, Set<String>>> _lockedCategories = {};
  bool _unlocked = false;
  int _failedAttempts = 0;
  DateTime? _lockedOutUntil;
  Timer? _idleTimer;
  bool _playbackActive = false;
  DateTime _lastActivityAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get enabled => _enabled;
  bool get hasPin => _pinHash != null;

  /// Whether categories named like adult content are locked without being
  /// picked one by one, including ones a playlist adds later.
  bool get lockAdultCategories => _lockAdultCategories;

  /// Whether the PIN was entered since the last [lock].
  bool get isUnlocked => _unlocked;

  /// Whether locked categories are hidden right now.
  bool get isLocked => _enabled && hasPin && !_unlocked;

  static bool isValidPin(String pin) =>
      pin.length >= minPinLength &&
      pin.length <= maxPinLength &&
      _digits.hasMatch(pin);

  static bool looksLikeAdultCategory(String name) => _adultName.hasMatch(name);

  bool isAutoLocked(Category category) =>
      _lockAdultCategories && looksLikeAdultCategory(category.name);

  bool isManuallyLocked({
    required String source,
    required String kind,
    required String categoryId,
  }) => _lockedCategories[source]?[kind]?.contains(categoryId) ?? false;

  bool isCategoryLocked({
    required String source,
    required String kind,
    required Category category,
  }) =>
      isAutoLocked(category) ||
      isManuallyLocked(source: source, kind: kind, categoryId: category.id);

  /// The ids among [categories] that are locked (hidden while [isLocked]).
  Set<String> lockedCategoryIds({
    required String source,
    required String kind,
    required List<Category> categories,
  }) => {
    for (final category in categories)
      if (isCategoryLocked(source: source, kind: kind, category: category))
        category.id,
  };

  Future<void> load() async {
    final stored = await _storage?.read(_storeKey);
    if (stored == null) return;
    final Object? raw;
    try {
      raw = jsonDecode(stored);
    } on FormatException {
      return;
    }
    if (raw is! Map) return;
    _enabled = raw['enabled'] == true;
    _lockAdultCategories = raw['lock_adult_categories'] != false;
    final failed = raw['failed_attempts'];
    _failedAttempts = failed is int ? failed : 0;
    final lockedOutUntil = raw['locked_out_until'];
    _lockedOutUntil = lockedOutUntil is int
        ? DateTime.fromMillisecondsSinceEpoch(lockedOutUntil)
        : null;
    final salt = raw['pin_salt'];
    final hash = raw['pin_hash'];
    if (salt is String && hash is String) {
      _pinSalt = salt;
      _pinHash = hash;
    }
    final locked = <String, Map<String, Set<String>>>{};
    final rawLocked = raw['locked_categories'];
    if (rawLocked is Map) {
      for (final MapEntry(key: source, value: kinds) in rawLocked.entries) {
        if (source is! String || kinds is! Map) continue;
        for (final MapEntry(key: kind, value: ids) in kinds.entries) {
          if (kind is! String || ids is! List) continue;
          final idSet = {for (final id in ids) '$id'};
          if (idSet.isNotEmpty) {
            (locked[source] ??= {})[kind] = idSet;
          }
        }
      }
    }
    _lockedCategories = locked;
    notifyListeners();
  }

  /// Sets (or replaces) the PIN. Only a salted hash is stored.
  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError(
        'A PIN is $minPinLength to $maxPinLength digits',
        'pin',
      );
    }
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => _random.nextInt(256)),
    );
    _pinSalt = salt;
    _pinHash = _hash(pin, salt);
    _failedAttempts = 0;
    _lockedOutUntil = null;
    await _persist();
    notifyListeners();
  }

  bool verifyPin(String pin) {
    final salt = _pinSalt;
    final hash = _pinHash;
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  /// How long PIN entry stays locked out after too many wrong PINs.
  Duration get lockoutRemaining {
    final until = _lockedOutUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(clock.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Checks a PIN someone typed in, counting wrong ones towards a lockout
  /// (kept across restarts, so closing the app doesn't reset it). Use this,
  /// not [verifyPin], for any PIN that comes from a person.
  Future<ParentalPinAttempt> attemptPin(String pin) async {
    if (lockoutRemaining > Duration.zero) return ParentalPinAttempt.lockedOut;
    if (verifyPin(pin)) {
      if (_failedAttempts != 0 || _lockedOutUntil != null) {
        _failedAttempts = 0;
        _lockedOutUntil = null;
        await _persist();
      }
      return ParentalPinAttempt.accepted;
    }
    _failedAttempts++;
    final overLimit = _failedAttempts - freeAttempts;
    if (overLimit >= 0) {
      final lockout = firstLockout * (1 << min(overLimit, 10));
      _lockedOutUntil = clock.now().add(
        lockout > maxLockout ? maxLockout : lockout,
      );
    }
    await _persist();
    return overLimit >= 0
        ? ParentalPinAttempt.lockedOut
        : ParentalPinAttempt.rejected;
  }

  /// Shows locked categories until [lock], if [pin] is right.
  bool unlock(String pin) {
    if (!verifyPin(pin)) return false;
    noteActivity();
    if (!_unlocked) {
      _unlocked = true;
      _lastActivityAt = clock.now();
      _idleTimer = Timer(idleRelockAfter, _relockIfIdle);
      notifyListeners();
    }
    return true;
  }

  void lock() {
    _idleTimer?.cancel();
    _idleTimer = null;
    if (!_unlocked) return;
    _unlocked = false;
    notifyListeners();
  }

  /// Someone is using the app (a key press, a touch): pushes back the idle
  /// re-lock. Cheap, so it can run for every input event.
  void noteActivity() {
    if (_unlocked) _lastActivityAt = clock.now();
  }

  /// Something is being watched (a player or Multiview is open): the idle
  /// re-lock waits until it closes, then counts from there, so it never
  /// changes what is visible in the middle of a film or a channel-zapping
  /// session.
  void setPlaybackActive({required bool active}) {
    if (_playbackActive == active) return;
    _playbackActive = active;
    if (!active) noteActivity();
  }

  void _relockIfIdle() {
    if (_playbackActive) {
      _idleTimer = Timer(idleRelockAfter, _relockIfIdle);
      return;
    }
    final idle = clock.now().difference(_lastActivityAt);
    if (idle >= idleRelockAfter) {
      lock();
    } else {
      _idleTimer = Timer(idleRelockAfter - idle, _relockIfIdle);
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    super.dispose();
  }

  Future<void> setEnabled({required bool enabled}) async {
    if (enabled && !hasPin) {
      throw StateError('Set a PIN before turning parental controls on');
    }
    if (_enabled == enabled) return;
    _enabled = enabled;
    if (!enabled) {
      _unlocked = false;
      _idleTimer?.cancel();
      _idleTimer = null;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> setLockAdultCategories({required bool enabled}) async {
    if (_lockAdultCategories == enabled) return;
    _lockAdultCategories = enabled;
    await _persist();
    notifyListeners();
  }

  Future<void> setCategoryLocked({
    required String source,
    required String kind,
    required String categoryId,
    required bool locked,
  }) async {
    final kinds = _lockedCategories[source] ??= {};
    final ids = kinds[kind] ??= {};
    final changed = locked ? ids.add(categoryId) : ids.remove(categoryId);
    if (ids.isEmpty) kinds.remove(kind);
    if (kinds.isEmpty) _lockedCategories.remove(source);
    if (!changed) return;
    await _persist();
    notifyListeners();
  }

  static String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<void> _persist() async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      _storeKey,
      jsonEncode(<String, Object?>{
        'enabled': _enabled,
        'lock_adult_categories': _lockAdultCategories,
        'pin_salt': ?_pinSalt,
        'pin_hash': ?_pinHash,
        if (_failedAttempts > 0) 'failed_attempts': _failedAttempts,
        'locked_out_until': ?_lockedOutUntil?.millisecondsSinceEpoch,
        'locked_categories': {
          for (final MapEntry(key: source, value: kinds)
              in _lockedCategories.entries)
            source: {
              for (final MapEntry(key: kind, value: ids) in kinds.entries)
                kind: ids.toList()..sort(),
            },
        },
      }),
    );
  }
}
