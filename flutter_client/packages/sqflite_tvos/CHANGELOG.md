## 0.0.4

* Synced to `sqflite_darwin` 2.4.6 (from 2.4.3+1): errors SQLite reports
  while stepping through results now reach Dart, a transaction SQLite rolled
  back by itself is reported, and each database's calls keep their order. The
  `Library/Caches` and privacy manifest fixes are unchanged.

## 0.0.3

* Re-verified against `sqflite_darwin` 2.4.3+1 (previously 2.4.2). No native
  code changes - upstream's changes in that range were tooling-only (Dart SDK
  constraint, SPM support). The two manual fixes from 0.0.2 remain in place
  and are now documented in `PORTING_REPORT.md`'s "Manual review items" so
  they survive future re-ports.

## 0.0.2

* **Fix:** `getDatabasesPath()` now resolves under `Library/Caches` instead of
  Documents. On a physical Apple TV the tvOS sandbox does not permit writes to
  Documents, so the canonical
  `openDatabase(join(await getDatabasesPath(), 'x.db'))` failed with
  `SQLITE_CANTOPEN`. The simulator sandbox permits the write, which masked this.
* **Behaviour change:** apps that created a database against the simulator under
  the old Documents path will resolve to a new, empty database. tvOS storage is
  purgeable by platform contract — data that must survive belongs on a server or
  in iCloud Key-Value Storage.

## 0.0.1

Initial release — tvOS implementation of `sqflite` for
[flutter-tvos](https://github.com/fluttertv/flutter-tvos). Generated
by `flutter-tvos plugin port` (modular-SwiftPM podspec) from
`sqflite_darwin`.

* **Supported:** full SQLite — `openDatabase`, `execute`, `rawQuery`,
  `query`, `insert`, `update`, `delete`, transactions, batches
  (`sqlite3` ships with tvOS).
* **Differs from iOS:** the tvOS sandbox is constrained and
  OS-managed caches can be purged — put the database under a
  `path_provider` directory (Documents / Application Support),
  **not** in a cache / temp dir, if you need durability.
* **Not supported on tvOS:** none for core SQLite usage.

14/14 integration tests pass. See `README.md` and
`PORTING_REPORT.md` for detail.
