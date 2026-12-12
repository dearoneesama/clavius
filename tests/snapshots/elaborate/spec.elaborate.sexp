(FunDecl sign$1 [(VarDecl n$2 int)] int)
(FunDecl $ok$sign$1 [] bool)
(FunDecl clamp$4 [(VarDecl n$5 int)] int)
(FunDecl $ok$clamp$4 [] bool)
(FunDecl pred$10 [(VarDecl n$11 int)] int)
(FunDecl $ok$pred$10 [] bool)
(FunDecl pred_abs$13 [(VarDecl n$14 int)] int)
(FunDecl $ok$pred_abs$13 [] bool)
(FunDecl pred_nat$16 [(VarDecl n$17 int)] int)
(FunDecl $ok$pred_nat$16 [] bool)
(FunDecl ten$19 [] int)
(FunDecl $ok$ten$19 [] bool)
(Axiom
  (BinOp =>
    (App $ok$sign$1 [])
    (Forall
      [(VarDecl n$2 int)]
      [(Trigger [(App sign$1 [(Var n$2)])])]
      (BinOp == (App sign$1 [(Var n$2)]) (Ite (BinOp > (Var n$2) (Int 0)) (Int 1) (Int 0))))))
(Axiom
  (BinOp =>
    (App $ok$clamp$4 [])
    (Forall
      [(VarDecl n$5 int)]
      [(Trigger [(App clamp$4 [(Var n$5)])])]
      (BinOp ==
        (App clamp$4 [(Var n$5)])
        (Let lo$7
          (Int 0)
          (Ite
            (BinOp < (Var n$5) (Var lo$7))
            (Var lo$7)
            (Ite
              (BinOp > (Var n$5) (Int 10))
              (Let hi$8 (Int 10) (Var hi$8))
              (Let m$9 (Var n$5) (Var m$9)))))))))
(Axiom
  (BinOp =>
    (App $ok$pred$10 [])
    (Forall
      [(VarDecl n$11 int)]
      [(Trigger [(App pred$10 [(Var n$11)])])]
      (BinOp =>
        (BinOp <= (Int 0) (Var n$11))
        (BinOp == (App pred$10 [(Var n$11)]) (BinOp - (Var n$11) (Int 1)))))))
(Axiom
  (BinOp =>
    (App $ok$pred_abs$13 [])
    (Forall
      [(VarDecl n$14 int)]
      [(Trigger [(App pred_abs$13 [(Var n$14)])])]
      (BinOp ==
        (App pred_abs$13 [(Var n$14)])
        (Ite
          (BinOp < (Var n$14) (Int 0))
          (App pred$10 [(BinOp - (Int 0) (Var n$14))])
          (App pred$10 [(Var n$14)]))))))
(Axiom
  (BinOp =>
    (App $ok$pred_nat$16 [])
    (Forall
      [(VarDecl n$17 int)]
      [(Trigger [(App pred_nat$16 [(Var n$17)])])]
      (BinOp =>
        (BinOp <= (Int 0) (Var n$17))
        (BinOp == (App pred_nat$16 [(Var n$17)]) (App pred$10 [(Var n$17)]))))))
(Axiom (BinOp => (App $ok$ten$19 []) (BinOp == (App ten$19 []) (Int 10))))

(Unit sign$1 linear
  [(VarDecl n$2 int)]
  [(Assume 1 (App $ok$clamp$4 []))
   (Assume 2 (App $ok$pred$10 []))
   (Assume 3 (App $ok$pred_abs$13 []))
   (Assume 4 (App $ok$pred_nat$16 []))
   (Assume 5 (App $ok$ten$19 []))
   (Block body [(Branch (BinOp > (Var n$2) (Int 0)) [(Exit body)] [(Exit body)])])])
(Unit clamp$4 linear
  [(VarDecl n$5 int) (VarDecl lo$7 int) (VarDecl hi$8 int) (VarDecl m$9 int)]
  [(Assume 6 (App $ok$sign$1 []))
   (Assume 7 (App $ok$pred$10 []))
   (Assume 8 (App $ok$pred_abs$13 []))
   (Assume 9 (App $ok$pred_nat$16 []))
   (Assume 10 (App $ok$ten$19 []))
   (Block body
     [(Assign lo$7 (Int 0))
      (Branch
        (BinOp < (Var n$5) (Var lo$7))
        [(Exit body)]
        [(Branch
           (BinOp > (Var n$5) (Int 10))
           [(Assign hi$8 (Int 10)) (Exit body)]
           [(Assign m$9 (Var n$5)) (Exit body)])])])])
(Unit pred$10 linear
  [(VarDecl n$11 int)]
  [(Assume 11 (App $ok$sign$1 []))
   (Assume 12 (App $ok$clamp$4 []))
   (Assume 13 (App $ok$pred_abs$13 []))
   (Assume 14 (App $ok$pred_nat$16 []))
   (Assume 15 (App $ok$ten$19 []))
   (Assume 16 (BinOp <= (Int 0) (Var n$11)))
   (Block body [(Exit body)])])
(Unit pred_abs$13 linear
  [(VarDecl n$14 int)]
  [(Assume 17 (App $ok$sign$1 []))
   (Assume 18 (App $ok$clamp$4 []))
   (Assume 19 (App $ok$pred$10 []))
   (Assume 20 (App $ok$pred_nat$16 []))
   (Assume 21 (App $ok$ten$19 []))
   (Block body
     [(Branch
        (BinOp < (Var n$14) (Int 0))
        [(Check 1 (BinOp <= (Int 0) (BinOp - (Int 0) (Var n$14)))) (Exit body)]
        [])
      (Check 2 (BinOp <= (Int 0) (Var n$14)))
      (Exit body)])])
(Unit pred_nat$16 linear
  [(VarDecl n$17 int)]
  [(Assume 22 (App $ok$sign$1 []))
   (Assume 23 (App $ok$clamp$4 []))
   (Assume 24 (App $ok$pred$10 []))
   (Assume 25 (App $ok$pred_abs$13 []))
   (Assume 26 (App $ok$ten$19 []))
   (Assume 27 (BinOp <= (Int 0) (Var n$17)))
   (Block body [(Exit body)])])
(Unit ten$19 linear
  []
  [(Assume 28 (App $ok$sign$1 []))
   (Assume 29 (App $ok$clamp$4 []))
   (Assume 30 (App $ok$pred$10 []))
   (Assume 31 (App $ok$pred_abs$13 []))
   (Assume 32 (App $ok$pred_nat$16 []))
   (Block body [(Exit body)])])
(Unit nonneg$21 linear
  [(VarDecl k$22 int)]
  [(Assume 33 (App $ok$sign$1 []))
   (Assume 34 (App $ok$clamp$4 []))
   (Assume 35 (App $ok$pred$10 []))
   (Assume 36 (App $ok$pred_abs$13 []))
   (Assume 37 (App $ok$pred_nat$16 []))
   (Assume 38 (App $ok$ten$19 []))
   (Assume 39
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var k$22))
       (BinOp <= (Var k$22) (Int 9007199254740992))))
   (Block body [(Check 3 (BinOp >= (App sign$1 [(Var k$22)]) (Int 0)))])])
(Unit main$1 linear
  [(VarDecl g$23 int)]
  [(Assume 40 (App $ok$sign$1 []))
   (Assume 41 (App $ok$clamp$4 []))
   (Assume 42 (App $ok$pred$10 []))
   (Assume 43 (App $ok$pred_abs$13 []))
   (Assume 44 (App $ok$pred_nat$16 []))
   (Assume 45 (App $ok$ten$19 []))
   (Assign g$23 (Int 2))
   (Check 4 (BinOp == (App ten$19 []) (Int 10)))
   (Check 5
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var g$23))
       (BinOp <= (Var g$23) (Int 9007199254740992))))
   (Assume 46 (BinOp >= (App sign$1 [(Var g$23)]) (Int 0)))])

(obligation 1 :kind nat :node 84)
(obligation 2 :kind nat :node 91)
(obligation 3 :kind post :node 131 :clause 127)
(obligation 4 :kind assert :node 142)
(obligation 5 :kind range :node 144)

(assumption 1 :kind definition :node 20)
(assumption 2 :kind definition :node 20)
(assumption 3 :kind definition :node 20)
(assumption 4 :kind definition :node 20)
(assumption 5 :kind definition :node 20)
(assumption 6 :kind definition :node 57)
(assumption 7 :kind definition :node 57)
(assumption 8 :kind definition :node 57)
(assumption 9 :kind definition :node 57)
(assumption 10 :kind definition :node 57)
(assumption 11 :kind definition :node 71)
(assumption 12 :kind definition :node 71)
(assumption 13 :kind definition :node 71)
(assumption 14 :kind definition :node 71)
(assumption 15 :kind definition :node 71)
(assumption 16 :kind type_fact :node 65)
(assumption 17 :kind definition :node 95)
(assumption 18 :kind definition :node 95)
(assumption 19 :kind definition :node 95)
(assumption 20 :kind definition :node 95)
(assumption 21 :kind definition :node 95)
(assumption 22 :kind definition :node 108)
(assumption 23 :kind definition :node 108)
(assumption 24 :kind definition :node 108)
(assumption 25 :kind definition :node 108)
(assumption 26 :kind definition :node 108)
(assumption 27 :kind type_fact :node 102)
(assumption 28 :kind definition :node 117)
(assumption 29 :kind definition :node 117)
(assumption 30 :kind definition :node 117)
(assumption 31 :kind definition :node 117)
(assumption 32 :kind definition :node 117)
(assumption 33 :kind definition :node 131)
(assumption 34 :kind definition :node 131)
(assumption 35 :kind definition :node 131)
(assumption 36 :kind definition :node 131)
(assumption 37 :kind definition :node 131)
(assumption 38 :kind definition :node 131)
(assumption 39 :kind precondition :node 129)
(assumption 40 :kind definition :node 147)
(assumption 41 :kind definition :node 147)
(assumption 42 :kind definition :node 147)
(assumption 43 :kind definition :node 147)
(assumption 44 :kind definition :node 147)
(assumption 45 :kind definition :node 147)
(assumption 46 :kind callee_post :node 145)
