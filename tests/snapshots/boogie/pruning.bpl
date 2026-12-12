function f(x: int): int;
function g(x: int): int;
axiom (forall x: int :: {:qid "q14"} { f(x) } f(x) == g(x));
axiom (forall x: int :: {:qid "q24"} { g(x) } g(x) > 0);

procedure {:rlimit 10000000} reached()
{
  assert {:msg "O1"} f(5) > 0;
}
