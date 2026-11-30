(Unit main$1 linear
  [(VarDecl x$1 int)
   (VarDecl a$2 int)
   (VarDecl b$3 bool)
   (VarDecl x$4 int)
   (VarDecl y$5 int)
   (VarDecl n$6 int)
   (VarDecl m$7 int)]
  [(Assign x$1 (Int 1))
   (Assign a$2 (Var x$1))
   (Assign b$3 (Bool true))
   (Check 1
     (BinOp and
       (BinOp <= (Int -9007199254740992) (BinOp + (Var x$1) (Int 1)))
       (BinOp <= (BinOp + (Var x$1) (Int 1)) (Int 9007199254740992))))
   (Assign x$4 (BinOp + (Var x$1) (Int 1)))
   (Assign y$5 (Var x$4))
   (Assign n$6 (BinOp - (Var y$5) (Int 1)))
   (Check 2 (BinOp <= (Int 0) (Var n$6)))
   (Assign m$7 (Var n$6))])

(obligation 1 :kind range :node 11)
(obligation 2 :kind nat :node 29)
