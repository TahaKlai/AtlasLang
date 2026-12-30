# AtlasLang 0.1

[Run Fibonacci](examples/fib.atlas) to print 55. Source uses ASCII identifiers
(letter or underscore followed by letters, underscores or digits), decimal
literals, printable ASCII strings without escapes, whitespace and // line comments.

~~~ebnf
program = { function | statement };
function = "fn" id "(" [ param { "," param } ] ")" "->" type block;
param = id ":" type;
type = "int" | "bool" | "string";
block = "{" { statement } "}";
statement = "let" id "=" expr ";" | "print" "(" expr ")" ";"
          | "return" expr ";" | "if" expr block [ "else" block ];
expr = conjunction { "||" conjunction };
conjunction = equality { "&&" equality };
equality = relation { ("==" | "!=") relation };
relation = sum { ("<" | "<=" | ">" | ">=") sum };
sum = product { ("+" | "-") product };
product = unary { ("*" | "/") unary };
unary = ("!" | "-") unary | number | string | "true" | "false"
      | id [ "(" [ expr { "," expr } ] ")" ] | "(" expr ")";
~~~

Binary operators associate left. Operands and arguments evaluate left first.
Boolean && skips its right side on false, || on true. Conditions and ! require
bool. Equality compares values of identical types. Ordering and arithmetic
require int. Literals range from 0 to 2147483647. Signed 32-bit arithmetic
wraps modulo 2^32, including minimum divided by -1. Division truncates toward
zero and a zero divisor aborts. Print emits the unquoted value and newline.

Immutable let shadows after its initializer until block exit. Function names
are unique in a separate namespace visible throughout, allowing mutual recursion.
Functions see parameters (distinct) and local bindings only. Return exits
the current function immediately and is illegal outside one. All paths must
return the declared type. Both branches count, even for constant conditions.
Unreachable statements are checked too.
