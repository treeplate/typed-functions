import 'package:characters/characters.dart';

import 'ast.dart' show LanguageError;
import 'src/unicode.dart';

sealed class Token {
  final int line;
  final int column;
  final String file;

  const Token({this.line = 1, this.column = 1, this.file = '<input>'});
}

class IdentifierToken extends Token {
  final String value;

  IdentifierToken(this.value, {super.line, super.column, super.file});

  @override
  bool operator ==(Object other) =>
      other is IdentifierToken && value == other.value;

  @override
  int get hashCode => Object.hash(IdentifierToken, value);
}

class PunctuatorToken extends Token {
  final String value;

  PunctuatorToken(this.value, {super.line, super.column, super.file});

  @override
  bool operator ==(Object other) =>
      other is PunctuatorToken && value == other.value;

  @override
  int get hashCode => Object.hash(PunctuatorToken, value);
}

class EofToken extends Token {
  EofToken({super.line, super.column, super.file});

  @override
  bool operator ==(Object other) => other is EofToken;

  @override
  int get hashCode => runtimeType.hashCode;
}

class Lexer {
  final List<String> _characters;
  final String file;
  int _index = 0;
  int _line = 1;
  int _column = 1;
  bool _previousWasCarriageReturn = false;

  Lexer(String source, {this.file = '<input>'})
    : _characters = source.characters.toList();

  Token nextToken() {
    while (_index < _characters.length) {
      final line = _line;
      final column = _column;
      final cluster = _consumeCharacter();
      final rune = cluster.runes.first;

      if (cluster == '[') {
        final commentLine = line;
        final commentColumn = column;
        while (_index < _characters.length && _characters[_index] != ']') {
          _consumeCharacter();
        }
        if (_index == _characters.length) {
          throw LanguageError(
            'Unterminated bracketed text',
            commentLine,
            commentColumn,
            file,
          );
        }
        _consumeCharacter();
        continue;
      }

      if (isPatternSyntaxOrWhitespace(rune)) {
        if (cluster == '{' ||
            cluster == '}' ||
            cluster == '(' ||
            cluster == ')' ||
            cluster == ';' ||
            cluster == ',') {
          return PunctuatorToken(
            cluster,
            line: line,
            column: column,
            file: file,
          );
        }
        if (cluster == '-' &&
            _index < _characters.length &&
            _characters[_index] == '>') {
          _consumeCharacter();
          return PunctuatorToken('->', line: line, column: column, file: file);
        }
        if (!patternWhitespace.contains(rune)) {
          throw LanguageError(
            'Unexpected character: $cluster',
            line,
            column,
            file,
          );
        }
        continue;
      }

      if (isIDStart(rune)) {
        final buffer = StringBuffer(cluster);
        while (_index < _characters.length) {
          final next = _characters[_index];
          final nextRune = next.runes.first;
          if (!isIDContinue(nextRune)) break;
          buffer.write(_consumeCharacter());
        }
        return IdentifierToken(
          buffer.toString(),
          line: line,
          column: column,
          file: file,
        );
      }

      throw LanguageError('Unexpected character: $cluster', line, column, file);
    }
    return EofToken(line: _line, column: _column, file: file);
  }

  String _consumeCharacter() {
    final cluster = _characters[_index++];
    if (cluster == '\r\n') {
      _line++;
      _column = 1;
      _previousWasCarriageReturn = false;
    } else if (cluster == '\r') {
      _line++;
      _column = 1;
      _previousWasCarriageReturn = true;
    } else if (cluster == '\n') {
      if (!_previousWasCarriageReturn) _line++;
      _column = 1;
      _previousWasCarriageReturn = false;
    } else {
      _column++;
      _previousWasCarriageReturn = false;
    }
    return cluster;
  }

  void reset() {
    _index = 0;
    _line = 1;
    _column = 1;
    _previousWasCarriageReturn = false;
  }
}
