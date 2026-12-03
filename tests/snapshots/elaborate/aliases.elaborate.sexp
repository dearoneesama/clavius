(RecordDecl elaborate.aliases.Q$ elaborate.aliases.Q$mk [(VarDecl elaborate.aliases.Q$.on bool)])
(RecordDecl elaborate.aliases.P$ elaborate.aliases.P$mk
  [(VarDecl elaborate.aliases.P$.x int) (VarDecl elaborate.aliases.P$.q elaborate.aliases.Q$)])
(FunDecl elaborate.aliases.P$wf [(VarDecl v elaborate.aliases.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.aliases.P$)]
    [(Trigger [(App elaborate.aliases.P$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.aliases.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.aliases.P$.x (Var v)))
        (BinOp <= (Field elaborate.aliases.P$.x (Var v)) (Int 9007199254740992))))))

(Unit flip$1 linear
  [(VarDecl q$2 elaborate.aliases.Q$) (VarDecl $t1 elaborate.aliases.Q$)]
  [(Assume 1 (Bool true))
   (Assign $t1 (Var q$2))
   (Block body
     [(Assign q$2
        (With elaborate.aliases.Q$.on
          (Var q$2)
          (Not (Field elaborate.aliases.Q$.on (Var q$2)))))])])
(Unit f$3 linear
  [(VarDecl p$4 elaborate.aliases.P$)
   (VarDecl result$5 bool)
   (VarDecl $t1 elaborate.aliases.P$)
   (VarDecl $t2 elaborate.aliases.Q$)
   (VarDecl $t3 bool)
   (VarDecl $t4 int)
   (VarDecl $t5 int)]
  [(Assume 2 (App elaborate.aliases.P$wf [(Var p$4)]))
   (Assign $t1 (Var p$4))
   (Block body
     [(Assign p$4
        (With elaborate.aliases.P$.q
          (Var p$4)
          (With elaborate.aliases.Q$.on (Field elaborate.aliases.P$.q (Var p$4)) (Bool true))))
      (Assign p$4
        (With elaborate.aliases.P$.q
          (Var p$4)
          (With elaborate.aliases.Q$.on (Field elaborate.aliases.P$.q (Var p$4)) (Bool false))))
      (Havoc $t2)
      (Assign p$4 (With elaborate.aliases.P$.q (Var p$4) (Var $t2)))
      (Block loop$1
        [(Havoc $t3)
         (Assign p$4
           (With elaborate.aliases.P$.q
             (Var p$4)
             (With elaborate.aliases.Q$.on (Field elaborate.aliases.P$.q (Var p$4)) (Var $t3))))
         (Havoc $t4)
         (Assign p$4 (With elaborate.aliases.P$.x (Var p$4) (Var $t4)))
         (Assume 3
           (BinOp and
             (BinOp <= (Int -9007199254740992) (Var $t4))
             (BinOp <= (Var $t4) (Int 9007199254740992))))
         (Assign $t5 (Field elaborate.aliases.P$.x (Var p$4)))
         (Branch
           (BinOp > (Field elaborate.aliases.P$.x (Var p$4)) (Int 0))
           [(Assign p$4
              (With elaborate.aliases.P$.q
                (Var p$4)
                (With elaborate.aliases.Q$.on
                  (Field elaborate.aliases.P$.q (Var p$4))
                  (Not (Field elaborate.aliases.Q$.on (Field elaborate.aliases.P$.q (Var p$4)))))))
            (Check 1
              (BinOp and
                (BinOp <=
                  (Int -9007199254740992)
                  (BinOp - (Field elaborate.aliases.P$.x (Var p$4)) (Int 1)))
                (BinOp <=
                  (BinOp - (Field elaborate.aliases.P$.x (Var p$4)) (Int 1))
                  (Int 9007199254740992))))
            (Assign p$4
              (With elaborate.aliases.P$.x
                (Var p$4)
                (BinOp - (Field elaborate.aliases.P$.x (Var p$4)) (Int 1))))
            (Check 2
              (BinOp and
                (BinOp <= (Int 0) (Var $t5))
                (BinOp < (Field elaborate.aliases.P$.x (Var p$4)) (Var $t5))))
            (Assume 4 (Bool false))]
           [])])
      (Assign result$5 (Field elaborate.aliases.Q$.on (Field elaborate.aliases.P$.q (Var p$4))))
      (Exit body)
      (Check 3 (Bool false))])])

(obligation 1 :kind range :node 79)
(obligation 2 :kind decrease :node 82 :clause 58)
(obligation 3 :kind missing_return :node 88)

(assumption 1 :kind boundary :node 13 :decl 23)
(assumption 2 :kind boundary :node 31 :decl 88)
(assumption 3 :kind type_fact :node 82)
(assumption 4 :kind back_edge :node 82)
