(RecordDecl elaborate.moves.Q$ elaborate.moves.Q$mk [(VarDecl elaborate.moves.Q$.on bool)])
(RecordDecl elaborate.moves.P$ elaborate.moves.P$mk
  [(VarDecl elaborate.moves.P$.x int)
   (VarDecl elaborate.moves.P$.q elaborate.moves.Q$)
   (VarDecl elaborate.moves.P$.r elaborate.moves.Q$)])
(FunDecl elaborate.moves.P$wf [(VarDecl v elaborate.moves.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.moves.P$)]
    [(Trigger [(App elaborate.moves.P$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.moves.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.moves.P$.x (Var v)))
        (BinOp <= (Field elaborate.moves.P$.x (Var v)) (Int 9007199254740992))))))

(Unit swap$1 linear
  [(VarDecl a$2 elaborate.moves.P$)
   (VarDecl $t1 elaborate.moves.P$)
   (VarDecl $t2 elaborate.moves.Q$)
   (VarDecl $t3 elaborate.moves.Q$)]
  [(Assume 1 (App elaborate.moves.P$wf [(Var a$2)]))
   (Assign $t1 (Var a$2))
   (Block body
     [(Assign $t2 (Field elaborate.moves.P$.r (Var a$2)))
      (Assign $t3 (Field elaborate.moves.P$.q (Var a$2)))
      (Assign a$2 (With elaborate.moves.P$.q (Var a$2) (Var $t2)))
      (Assign a$2 (With elaborate.moves.P$.r (Var a$2) (Var $t3)))])])
(Unit take$3 linear
  [(VarDecl a$4 elaborate.moves.P$)
   (VarDecl result$5 bool)
   (VarDecl $t1 elaborate.moves.P$)
   (VarDecl t$6 elaborate.moves.Q$)
   (VarDecl x$7 elaborate.moves.Q$)
   (VarDecl $t2 elaborate.moves.Q$)
   (VarDecl $t3 elaborate.moves.Q$)
   (VarDecl $t4 int)
   (VarDecl $t5 bool)]
  [(Assume 2 (App elaborate.moves.P$wf [(Var a$4)]))
   (Assign $t1 (Var a$4))
   (Block body
     [(Assign t$6 (App elaborate.moves.Q$mk [(Bool true)]))
      (Assign x$7 (App elaborate.moves.Q$mk [(Bool false)]))
      (Assign $t2 (Field elaborate.moves.P$.q (Var a$4)))
      (Assign $t3 (Var t$6))
      (Assign x$7 (Var $t2))
      (Assign a$4 (With elaborate.moves.P$.q (Var a$4) (Var $t3)))
      (Assign x$7
        (With elaborate.moves.Q$.on (Var x$7) (Not (Field elaborate.moves.Q$.on (Var x$7)))))
      (Assign $t4 (Int 1))
      (Assign $t5 (Field elaborate.moves.Q$.on (Var x$7)))
      (Assign a$4 (With elaborate.moves.P$.x (Var a$4) (Var $t4)))
      (Assign a$4
        (With elaborate.moves.P$.r
          (Var a$4)
          (With elaborate.moves.Q$.on (Field elaborate.moves.P$.r (Var a$4)) (Var $t5))))
      (Assign result$5 (Field elaborate.moves.Q$.on (Field elaborate.moves.P$.q (Var a$4))))
      (Exit body)
      (Check 1 (Bool false))])])

(obligation 1 :kind missing_return :node 92)

(assumption 1 :kind boundary :node 15 :decl 30)
(assumption 2 :kind boundary :node 38 :decl 92)
