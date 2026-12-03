(RecordDecl elaborate.equality.Q$ elaborate.equality.Q$mk [(VarDecl elaborate.equality.Q$.on bool)])
(RecordDecl elaborate.equality.P$ elaborate.equality.P$mk
  [(VarDecl elaborate.equality.P$.q elaborate.equality.Q$)
   (VarDecl elaborate.equality.P$.r elaborate.equality.Q$)])

(Unit bump$1 linear
  [(VarDecl q$2 elaborate.equality.Q$)
   (VarDecl result$3 elaborate.equality.Q$)
   (VarDecl $t1 elaborate.equality.Q$)]
  [(Assume 1 (Bool true))
   (Assign $t1 (Var q$2))
   (Block body
     [(Assign q$2
        (With elaborate.equality.Q$.on (Var q$2) (Not (Field elaborate.equality.Q$.on (Var q$2)))))
      (Assign result$3 (App elaborate.equality.Q$mk [(Field elaborate.equality.Q$.on (Var q$2))]))
      (Exit body)
      (Check 1 (Bool false))])])
(Unit f$4 linear
  [(VarDecl a$5 elaborate.equality.P$)
   (VarDecl m$6 elaborate.equality.P$)
   (VarDecl result$7 bool)
   (VarDecl $t1 elaborate.equality.P$)
   (VarDecl same$9 bool)
   (VarDecl differ$10 bool)
   (VarDecl alike$11 bool)
   (VarDecl other$12 bool)
   (VarDecl $t2 elaborate.equality.Q$)
   (VarDecl $t3 elaborate.equality.Q$)
   (VarDecl fresh$13 bool)]
  [(Assume 2 (Bool true))
   (Assume 3 (Bool true))
   (Assign $t1 (Var m$6))
   (Block body
     [(Assign same$9 (Bool true))
      (Assign differ$10 (Bool true))
      (Assign alike$11
        (BinOp ==
          (Field elaborate.equality.P$.q (Var a$5))
          (Field elaborate.equality.P$.r (Var a$5))))
      (Assign other$12 (Bool false))
      (Havoc $t2)
      (Havoc $t3)
      (Assign m$6 (With elaborate.equality.P$.q (Var m$6) (Var $t3)))
      (Assign fresh$13 (Bool false))
      (Assign result$7
        (BinOp and
          (BinOp and (BinOp and (Var same$9) (Var differ$10)) (Not (Var other$12)))
          (Not (Var fresh$13))))
      (Check 2 (BinOp == (Var result$7) (BinOp == (Var a$5) (Var a$5))))
      (Exit body)
      (Check 3 (Bool false))])])

(obligation 1 :kind missing_return :node 32)
(obligation 2 :kind post :node 111 :clause 46)
(obligation 3 :kind missing_return :node 113)

(assumption 1 :kind boundary :node 15 :decl 32)
(assumption 2 :kind boundary :node 49 :decl 113)
(assumption 3 :kind boundary :node 50 :decl 113)
