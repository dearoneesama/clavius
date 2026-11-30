; fails: O3
; A record's constructor builds a value from its fields, a Field reads one, and a With gives the
; value with one field replaced. A field may hold another record.
(RecordDecl Point$ Point$mk [(VarDecl Point$.x int) (VarDecl Point$.y int)])
(RecordDecl Box$ Box$mk [(VarDecl Box$.p Point$) (VarDecl Box$.on bool)])
(Unit boxes linear
  [(VarDecl b Box$) (VarDecl c Box$)]
  [(Assign b (App Box$mk [(App Point$mk [(Int 1) (Int 2)]) (Bool true)]))
   (Assign b (With Box$.p (Var b) (With Point$.x (Field Box$.p (Var b)) (Int 5))))
   (Check 1 (BinOp and (BinOp == (Field Point$.x (Field Box$.p (Var b))) (Int 5)) (Field Box$.on (Var b))))
   (Check 2 (BinOp == (Field Point$.y (Field Box$.p (Var b))) (Int 2)))
   (Havoc c)
   (Check 3 (BinOp == (Var c) (Var b)))])

(obligation 1 :kind assert :node 0)
(obligation 2 :kind assert :node 0)
(obligation 3 :kind assert :node 0)
