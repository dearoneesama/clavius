; fails:
; Boogie removes the declarations that no unit reaches. A reached axiom also reaches the axioms
; about the functions it names: the unit names only `f`, and its proof needs the axiom about `g`,
; which only the axiom about `f` names. A change in that pruning makes this check fail.
(FunDecl f [(VarDecl x int)] int)
(FunDecl g [(VarDecl x int)] int)
(Axiom
  (Forall
    [(VarDecl x int)]
    [(Trigger [(App f [(Var x)])])]
    (BinOp == (App f [(Var x)]) (App g [(Var x)]))))
(Axiom
  (Forall
    [(VarDecl x int)]
    [(Trigger [(App g [(Var x)])])]
    (BinOp > (App g [(Var x)]) (Int 0))))
(Unit reached linear
  []
  [(Check 1 (BinOp > (App f [(Int 5)]) (Int 0)))])

(obligation 1 :kind assert :node 0)
