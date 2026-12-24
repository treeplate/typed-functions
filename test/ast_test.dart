import 'package:functional/ast.dart';
import 'package:test/test.dart';

class TestType extends LanguageType {
  final int id;

  const TestType(this.id);
}

class TestObject extends LanguageObject {
  @override
  final LanguageType type;

  const TestObject(this.type);
}

void main() {
  group('VariableReferenceExpression', () {
    test('evaluates to the referenced variable and has its declared type', () {
      const TestType declaredType = TestType(1);
      final TestObject value = TestObject(declaredType);
      final Scope scope = Scope(null, 'variable-reference-test');
      scope.addVariable(value);

      final VariableReferenceExpression expression =
          VariableReferenceExpression(
            VariableReference('value', 0, 0),
            declaredType,
          );

      expect(expression.eval(scope), same(value));
      expect(expression.type, same(declaredType));
    });
  });

  group('ReturnStatement', () {
    test('returns the evaluated expression value', () {
      const TestType valueType = TestType(1);
      const TestObject value = TestObject(valueType);
      final Scope scope = Scope(null, 'return-test');

      final StatementResult result = ReturnStatement(ConstantExpression(value))
          .execute(scope);

      expect(result, isA<ReturnStatementResult>());
      expect((result as ReturnStatementResult).value, same(value));
    });
  });

  group('LanguageFunction', () {
    test('calls the function body with parameters', () {
      const TestType parameterType = TestType(1);
      const TestObject parameter = TestObject(parameterType);
      final ConstantExpression parameterTypeExpression = ConstantExpression(
        parameterType,
      );
      final TypeOnlyScope typeScope = TypeOnlyScope(
        null,
        'language-function-test',
      );
      final LanguageTypeOfFunction functionType = LanguageTypeOfFunction(
        [parameterTypeExpression],
        parameterTypeExpression,
        typeScope,
        'language-function-test',
      );
      final LanguageFunction function = LanguageFunction(
        functionType,
        ['value'],
        (parameters) => parameters.single,
        'language-function-test',
      );

      expect(function.body([parameter]), same(parameter));
    });
  });
}
