(Unit main$1 linear
  [(VarDecl x$1 int)]
  [(Assign x$1 (Int 1))
   (Check 1 (BinOp == (Var x$1) (Int 1)))
   (Check 2
     (BinOp and
       (BinOp <= (Int -9007199254740992) (BinOp + (Var x$1) (Int 1)))
       (BinOp <= (BinOp + (Var x$1) (Int 1)) (Int 9007199254740992))))
   (Check 3 (BinOp == (BinOp + (Var x$1) (Int 1)) (Int 2)))
   (Check 4
     (BinOp and
       (BinOp <= (Int -9007199254740992) (BinOp * (Var x$1) (Int 2)))
       (BinOp <= (BinOp * (Var x$1) (Int 2)) (Int 9007199254740992))))
   (Check 5
     (BinOp and
       (BinOp <= (Int -9007199254740992) (BinOp - (Var x$1) (Int 2)))
       (BinOp <= (BinOp - (Var x$1) (Int 2)) (Int 9007199254740992))))
   (Check 6 (BinOp == (Var x$1) (Int 1)))
   (Branch
     (BinOp > (Var x$1) (Int 1))
     [(Check 7 (Bool false))]
     [(Branch
        (BinOp > (Var x$1) (Int 2))
        [(Check 8
           (BinOp and
             (BinOp <= (Int -9007199254740992) (BinOp - (Var x$1) (Int 1)))
             (BinOp <= (BinOp - (Var x$1) (Int 1)) (Int 9007199254740992))))
         (Check 9 (Bool false))]
        [])])
   (Check 10 (Bool false))])

(obligation 1 :kind assert :node 8)
(obligation 2 :kind range :node 12)
(obligation 3 :kind assert :node 16)
(obligation 4 :kind range :node 23)
(obligation 5 :kind range :node 26)
(obligation 6 :kind assert :node 27)
(obligation 7 :kind unreachable :node 34)
(obligation 8 :kind range :node 43)
(obligation 9 :kind unreachable :node 44)
(obligation 10 :kind unreachable :node 49)
