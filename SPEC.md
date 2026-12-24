A function programming language where types are first-class objects.
## Basic structure
A file is ran through this process:
1. `tokenization`
2. `parsing`
4. `execution`
## `tokenization`
### Result
The result of tokenization is a stream of tokens, which is passed to the parsing step. A token can be one of the following:  
- `identifier`, with one text field `value`
- One of `{`, `}`, `(`, `)`, `;`, `,`, `->`, `EOF`
### Process
The first step in tokenization is to create an iterator over the file's UTF-8 grapheme clusters ("characters"). Then, the following procedure is repeated every time a new token is requested.
1. If there are no characters left to consume, return `EOF`.
2. Consume a character.
2. If the character is:
     - Unicode Pattern_White_Space: return to the start of the procedure
   - Unicode ID_Start: Put it in a buffer, continue consuming characters and adding them to the buffer if they are in unicode ID_Continue, finally emit an `identifier` with the `value` being what's in the buffer.
   - `[`: consume characters until a `]` is consumed, emit no token.
   - One of `{`, `}`, `(`, `)`, `;`, `,`, `->`: emit the corresponding token
   - Anything else: error.
## `parsing`
### Result
The result of parsing is a `function` which is the root of a tree with nodes defined below.
#### `object`
Objects are things that are passed around first-class in the language. Every object has a `type`.
##### `type`
A type is an `object` that can represent other objects, used to define what functions can take and return, among other things. There are various kinds of types. Types can be subtypes of other types. The `type` of any type is a `type-type` with itself as the `value`.
###### `object-type`
Represents any `object`: only a subtype of itself.
###### `error-type`
Represents any `error`: only a subtype of itself and `object-type`.
###### `type-type`
It has one parameter `value`, and represents any `type` that represents something that is a subtype of `value`. As such, it is a subtype of `object-type`, and any `type-type` where this type's `value` is a subtype of its `value`.
###### `function-type`
It has two parameters, an array of `expression` called `parameters`, and an `expression` called `return-type`. The return type can refer to any parameter, and a parameter can refer to any previous parameters. It represents any function that can accept parameters with the types that you get by evaluating all the `parameters`, and returns something with a type that is a subtype of `return-type`. As such, it is a subtype of `object-type`, and any `function-type` with `parameters` that have types that are all subtypes of the types of this function's `parameters`, and the type of this function's `return-type` is a subtype of the type of its `return-type`.
##### `error`
An object representing an error.
##### `function`
It has two parameters, its `type`, which is a `function-type` that is also used to define what its parameter and return types are, and a black box called `body` that takes as many parameters as specified in `type`, and returns an object of the type specified in `type`.
#### `expression`
There are various kinds of expressions. Every expression has an `evaluate` function that returns an `object`, and a `type`.
##### `constant-expression`
It has one parameter, an `object`, and returns it for `evaluate` and its type for `type`.
##### `variable-expression`
It has two parameters, a reference to a variable (`value`) and a type (`type`), and returns the variable's value for `evaluate` and `type` for `type`.
#### `statement`
There are various kinds of statements. Every statement has an `execute` function that does the thing the statement is designed to do.
##### `return-statement`
It has one parameter, an `expression` named `value`. Its `execute` returns from its function with the result of calling `evaluate` on `value`.
### Process
Parsing a file is done through a recursive approach, starting with the `parse-function(EOF, parameters: empty array, return-type: object)` function. Below are a list of functions used:
#### `parse-function(token <token>, array of (type, name) pairs <parameters>, type <return-type>)`
Create a data structure (the `scope`), with a reference to the parent `scope` if available, and store in it all of `<parameters>` (using `variable-expression`). This should be passed to any calls to `parse-statement` or  `parse-expression`, including when other functions called by this function call `parse-statement` or `parse-expression`.
Call `parse-statement` until the next token is `<token>`, then return a `function` with:
- `type`: a `function-type` with `parameters` being the types of `<parameters>` and `return-type` being `<return-type>`.
- `body`: it executes every result of `parse-statement`.
#### `parse-statement`
After any statement, consume a token and if it's not a `;`, error.
If the next token is:
- identifier `return`: return a `return-statement` with `value` being the result of calling `parse-expression`.
- identifier `declare`: Consume the next token. It is `name`. If `name` is not an identifier, error. Call `parse-expression`, its result is `value`. Save a reference in the `scope` to `name` with its value being `value`. Return nothing.

#### `parse-expression`
If the next token is:
- identifier `function`: call `parse-expression`, its result is `type`. Consume a token, its result is `name`. If `name` is not an identifier, error. If the next token is `,`, consume it and repeat. The result of those calls are the `parameters`. If the next token is not `->`, error. Call `parse-expression`, its result is `return-type`. If the next token is not `{`, error.  Return the result of calling `parse-function(}, parameters, return-type)`.
- identifier: look it up in the scope and return its value.
## `execution`
Call the `body` of the function, with the following intrinsics:
- `object`: `object-type`
- `error`: `error-type`