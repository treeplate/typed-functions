import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('sets exit code to 10 for source errors', () async {
    final directory = await Directory.systemTemp.createTemp();
    final file = File('${directory.path}/input.functional');
    try {
      for (final source in ['@', 'return;']) {
        await file.writeAsString(source);
        final result = await Process.run(Platform.resolvedExecutable, [
          'run',
          'functional',
          file.path,
        ], workingDirectory: Directory.current.path);

        expect(result.exitCode, 10);
        expect(result.stderr, isNotEmpty);
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
