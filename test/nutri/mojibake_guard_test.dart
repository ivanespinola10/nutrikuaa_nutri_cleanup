import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repository text files do not contain common mojibake markers', () {
    const roots = <String>[
      'lib',
      'docs',
      'scripts',
      'tools',
      'web',
      'functions/lib',
      'functions/test',
    ];

    const rootFiles = <String>[
      'README.md',
      'functions/index.js',
      'functions/package.json',
      'ARCHITECTURE.md',
      'PRODUCT_SPEC.md',
      'pubspec.yaml',
      'firebase.json',
      'firestore.rules',
      'tester_firebase.example.json',
      '.github/workflows/ci.yml',
      '.github/workflows/build-official-food-catalog.yml',
      '.github/workflows/food-importer-ci.yml',
    ];

    const textExtensions = <String>{
      '.dart',
      '.md',
      '.json',
      '.csv',
      '.ps1',
      '.yaml',
      '.yml',
      '.html',
      '.txt',
      '.py',
      '.js',
      '.xml',
    };

    const suspicious = <String>[
      '\u00c3\u00a1',
      '\u00c3\u00a9',
      '\u00c3\u00ad',
      '\u00c3\u00b3',
      '\u00c3\u00ba',
      '\u00c3\u00b1',
      'Ãƒ',
      'Ã‚',
      'â€¦',
      'â€',
      'ðŸ',
      'ï¿½',
      '�',
    ];

    final files = <File>[];

    for (final root in roots) {
      final directory = Directory(root);
      if (!directory.existsSync()) continue;

      for (final entity in directory.listSync(recursive: true)) {
        if (entity is! File) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.contains('/build/') ||
            normalized.contains('/.dart_tool/')) {
          continue;
        }

        final dot = normalized.lastIndexOf('.');
        final extension = dot == -1 ? '' : normalized.substring(dot);
        if (textExtensions.contains(extension)) {
          files.add(entity);
        }
      }
    }

    for (final path in rootFiles) {
      final file = File(path);
      if (file.existsSync()) files.add(file);
    }

    final failures = <String>[];

    for (final file in files) {
      String text;
      try {
        text = file.readAsStringSync();
      } on FormatException catch (error) {
        failures.add('${file.path}: invalid UTF-8 ($error)');
        continue;
      }

      final lines = text.split('\n');
      for (var index = 0; index < lines.length; index++) {
        final line = lines[index];
        for (final marker in suspicious) {
          if (line.contains(marker)) {
            failures.add(
              '${file.path}:${index + 1}: contains suspicious marker "$marker"',
            );
          }
        }
      }
    }

    expect(
      failures,
      isEmpty,
      reason: failures.isEmpty
          ? null
          : 'Potential encoding corruption found:\n${failures.join('\n')}',
    );
  });
}
