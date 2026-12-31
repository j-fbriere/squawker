import 'dart:convert';

import 'package:html/parser.dart' as html_parser;

/// The import maps of a page, which make the browser load other files than those its modules name.
class ImportMap {
  final Map<String, Uri> _redirects;

  const ImportMap._(this._redirects);

  factory ImportMap.ofPage(Uri page, String html) => ImportMap._({
    for (final script in html_parser.parse(html).querySelectorAll('script[type="importmap"]'))
      for (final MapEntry(:key, :value) in _importsOf(script.text).entries)
        if (value is String) _keyOf(page, key): page.resolve(value),
  });

  /// The file the browser loads when the module at [base] imports [specifier].
  Uri resolve(Uri base, String specifier) => _redirects[_keyOf(base, specifier)] ?? base.resolve(specifier);

  /// A bare name, such as `react`, is not relative to the file that imports it.
  static String _keyOf(Uri base, String specifier) =>
      specifier.startsWith(RegExp(r'\.{0,2}/')) || Uri.parse(specifier).hasScheme
      ? '${base.resolve(specifier)}'
      : specifier;

  /// Empty when the map is malformed, as browsers then ignore it.
  static Map<String, dynamic> _importsOf(String importMap) {
    try {
      return switch (jsonDecode(importMap)) {
        {'imports': final Map<String, dynamic> imports} => imports,
        _ => const {},
      };
    } on FormatException {
      return const {};
    }
  }
}
