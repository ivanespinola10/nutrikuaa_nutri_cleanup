import 'dart:io';

Future<void> main() async {
  final web = Directory('web');
  if (!web.existsSync()) throw StateError('Execute from the repository root.');
  final process = await Process.start(
    'dart', ['run', 'sqflite_common_ffi_web:setup', '--sqlite3mc', '--force'],
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  if (await process.exitCode != 0) throw StateError('SQLite Web setup failed.');
  for (final name in ['sqlite3.wasm', 'sqlite3mc.wasm', 'sqflite_sw.js']) {
    final file = File('web/$name');
    if (!file.existsSync() || file.lengthSync() == 0) {
      throw StateError('Missing SQLite web asset: $name');
    }
  }
}
