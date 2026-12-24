import 'package:functional/ast.dart';
import 'package:functional/parser.dart';
import 'package:test/test.dart';

void main() {
  test('reports syntax errors as LanguageError with source location', () {
    expect(
      () => Parser('return;', file: 'example.fun').parse(),
      throwsA(
        isA<LanguageError>()
            .having((error) => error.file, 'file', 'example.fun')
            .having((error) => error.line, 'line', 1)
            .having((error) => error.column, 'column', 7),
      ),
    );
  });

  test('reports missing return as LanguageError', () {
    final function = Parser('', file: 'empty.fun').parse();

    expect(
      () => function.body(const []),
      throwsA(
        isA<LanguageError>()
            .having(
              (error) => error.message,
              'message',
              'Function body did not return',
            )
            .having((error) => error.file, 'file', 'empty.fun')
            .having((error) => error.line, 'line', 1)
            .having((error) => error.column, 'column', 1),
      ),
    );
  });
}
