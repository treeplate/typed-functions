// modified version of treeplate/syllad's test harness

import 'dart:io' hide exitCode;

import 'package:path/path.dart' as path;

void main() {
  Stopwatch stopwatch = Stopwatch()..start();
  final TestRunner interpreter = InterpreterRunner();
  final List<File> files =
      Directory('test-e2e')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (File file) =>
                file.path.endsWith('.tfn') &&
                !path.split(file.path).contains('test-manually'),
          )
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  int failedCount = interpreter.runTestSuite(files);
  print('Total time: ${stopwatch.elapsed}');
  if (failedCount > 0) {
    exit(1);
  }
}

abstract class TestRunner {
  String get description;

  bool shouldSkipTest(File file) => false;

  TestResult executeTest(File file);

  int runTestSuite(List<File> tests) {
    int skippedCount = 0;
    int failedCount = 0;
    int passedCount = 0;
    int newPasses = 0;
    int newFailures = 0;
    int remaining = tests.length;
    print('Running ${tests.length} tests for $description...');
    final Stopwatch stopwatch = Stopwatch()..start();
    for (File file in tests) {
      final String remainingTime = tests.length - remaining > 0
          ? '${(stopwatch.elapsed ~/ (tests.length - remaining)) * remaining}'
          : 'unknown';
      print(
        '$passedCount passed ($newPasses new), $failedCount failed ($newFailures new), $skippedCount skipped; testing ${path.basename(file.path)} ($remaining remaining, estimated time remaining: $remainingTime)',
      );
      final StringBuffer message = StringBuffer();
      if (shouldSkipTest(file)) {
        skippedCount += 1;
      } else {
        bool result = runAndEvaluateTest(file, message);
        if (result) {
          assert(message.isEmpty);
          passedCount += 1;
          if (path
                  .split(file.path)
                  .contains('not yet passing in $description') ||
              path.split(file.path).contains('not yet passing anywhere')) {
            newPasses += 1;
            print('NEW PASS: ${file.path}');
          }
        } else {
          assert(message.isNotEmpty);
          failedCount += 1;
          if (!path
                  .split(file.path)
                  .contains('not yet passing in $description') &&
              !path.split(file.path).contains('not yet passing anywhere')) {
            newFailures += 1;
            print('');
            print('NEW FAILURE: ./${file.path}:1');
            print(message.toString().trimRight());
            print('');
          } else {
            print('EXPECTED FAILURE: ${file.path}');
          }
        }
      }
      remaining -= 1;
    }
    print('\nResults for $description:');
    print('  ${tests.length} tests; $skippedCount skipped');
    print('  $failedCount errors (+$newFailures new)');
    print('  $passedCount passed (+$newPasses new)');
    print('');
    return failedCount;
  }

  // returns whether the test succeeded or not
  // message contains any diagnostics to print when returning false
  // message must be non-empty when returning false
  // message must be empty when returning true
  bool runAndEvaluateTest(File file, StringBuffer message) {
    // PARSE TEST TO FIND EXPECTATIONS
    List<String> lines = file.readAsLinesSync();
    final List<String> expectOutput = <String>[];
    bool expectError = false;
    bool sawExpectation = false;
    for (String line in lines) {
      const String expectedOutput = '[expected output: ';
      const String expectedError = '[expected error: '; // exact remainder of line is informative not prescriptive
      if (line.startsWith(expectedOutput)) {
        expectOutput.add(
          '${line.substring(expectedOutput.length, line.length - 1)}\n',
        );
        sawExpectation = true;
      } else if (line.startsWith(expectedError)) {
        expectError = true; // means we want host stderr to not be empty, this has to be checked by the host runner
        sawExpectation = true;
      } else if (line.isEmpty) {
        break;
      } else {
        message.writeln('Unrecognized line at top of file: $line');
        return false;
      }
    }
    if (!sawExpectation) {
      message.writeln('File has no specified expectations.');
      return false;
    }
    if (expectError) {
      if (expectOutput.isNotEmpty) {
        message.writeln(
          'Test cannot expect both an error and care about the test output.',
        );
        return false;
      }
    }

    // RUN TEST
    final TestResult result = executeTest(file);

    // VERIFY EXPECTATIONS
    switch (result.result) {
      case ResultCode.hostFailed:
        message.writeln('Host failure.');
        message.writeln(result.hostOutput);
        return false;
      case ResultCode.testError:
        if (expectError) {
          return true;
        }
        message.writeln('Unexpected compile-time error.');
        message.writeln(result.hostOutput);
        return false;
      case ResultCode.testRan:
        // Process output to make \r look like actual console output.
        final String actualOutput = result.testStdout
            .split('\n')
            .map((String line) {
              List<String> sublines = line.split('\r');
              String result = '';
              for (String subline in sublines) {
                if (result.length < subline.length) {
                  result = subline;
                } else {
                  result = result.replaceRange(0, subline.length, subline);
                }
              }
              return result;
            })
            .join('\n');
        bool failed = false;
        if (expectError) {
          message.writeln('Expected error did not occur.');
          failed = true;
        }
        if (!_checkOutputExpectation(
          actualOutput,
          expectOutput.join(''),
          'stdout',
          message,
        )) {
          failed = true;
        }
        if (result.testExitCode != 0) {
          message.writeln('Exit code was not zero.');
          failed = true;
        }
        if (failed) {
          result.describeInto(message);
        }
        return !failed;
    }
  }

  bool _checkOutputExpectation(
    String actual,
    String expected,
    String label,
    StringBuffer message,
  ) {
    if (expected.isEmpty) {
      return true;
    }
    if ((actual != expected)) {
      String actualLinesMessage = describeLineCount(actual);
      String expectedLinesMessage = describeLineCount(expected);
      String but;
      if (actualLinesMessage != expectedLinesMessage) {
        but = 'but';
      } else {
        but = 'and indeed';
      }
      message.writeln(
        '$label did not match expected output (expected $expectedLinesMessage, $but saw $actualLinesMessage):',
      );
      message.writeln(
        prettify(expected)
            .split('\n')
            .map((String line) => 'expect: $line')
            .join('\n'),
      );
      return false;
    }
    return true;
  }
}

enum ResultCode {
  hostFailed, // interpreter or compiler itself had an internal error (definite fail)
  testError, // test itself was found to have an error and could not be run (could be intentional)
  testRan, // test completed, expectations should be verified
}

class TestResult {
  const TestResult.testRan({
    required this.testStdout,
    required this.testStderr,
    required this.testExitCode,
  }) : result = ResultCode.testRan,
       hostOutput = '';

  const TestResult.hostFailed(this.hostOutput)
    : result = ResultCode.hostFailed,
      testStdout = '',
      testStderr = '',
      testExitCode = 0;

  const TestResult.compilationFailed(this.hostOutput)
    : result = ResultCode.testError,
      testStdout = '',
      testStderr = '',
      testExitCode = 0;

  final ResultCode result;
  final String hostOutput;
  final String testStdout;
  final String testStderr;
  final int testExitCode;

  void describeInto(StringBuffer message) {
    String exitDescription = switch (testExitCode) {
      10 => 'interpreter reported error', // interpreter-specific
      0 => '"success"',
      1 => '"failure"',
      254 => 'Dart reported compile-time error', // Dart-specific
      255 => 'Dart reported runtime error', // Dart-specific
      _ => 'unknown exit code',
    };
    message.writeln(
      prettify(testStdout)
          .split('\n')
          .map((String line) => 'stdout: $line')
          .join('\n'),
    );
    message.writeln(
      prettify(testStderr)
          .split('\n')
          .map((String line) => 'stderr: $line')
          .join('\n'),
    );
    message.writeln(
      'exit code: $testExitCode (0x${testExitCode.toRadixString(16).padLeft(8, "0")}, $exitDescription)',
    );
  }

  @override
  String toString() => '$testExitCode => $result';
}

String prettify(String s) {
  if (s.isEmpty) {
    return '<empty>';
  }
  return s.replaceAllMapped(RegExp(r'[^ -\x5B\x5D-\x7F]'), (Match match) {
    if (match.group(0) == '\r') {
      return '\\r';
    }
    if (match.group(0) == '\n') {
      if (match.end == s.length) {
        return '\\n';
      }
      return '\\n\n';
    }
    if (match.group(0) == '\\') {
      return '\\\\';
    }
    final String hex = match
        .group(0)!
        .runes
        .single
        .toRadixString(16)
        .padLeft(4, '0');
    return '\\u$hex';
  });
}

String describeLineCount(String s) {
  if (s.isEmpty) {
    return 'nothing';
  }
  int lineCount = s.split('\n').length;
  if (s.endsWith('\n')) {
    lineCount -= 1;
  }
  if (lineCount == 1) {
    return 'one line';
  }
  return '$lineCount lines';
}

class InterpreterRunner extends TestRunner {
  InterpreterRunner() {
    final ProcessResult result = Process.runSync('dart', [
      'compile',
      'exe',
      'bin/functional.dart',
    ]);
    if (result.exitCode != 0) {
      print(result.stdout);
      print(result.stderr);
      throw Exception('Could not compile interpreter.');
    }
  }

  @override
  String get description => 'interpreter';

  @override
  bool shouldSkipTest(File file) {
    return path.split(file.path).contains('compiler-specific');
  }

  @override
  TestResult executeTest(File file) {
    final ProcessResult result = Process.runSync('bin/functional.exe', [
      './${file.path}',
    ]);
    switch (result.exitCode) {
      case 10:
        return TestResult.compilationFailed(
          'Stderr:\n${prettify(result.stderr)}',
        );
      case 255:
        return TestResult.hostFailed('Stderr:\n${prettify(result.stderr)}');
      default:
        return TestResult.testRan(
          testStdout: result.stdout,
          testStderr: result.stderr,
          testExitCode: result.exitCode,
        );
    }
  }
}

// */