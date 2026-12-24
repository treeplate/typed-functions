import 'ast.dart';
import 'lexer.dart';

class ParseScope {
  final ParseScope? parent;
  final TypeOnlyScope typeScope;
  final Map<String, Expression> variables = {};
  final String debugName;
  final String file;

  ParseScope(this.parent, this.debugName, {String? file})
    : typeScope = TypeOnlyScope(parent?.typeScope, debugName),
      file = file ?? parent?.file ?? '<input>';

  Expression? lookup(String name) {
    final local = variables[name];
    if (local != null) return local;
    return parent?.lookup(name);
  }

  void declare(String name, Expression value, {int line = 1, int column = 1}) {
    if (variables.containsKey(name)) {
      throw LanguageError(
        'Variable $name is already declared',
        line,
        column,
        file,
      );
    }
    variables[name] = value;
  }
}

const Map<String, Expression> intrinsics = {
  'object': ConstantExpression(objectType),
  'error': ConstantExpression(errorType),
};

class Parser {
  final Lexer _lexer;
  final String _file;
  late Token _current;

  Parser(String source, {String file = '<input>'})
    : _lexer = Lexer(source, file: file),
      _file = file {
    _current = _lexer.nextToken();
  }

  Never _syntaxError(String message, {int? line, int? column}) {
    throw LanguageError(
      message,
      line ?? _current.line,
      column ?? _current.column,
      _file,
    );
  }

  void _consume() {
    if (_current is! EofToken) {
      _current = _lexer.nextToken();
    }
  }

  LanguageFunction parse() {
    return _parseFunction(
      EofToken(),
      const [],
      ConstantExpression(objectType),
      ParseScope(null, 'root', file: _file)..variables.addAll(intrinsics),
      'root',
    );
  }

  LanguageFunction _parseFunction(
    Token endingToken,
    List<({Expression type, String name, int line, int column})> parameters,
    Expression returnType,
    ParseScope parentScope,
    String? debugName,
  ) {
    final parseScope = ParseScope(parentScope, debugName ?? 'function');
    final runtimeParameters = <String>[];
    final body = <Statement>[];

    for (var i = 0; i < parameters.length; i++) {
      final parameter = parameters[i];
      runtimeParameters.add(parameter.name);
      parseScope.declare(
        parameter.name,
        VariableReferenceExpression(
          VariableReference(parameter.name, 0, i),
          objectType,
        ),
        line: parameter.line,
        column: parameter.column,
      );
      parseScope.typeScope.addVariableType(parameter.type);
    }

    while (_current != endingToken) {
      final statement = _parseStatement(parseScope);
      if (statement != null) {
        body.add(statement);
      }
    }
    final endLine = _current.line;
    final endColumn = _current.column;
    final endFile = _current.file;
    _consume();

    final parameterExpressions = parameters
        .map((parameter) => parameter.type)
        .toList();
    final functionType = LanguageTypeOfFunction(
      parameterExpressions,
      returnType,
      parentScope.typeScope,
      '$debugName type',
    );

    return LanguageFunction(functionType, runtimeParameters, (arguments) {
      final scope = Scope(null, debugName ?? 'function');
      for (final argument in arguments) {
        scope.addVariable(argument);
      }
      for (final statement in body) {
        final result = statement.execute(scope);
        switch (result) {
          case ReturnStatementResult(:final value):
            return value;
          case ErrorStatementResult():
            throw result;
          case SuccessStatementResult():
            break;
        }
      }
      throw LanguageError(
        'Function body did not return',
        endLine,
        endColumn,
        endFile,
      );
    }, debugName);
  }

  Statement? _parseStatement(ParseScope scope) {
    if (_current is IdentifierToken &&
        (_current as IdentifierToken).value == 'return') {
      _consume();
      final statement = ReturnStatement(_parseExpression(scope, null));
      if (_current is PunctuatorToken &&
          (_current as PunctuatorToken).value == ';') {
        _consume();
        return statement;
      }
      _syntaxError("Expected ';' after return statement");
    }

    if (_current is IdentifierToken &&
        (_current as IdentifierToken).value == 'declare') {
      _consume();
      final typeExpression = _parseTypeExpression(scope);

      if (_current is! IdentifierToken) {
        _syntaxError('Expected identifier after declared type');
      }
      final nameToken = _current as IdentifierToken;
      final name = nameToken.value;
      _consume();

      final valueExpression = _parseExpression(scope, name);
      if (!valueExpression.type.type.isSubtypeOf(typeExpression.type)) {
        _syntaxError(
          'Declared value is not a subtype of $name',
          line: nameToken.line,
          column: nameToken.column,
        );
      }

      scope.declare(
        name,
        valueExpression,
        line: nameToken.line,
        column: nameToken.column,
      );
      scope.typeScope.addVariableType(ConstantExpression(valueExpression.type));

      if (_current is PunctuatorToken &&
          (_current as PunctuatorToken).value == ';') {
        _consume();
        return null;
      }
      _syntaxError("Expected ';' after declare statement");
    }

    _syntaxError('Unknown statement');
  }

  Expression _parseTypeExpression(ParseScope scope) {
    final line = _current.line;
    final column = _current.column;
    final expression = _parseExpression(scope, null);
    if (expression.type is! LanguageTypeOfType) {
      _syntaxError(
        'Expression does not evaluate to a type',
        line: line,
        column: column,
      );
    }
    return expression;
  }

  Expression _parseExpression(ParseScope scope, String? debugName) {
    if (_current is IdentifierToken &&
        (_current as IdentifierToken).value == 'function') {
      _consume();
      final parameters =
          <({Expression type, String name, int line, int column})>[];

      while (true) {
        if (_current is PunctuatorToken &&
            (_current as PunctuatorToken).value == '->') {
          _consume();
          break;
        }
        final type = _parseTypeExpression(scope);
        if (_current is! IdentifierToken) {
          _syntaxError('Expected function parameter name');
        }
        final nameToken = _current as IdentifierToken;
        parameters.add((
          type: type,
          name: nameToken.value,
          line: nameToken.line,
          column: nameToken.column,
        ));
        _consume();
        if (_current is! PunctuatorToken ||
            (_current as PunctuatorToken).value != ',' &&
                (_current as PunctuatorToken).value != '->') {
          _syntaxError("Expected ',' or '->' after function parameter");
        }
        if ((_current as PunctuatorToken).value == '->') {
          _consume();
          break;
        }
        _consume();
      }

      final returnType = _parseTypeExpression(scope);

      if (_current is! PunctuatorToken ||
          (_current as PunctuatorToken).value != '{') {
        _syntaxError("Expected '{' to start function body");
      }
      _consume();
      return ConstantExpression(
        _parseFunction(
          PunctuatorToken('}'),
          parameters,
          returnType,
          scope,
          debugName,
        ),
      );
    }

    if (_current is IdentifierToken) {
      final identifier = _current as IdentifierToken;
      final name = identifier.value;
      _consume();
      final value = scope.lookup(name);
      if (value == null) {
        _syntaxError(
          'Unknown identifier: $name',
          line: identifier.line,
          column: identifier.column,
        );
      }
      return value;
    }

    _syntaxError('Unknown expression');
  }
}
