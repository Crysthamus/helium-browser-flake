{ prefix }:
let
  assertEq =
    name: expected: actual:
    if expected == actual then
      true
    else
      throw "${prefix} test failed: ${name}: expected ${builtins.toJSON expected}, got ${builtins.toJSON actual}";
in
{
  inherit assertEq;
}
