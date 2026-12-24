import 'dart:io';

import 'package:functional/ast.dart';
import 'package:functional/parser.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart run functional <file>');
    exitCode = 64;
    return;
  }

  final source = await File(arguments.single).readAsString();
  try {
    final function = Parser(source, file: arguments.single).parse();
    print(function.body(const []));
  } on LanguageError catch (error) {
    stderr.writeln(error);
    exitCode = 10;
  }
}
