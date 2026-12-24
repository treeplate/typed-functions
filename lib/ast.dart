abstract class LanguageObject {
  const LanguageObject();

  LanguageType get type;
}

abstract class LanguageType extends LanguageObject {
  const LanguageType();
  @override
  LanguageType get type => LanguageTypeOfType(this);
  bool isSubtypeOf(LanguageType other) => this == other;
}

class LanguageTypeOfObject extends LanguageType {
  static const LanguageTypeOfObject singleton = ._();
  const LanguageTypeOfObject._();

  @override
  String toString() => 'object';
}
class LanguageTypeOfError extends LanguageType {
  static const LanguageTypeOfError singleton = ._();
  const LanguageTypeOfError._();

  @override
  String toString() => 'error';

  @override
  bool isSubtypeOf(LanguageType other) {
    return other is LanguageTypeOfError || other is LanguageTypeOfObject;
  }
}

const LanguageTypeOfObject objectType = LanguageTypeOfObject.singleton;
const LanguageTypeOfError errorType = LanguageTypeOfError.singleton;

class LanguageTypeOfType extends LanguageType {
  final LanguageType typeArgument;

  const new(this.typeArgument);

  @override
  bool isSubtypeOf(LanguageType other) {
    if (other is LanguageTypeOfType) {
      return typeArgument.isSubtypeOf(other.typeArgument);
    }
    return other is LanguageTypeOfObject;
  }

  @override
  String toString() => 'type(object)';
}

class LanguageTypeOfFunction extends LanguageType {
  final List<Expression> parameterTypes;
  final Expression returnType;
  final TypeOnlyScope outerScope;
  final String? debugName;

  new(this.parameterTypes, this.returnType, this.outerScope, this.debugName)
    : assert(parameterTypes.every((e) => e.type is LanguageTypeOfType)),
      assert(returnType.type is LanguageTypeOfType);

  @override
  bool isSubtypeOf(LanguageType other) {
    if (other is LanguageTypeOfFunction) {
      if (other.parameterTypes.length != parameterTypes.length) return false;
      // String Function(Type<Object> T, T cat) is a subtype of String Function(Type<String> T, T cat)
      TypeOnlyScope scope = TypeOnlyScope(outerScope, debugName ?? 'function type');
      TypeOnlyScope otherScope = TypeOnlyScope(outerScope, other.debugName ?? 'function type');
      int i = 0;
      for (Expression parameterType in parameterTypes) {
        Expression otherParameterType = other.parameterTypes[i++];
        if (!otherParameterType
            .simplify(otherScope)
            .type
            .isSubtypeOf(parameterType.simplify(scope).type)) {
          return false;
        }
        scope.addVariableType(parameterType.simplify(scope));
        otherScope.addVariableType(otherParameterType.simplify(otherScope));
      }
      return returnType
          .simplify(scope)
          .type
          .isSubtypeOf(other.returnType.simplify(otherScope).type);
    } else {
      return other is LanguageTypeOfObject;
    }
  }

  @override
  String toString() {
    final parameterTypesString = parameterTypes.join(', ');
    return 'function($parameterTypesString) -> $returnType';
  }
}

class LanguageFunction extends LanguageObject {
  @override
  final LanguageTypeOfFunction type;
  final List<String> parameterNames;
  final LanguageObject Function(List<LanguageObject>) body;
  final String? debugName;
  // TODO: only store parameterNames in debug mode

  new(this.type, this.parameterNames, this.body, this.debugName)
    : assert(parameterNames.length == type.parameterTypes.length);

  @override
  String toString() {
    List<String> typedParameters = [];
    int i = 0;
    while (i < parameterNames.length) {
      typedParameters.add('${type.parameterTypes[i]} ${parameterNames[i]}');
      i++;
    }
    return '<function${debugName == null ? '' : ' $debugName'}(${typedParameters.join(', ')}) -> ${type.returnType}>';
  }
}

class TypeOnlyScope {
  final TypeOnlyScope? parent;
  final int stepsDownTree;
  List<Expression> variableTypes = [];
  final String debugName;

  new(this.parent, this.debugName)
    : stepsDownTree = parent?.stepsDownTree ?? -1 + 1;

  void addVariableType(Expression type) {
    variableTypes.add(type);
  }

  @override
  String toString() => 'TOS<$debugName>';
}

class Scope {
  final Scope? parent;
  final int stepsDownTree;

  final List<LanguageObject> _variables = [];

  // must be done in the same order as the variable references are created
  void addVariable(LanguageObject variable) {
    _variables.add(variable);
  }

  LanguageObject getVariable(VariableReference reference) {
    return getVariableAt(
      reference.name,
      reference.stepsDownTree,
      reference.index,
    );
  }

  LanguageObject getVariableAt(String name, int stepsDownTree, int index) {
    if (stepsDownTree == this.stepsDownTree) {
      return _variables[index];
    }
    if (parent == null) {
      throw Exception("Variable reference $name is out of scope");
    }
    return parent!.getVariableAt(name, stepsDownTree, index);
  }

  final String debugName;

  new(this.parent, this.debugName)
    : stepsDownTree = parent?.stepsDownTree ?? -1 + 1;

  @override
  String toString() => 'S<$debugName>';
}

class VariableReference {
  final String name; // TODO: only store this in debug mode
  final int stepsDownTree;
  final int index;

  new(this.name, this.stepsDownTree, this.index);

  @override
  String toString() => name;
}

abstract class Expression {
  const Expression();

  LanguageObject eval(Scope scope);
  Expression simplify(TypeOnlyScope scope) => this;
  LanguageObject? get constantValue => null;
  LanguageType get type => constantValue?.type ?? _type;
  LanguageType get _type =>
      throw UnimplementedError("getter _type not implemented for $runtimeType");
}

class ConstantExpression extends Expression {
  final LanguageObject value;

  const new(this.value);

  @override
  LanguageObject eval(Scope scope) => value;
  @override
  LanguageObject? get constantValue => value;

  @override
  String toString() => '$value';
}

class VariableReferenceExpression extends Expression {
  final VariableReference reference;
  @override
  final LanguageType type;

  new(this.reference, this.type);

  @override
  LanguageObject eval(Scope scope) {
    return scope.getVariable(reference);
  }

  @override
  String toString() => '$reference';
}

sealed class StatementResult {}

class ReturnStatementResult extends StatementResult {
  final LanguageObject value;

  new(this.value);

  @override
  String toString() => 'ReturnStatementResult($value)';
}

class ErrorStatementResult extends StatementResult {
  final LanguageError value;

  new(this.value);

  @override
  String toString() => 'ErrorStatementResult($value)';
}

class SuccessStatementResult extends StatementResult {
  @override
  String toString() => 'SuccessStatementResult()';
}

abstract class Statement {
  StatementResult execute(Scope scope);
}

class ReturnStatement extends Statement {
  final Expression value;

  new(this.value);

  @override
  StatementResult execute(Scope scope) {
    return ReturnStatementResult(value.eval(scope));
  }

  @override
  String toString() => 'return $value;';
}

class LanguageError extends LanguageObject implements Exception {
  final String message;
  final int line;
  final int column;
  final String file;

  new(this.message, this.line, this.column, this.file);

  @override
  LanguageType get type => errorType;

  @override
  String toString() => '$message at $file:$line:$column';
}