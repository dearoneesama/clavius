(RecordDecl elaborate.structs.Flag$ elaborate.structs.Flag$mk
  [(VarDecl elaborate.structs.Flag$.on bool)])
(RecordDecl elaborate.structs.P$ elaborate.structs.P$mk
  [(VarDecl elaborate.structs.P$.x int)
   (VarDecl elaborate.structs.P$.flag elaborate.structs.Flag$)])
(RecordDecl elaborate.structs.Box$ elaborate.structs.Box$mk
  [(VarDecl elaborate.structs.Box$.p elaborate.structs.P$)])
(FunDecl elaborate.structs.P$wf [(VarDecl v elaborate.structs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.structs.P$)]
    [(Trigger [(App elaborate.structs.P$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.structs.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.structs.P$.x (Var v)))
        (BinOp <= (Field elaborate.structs.P$.x (Var v)) (Int 9007199254740992))))))
(FunDecl elaborate.structs.Box$wf [(VarDecl v elaborate.structs.Box$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.structs.Box$)]
    [(Trigger [(App elaborate.structs.Box$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.structs.Box$wf [(Var v)])
      (App elaborate.structs.P$wf [(Field elaborate.structs.Box$.p (Var v))]))))
(FunDecl shifted$13 [(VarDecl n$14 int)] elaborate.structs.P$)
(FunDecl $ok$shifted$13 [] bool)
(Axiom
  (BinOp =>
    (App $ok$shifted$13 [])
    (Forall
      [(VarDecl n$14 int)]
      [(Trigger [(App shifted$13 [(Var n$14)])])]
      (BinOp =>
        (BinOp and
          (BinOp <= (Int -9007199254740992) (Var n$14))
          (BinOp <= (Var n$14) (Int 9007199254740992)))
        (BinOp ==
          (App shifted$13 [(Var n$14)])
          (App elaborate.structs.P$mk
            [(BinOp + (Var n$14) (Int 1)) (App elaborate.structs.Flag$mk [(Bool true)])]))))))
(Axiom
  (BinOp =>
    (App $ok$shifted$13 [])
    (Forall
      [(VarDecl n$14 int)]
      [(Trigger [(App shifted$13 [(Var n$14)])])]
      (App elaborate.structs.P$wf [(App shifted$13 [(Var n$14)])]))))

(Unit step$1 linear
  [(VarDecl p$2 elaborate.structs.P$)
   (VarDecl f$3 elaborate.structs.Flag$)
   (VarDecl $t1 elaborate.structs.P$)]
  [(Assume 1 (App $ok$shifted$13 []))
   (Assume 2 (App elaborate.structs.P$wf [(Var p$2)]))
   (Assume 3 (Bool true))
   (Assign $t1 (Var p$2))
   (Assume 4 (BinOp < (Field elaborate.structs.P$.x (Var p$2)) (Int 10)))
   (Block body
     [(Check 1
        (BinOp and
          (BinOp <=
            (Int -9007199254740992)
            (BinOp + (Field elaborate.structs.P$.x (Var p$2)) (Int 1)))
          (BinOp <=
            (BinOp + (Field elaborate.structs.P$.x (Var p$2)) (Int 1))
            (Int 9007199254740992))))
      (Assign p$2
        (With elaborate.structs.P$.x
          (Var p$2)
          (BinOp + (Field elaborate.structs.P$.x (Var p$2)) (Int 1))))
      (Assign p$2
        (With elaborate.structs.P$.flag
          (Var p$2)
          (With elaborate.structs.Flag$.on
            (Field elaborate.structs.P$.flag (Var p$2))
            (Field elaborate.structs.Flag$.on (Var f$3)))))
      (Check 2
        (BinOp and
          (BinOp ==
            (Field elaborate.structs.P$.x (Var p$2))
            (BinOp + (Field elaborate.structs.P$.x (Var $t1)) (Int 1)))
          (BinOp ==
            (Field elaborate.structs.Flag$.on (Field elaborate.structs.P$.flag (Var p$2)))
            (Field elaborate.structs.Flag$.on (Var f$3)))))])])
(Unit use$4 linear
  [(VarDecl result$5 int)
   (VarDecl q$6 elaborate.structs.P$)
   (VarDecl f$7 elaborate.structs.Flag$)
   (VarDecl $t1 elaborate.structs.P$)]
  [(Assume 5 (App $ok$shifted$13 []))
   (Block body
     [(Assign q$6
        (App elaborate.structs.P$mk [(Int 1) (App elaborate.structs.Flag$mk [(Bool true)])]))
      (Assign f$7 (App elaborate.structs.Flag$mk [(Bool false)]))
      (Check 3 (BinOp < (Field elaborate.structs.P$.x (Var q$6)) (Int 10)))
      (Havoc $t1)
      (Assume 6 (App elaborate.structs.P$wf [(Var $t1)]))
      (Assume 7
        (BinOp and
          (BinOp ==
            (Field elaborate.structs.P$.x (Var $t1))
            (BinOp + (Field elaborate.structs.P$.x (Var q$6)) (Int 1)))
          (BinOp ==
            (Field elaborate.structs.Flag$.on (Field elaborate.structs.P$.flag (Var $t1)))
            (Field elaborate.structs.Flag$.on (Var f$7)))))
      (Assign q$6 (Var $t1))
      (Assign result$5 (Field elaborate.structs.P$.x (Var q$6)))
      (Exit body)
      (Check 4 (Bool false))])])
(Unit drain$10 linear
  [(VarDecl p$11 elaborate.structs.P$)
   (VarDecl $t1 elaborate.structs.P$)
   (VarDecl $t2 elaborate.structs.P$)
   (VarDecl copy$12 elaborate.structs.P$)
   (VarDecl $t3 int)
   (VarDecl $t4 int)]
  [(Assume 8 (App $ok$shifted$13 []))
   (Assume 9 (App elaborate.structs.P$wf [(Var p$11)]))
   (Assign $t1 (Var p$11))
   (Block body
     [(Havoc $t2)
      (Assume 10 (App elaborate.structs.P$wf [(Var $t2)]))
      (Assign copy$12 (Var $t2))
      (Block loop$1
        [(Havoc $t3)
         (Assign p$11 (With elaborate.structs.P$.x (Var p$11) (Var $t3)))
         (Assume 11
           (BinOp and
             (BinOp <= (Int -9007199254740992) (Var $t3))
             (BinOp <= (Var $t3) (Int 9007199254740992))))
         (Assign $t4 (Field elaborate.structs.P$.x (Var p$11)))
         (Branch
           (BinOp > (Field elaborate.structs.P$.x (Var p$11)) (Int 0))
           [(Check 5
              (BinOp and
                (BinOp <=
                  (Int -9007199254740992)
                  (BinOp - (Field elaborate.structs.P$.x (Var p$11)) (Int 1)))
                (BinOp <=
                  (BinOp - (Field elaborate.structs.P$.x (Var p$11)) (Int 1))
                  (Int 9007199254740992))))
            (Assign p$11
              (With elaborate.structs.P$.x
                (Var p$11)
                (BinOp - (Field elaborate.structs.P$.x (Var p$11)) (Int 1))))
            (Check 6
              (BinOp and
                (BinOp <= (Int 0) (Var $t4))
                (BinOp < (Field elaborate.structs.P$.x (Var p$11)) (Var $t4))))
            (Assume 12 (Bool false))]
           [])])
      (Assign p$11
        (With elaborate.structs.P$.flag
          (Var p$11)
          (App elaborate.structs.Flag$mk
            [(Field elaborate.structs.Flag$.on
               (Field elaborate.structs.P$.flag (Var copy$12)))])))])])
(Unit shifted$13 linear
  [(VarDecl n$14 int)]
  [(Assume 13
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var n$14))
       (BinOp <= (Var n$14) (Int 9007199254740992))))
   (Block body
     [(Check 7
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp + (Var n$14) (Int 1)))
          (BinOp <= (BinOp + (Var n$14) (Int 1)) (Int 9007199254740992))))
      (Exit body)])])
(Unit same$16 linear
  [(VarDecl p$17 elaborate.structs.P$)]
  [(Assume 14 (App $ok$shifted$13 []))
   (Assume 15 (App elaborate.structs.P$wf [(Var p$17)]))
   (Block body
     [(Check 8
        (BinOp ==
          (Field elaborate.structs.P$.x (Var p$17))
          (Field elaborate.structs.P$.x (Var p$17))))])])
(Unit prove$18 linear
  [(VarDecl n$19 int)]
  [(Assume 16 (App $ok$shifted$13 []))
   (Assume 17
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var n$19))
       (BinOp <= (Var n$19) (Int 9007199254740992))))
   (Block body
     [(Check 9
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp - (Var n$19) (Int 1)))
          (BinOp <= (BinOp - (Var n$19) (Int 1)) (Int 9007199254740992))))
      (Assume 18
        (BinOp ==
          (Field elaborate.structs.P$.x
            (App elaborate.structs.P$mk
              [(BinOp - (Var n$19) (Int 1)) (App elaborate.structs.Flag$mk [(Bool false)])]))
          (Field elaborate.structs.P$.x
            (App elaborate.structs.P$mk
              [(BinOp - (Var n$19) (Int 1)) (App elaborate.structs.Flag$mk [(Bool false)])]))))])])
(Unit x_of$20 linear
  [(VarDecl b$21 elaborate.structs.Box$) (VarDecl result$22 int)]
  [(Assume 19 (App $ok$shifted$13 []))
   (Assume 20 (App elaborate.structs.Box$wf [(Var b$21)]))
   (Block body
     [(Assign result$22 (Field elaborate.structs.P$.x (Field elaborate.structs.Box$.p (Var b$21))))
      (Exit body)
      (Check 10 (Bool false))])])

(obligation 1 :kind range :node 58)
(obligation 2 :kind post :node 70 :clause 47)
(obligation 3 :kind pre :node 100 :clause 25)
(obligation 4 :kind missing_return :node 106)
(obligation 5 :kind range :node 140)
(obligation 6 :kind decrease :node 143 :clause 127)
(obligation 7 :kind range :node 168)
(obligation 8 :kind post :node 195 :clause 191)
(obligation 9 :kind range :node 206)
(obligation 10 :kind missing_return :node 233)

(assumption 1 :kind definition :node 70)
(assumption 2 :kind boundary :node 49 :decl 70)
(assumption 3 :kind boundary :node 50 :decl 70)
(assumption 4 :kind trusted :node 25 :decl 70)
(assumption 5 :kind definition :node 106)
(assumption 6 :kind type_fact :node 100)
(assumption 7 :kind callee_post :node 100)
(assumption 8 :kind definition :node 157)
(assumption 9 :kind boundary :node 119 :decl 157)
(assumption 10 :kind boundary :node 121 :decl 113)
(assumption 11 :kind type_fact :node 143)
(assumption 12 :kind back_edge :node 143)
(assumption 13 :kind type_fact :node 164)
(assumption 14 :kind definition :node 195)
(assumption 15 :kind precondition :node 193)
(assumption 16 :kind definition :node 218)
(assumption 17 :kind trusted :node 201 :decl 218)
(assumption 18 :kind callee_post :node 215)
(assumption 19 :kind definition :node 233)
(assumption 20 :kind boundary :node 225 :decl 233)
