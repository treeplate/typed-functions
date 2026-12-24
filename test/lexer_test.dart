import 'package:functional/ast.dart';
import 'package:functional/lexer.dart';
import 'package:test/test.dart';

void main() {
  test('tokens compare by token kind and value', () {
    expect(IdentifierToken('name'), IdentifierToken('name'));
    expect(PunctuatorToken('->'), PunctuatorToken('->'));
    expect(EofToken(), EofToken());
    expect(IdentifierToken('name'), isNot(PunctuatorToken('name')));
  });

  test('nextToken returns punctuators and identifiers in order', () {
    final lexer = Lexer('return hello -> { }');

    expect((lexer.nextToken() as IdentifierToken).value, 'return');
    expect((lexer.nextToken() as IdentifierToken).value, 'hello');
    expect((lexer.nextToken() as PunctuatorToken).value, '->');
    expect((lexer.nextToken() as PunctuatorToken).value, '{');
    expect((lexer.nextToken() as PunctuatorToken).value, '}');
    expect(lexer.nextToken(), isA<EofToken>());
  });

  test('skips text enclosed in square brackets', () {
    final lexer = Lexer('before[ ignored ; -> ]after');

    expect((lexer.nextToken() as IdentifierToken).value, 'before');
    expect((lexer.nextToken() as IdentifierToken).value, 'after');
    expect(lexer.nextToken(), isA<EofToken>());
  });

  test('rejects bracketed text without a closing bracket', () {
    final lexer = Lexer('before[ ignored');

    expect(lexer.nextToken(), isA<IdentifierToken>());
    expect(lexer.nextToken, throwsA(isA<LanguageError>()));
  });
}
