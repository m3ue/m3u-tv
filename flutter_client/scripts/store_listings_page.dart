// Builds build/store-listings.html: STORE_LISTINGS.md as a tabbed page, one
// tab per store and platform, with a copy button, character count and rule
// checks on every field. STORE_LISTINGS.md stays the source of truth; edit
// it, then rebuild the page.
//
// Run from flutter_client/:
//   dart run scripts/store_listings_page.dart          # build
//   dart run scripts/store_listings_page.dart --open   # build and open it

import 'dart:convert';
import 'dart:io';

const _source = 'STORE_LISTINGS.md';
const _template = 'scripts/store-listings/viewer.html';
const _output = 'build/store-listings.html';
const _placeholder = '/*STORE_LISTINGS_JSON*/null';

Future<void> main(List<String> args) async {
  final markdown = await File(_source).readAsString();
  final template = await File(_template).readAsString();
  if (!template.contains(_placeholder)) {
    stderr.writeln('$_template has no $_placeholder placeholder.');
    exit(1);
  }
  // JSON is a valid JS string literal; escaping "</" keeps a "</script>" in
  // the listings from closing the page's script tag.
  final literal = jsonEncode(markdown).replaceAll('</', r'<\/');
  final builtAt = DateTime.now()
      .toIso8601String()
      .substring(0, 16)
      .replaceFirst('T', ' ');
  final html = template.replaceFirst(
    _placeholder,
    '$literal;\nwindow.GENERATED_AT = ${jsonEncode(builtAt)}',
  );
  final out = File(_output);
  await out.parent.create(recursive: true);
  await out.writeAsString(html);
  stdout.writeln('Wrote ${out.absolute.path}');

  if (args.contains('--open')) {
    final opener = Platform.isMacOS
        ? 'open'
        : Platform.isWindows
        ? 'explorer'
        : 'xdg-open';
    await Process.run(opener, [out.absolute.path]);
  }
}
