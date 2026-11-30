datatype Point$ { Point$mk(Point$.x: int, Point$.y: int) }
datatype Box$ { Box$mk(Box$.p: Point$, Box$.on: bool) }

procedure {:rlimit 10000000} boxes()
{
  var b: Box$;
  var c: Box$;

  b := Box$mk(Point$mk(1, 2), true);
  b := b->(Box$.p := b->Box$.p->(Point$.x := 5));
  assert {:msg "O1"} (b->Box$.p->Point$.x == 5) && b->Box$.on;
  assert {:msg "O2"} b->Box$.p->Point$.y == 2;
  havoc c;
  assert {:msg "O3"} c == b;
}
