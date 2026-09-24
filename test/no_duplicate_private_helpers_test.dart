import 'dart:io';

import 'package:test/test.dart';

/// A private top-level function defined in two generator files is a copy,
/// and copies drift (the two enum writers reserved different names for the
/// same enum member until 2026-09-23). A helper both need lives in one
/// exported file. The rule is `~/.claude/rules/dart.md`, "One helper, not a
/// fourth copy".
void main() {
  test(
    'no private top-level function is defined in more than one lib file',
    () {
      final definition = RegExp(
        r'^(?:[A-Za-z_][\w<>, ?]*)\s+(_\w+)\(',
        multiLine: true,
      );
      final files = <String, List<String>>{};
      final dartFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final file in dartFiles) {
        for (final m in definition.allMatches(file.readAsStringSync())) {
          files.putIfAbsent(m.group(1)!, () => []).add(file.path);
        }
      }
      expect(files, isNotEmpty, reason: 'the scan must see some definitions');
      final copies = {
        for (final e in files.entries)
          if (e.value.length > 1) e.key: e.value,
      };
      expect(copies, isEmpty, reason: 'defined in more than one file: $copies');
    },
  );
}
