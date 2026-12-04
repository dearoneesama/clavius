(SortDecl Seq$int)
(FunDecl Seq$int.len [(VarDecl x1 Seq$int)] int)
(FunDecl Seq$int.at [(VarDecl x1 Seq$int) (VarDecl x2 int)] int)
(FunDecl Seq$int.empty [] Seq$int)
(FunDecl Seq$int.push [(VarDecl x1 Seq$int) (VarDecl x2 int)] Seq$int)
(FunDecl Seq$int.update [(VarDecl x1 Seq$int) (VarDecl x2 int) (VarDecl x3 int)] Seq$int)
(FunDecl Seq$int.sub [(VarDecl x1 Seq$int) (VarDecl x2 int) (VarDecl x3 int)] Seq$int)
(Axiom
  (Forall
    [(VarDecl s Seq$int)]
    [(Trigger [(App Seq$int.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$int.len [(Var s)]))))
(Axiom (BinOp == (App Seq$int.len [(App Seq$int.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl v int)]
    [(Trigger [(App Seq$int.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$int.len [(App Seq$int.push [(Var s) (Var v)])])
      (BinOp + (App Seq$int.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl v int) (VarDecl i int)]
    [(Trigger [(App Seq$int.at [(App Seq$int.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$int.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$int.at [(App Seq$int.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$int.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$int.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl i int) (VarDecl v int)]
    [(Trigger [(App Seq$int.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$int.len [(App Seq$int.update [(Var s) (Var i) (Var v)])])
      (App Seq$int.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl i int) (VarDecl v int) (VarDecl j int)]
    [(Trigger [(App Seq$int.at [(App Seq$int.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$int.len [(Var s)])))
      (BinOp ==
        (App Seq$int.at [(App Seq$int.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite (BinOp == (Var j) (Var i)) (Var v) (App Seq$int.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$int.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$int.len [(Var s)]))))
      (BinOp ==
        (App Seq$int.len [(App Seq$int.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger [(App Seq$int.at [(App Seq$int.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$int.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$int.at [(App Seq$int.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$int.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(RecordDecl elaborate.seqs.Bag$ elaborate.seqs.Bag$mk [(VarDecl elaborate.seqs.Bag$.items Seq$int)])
(SortDecl Seq$bool)
(FunDecl Seq$bool.len [(VarDecl x1 Seq$bool)] int)
(FunDecl Seq$bool.at [(VarDecl x1 Seq$bool) (VarDecl x2 int)] bool)
(FunDecl Seq$bool.empty [] Seq$bool)
(FunDecl Seq$bool.push [(VarDecl x1 Seq$bool) (VarDecl x2 bool)] Seq$bool)
(FunDecl Seq$bool.update [(VarDecl x1 Seq$bool) (VarDecl x2 int) (VarDecl x3 bool)] Seq$bool)
(FunDecl Seq$bool.sub [(VarDecl x1 Seq$bool) (VarDecl x2 int) (VarDecl x3 int)] Seq$bool)
(Axiom
  (Forall
    [(VarDecl s Seq$bool)]
    [(Trigger [(App Seq$bool.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$bool.len [(Var s)]))))
(Axiom (BinOp == (App Seq$bool.len [(App Seq$bool.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl v bool)]
    [(Trigger [(App Seq$bool.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$bool.len [(App Seq$bool.push [(Var s) (Var v)])])
      (BinOp + (App Seq$bool.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl v bool) (VarDecl i int)]
    [(Trigger [(App Seq$bool.at [(App Seq$bool.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$bool.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$bool.at [(App Seq$bool.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$bool.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$bool.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl i int) (VarDecl v bool)]
    [(Trigger [(App Seq$bool.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$bool.len [(App Seq$bool.update [(Var s) (Var i) (Var v)])])
      (App Seq$bool.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl i int) (VarDecl v bool) (VarDecl j int)]
    [(Trigger [(App Seq$bool.at [(App Seq$bool.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$bool.len [(Var s)])))
      (BinOp ==
        (App Seq$bool.at [(App Seq$bool.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite (BinOp == (Var j) (Var i)) (Var v) (App Seq$bool.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$bool.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$bool.len [(Var s)]))))
      (BinOp ==
        (App Seq$bool.len [(App Seq$bool.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger [(App Seq$bool.at [(App Seq$bool.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$bool.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$bool.at [(App Seq$bool.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$bool.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(FunDecl Seq$int53$wf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$int53$wf [(Var v)])])]
    (BinOp ==
      (App Seq$int53$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$int.len [(Var v)]) (Int 9007199254740991))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
            (BinOp and
              (BinOp <= (Int -9007199254740992) (App Seq$int.at [(Var v) (Var k)]))
              (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 9007199254740992)))))))))
(FunDecl Seq$int53$gwf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$int53$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$int53$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
          (BinOp and
            (BinOp <= (Int -9007199254740992) (App Seq$int.at [(Var v) (Var k)]))
            (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 9007199254740992))))))))
(FunDecl elaborate.seqs.Bag$wf [(VarDecl v elaborate.seqs.Bag$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.seqs.Bag$)]
    [(Trigger [(App elaborate.seqs.Bag$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.seqs.Bag$wf [(Var v)])
      (App Seq$int53$wf [(Field elaborate.seqs.Bag$.items (Var v))]))))
(FunDecl elaborate.seqs.Bag$gwf [(VarDecl v elaborate.seqs.Bag$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.seqs.Bag$)]
    [(Trigger [(App elaborate.seqs.Bag$gwf [(Var v)])])]
    (BinOp ==
      (App elaborate.seqs.Bag$gwf [(Var v)])
      (App Seq$int53$gwf [(Field elaborate.seqs.Bag$.items (Var v))]))))
(FunDecl Seq$Nat$wf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$Nat$wf [(Var v)])])]
    (BinOp ==
      (App Seq$Nat$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$int.len [(Var v)]) (Int 9007199254740991))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
            (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)]))))))))
(FunDecl Seq$Nat$gwf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$Nat$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$Nat$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
          (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)])))))))
(FunDecl Seq$boolean$wf [(VarDecl v Seq$bool)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$bool)]
    [(Trigger [(App Seq$boolean$wf [(Var v)])])]
    (BinOp ==
      (App Seq$boolean$wf [(Var v)])
      (BinOp <= (App Seq$bool.len [(Var v)]) (Int 9007199254740991)))))

(Unit step$1 linear
  [(VarDecl t$2 Seq$int) (VarDecl i$3 int) (VarDecl $t1 Seq$int)]
  [(Assume 1 (App Seq$int53$wf [(Var t$2)]))
   (Assume 2
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var i$3))
       (BinOp <= (Var i$3) (Int 9007199254740992))))
   (Assign $t1 (Var t$2))
   (Assume 3
     (BinOp and (BinOp <= (Int 1) (Var i$3)) (BinOp <= (Var i$3) (App Seq$int.len [(Var t$2)]))))
   (Block body
     [(Check 1
        (BinOp and (BinOp <= (Int 1) (Var i$3)) (BinOp <= (Var i$3) (App Seq$int.len [(Var t$2)]))))
      (Check 2
        (BinOp and
          (BinOp <=
            (Int -9007199254740992)
            (BinOp + (App Seq$int.at [(Var t$2) (Var i$3)]) (Int 1)))
          (BinOp <=
            (BinOp + (App Seq$int.at [(Var t$2) (Var i$3)]) (Int 1))
            (Int 9007199254740992))))
      (Check 3
        (BinOp and (BinOp <= (Int 1) (Var i$3)) (BinOp <= (Var i$3) (App Seq$int.len [(Var t$2)]))))
      (Assign t$2
        (App Seq$int.update
          [(Var t$2) (Var i$3) (BinOp + (App Seq$int.at [(Var t$2) (Var i$3)]) (Int 1))]))
      (Check 4
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp + (App Seq$int.len [(Var t$2)]) (Int 1)))
          (BinOp <= (BinOp + (App Seq$int.len [(Var t$2)]) (Int 1)) (Int 9007199254740992))))
      (Check 5
        (BinOp and (BinOp <= (Int 1) (Int 1)) (BinOp <= (Int 1) (App Seq$int.len [(Var t$2)]))))
      (Assume 4
        (BinOp <=
          (App Seq$int.len [(App Seq$int.push [(Var t$2) (App Seq$int.at [(Var t$2) (Int 1)])])])
          (Int 9007199254740991)))
      (Assign t$2 (App Seq$int.push [(Var t$2) (App Seq$int.at [(Var t$2) (Int 1)])]))
      (Check 6
        (BinOp and
          (BinOp <= (Int 1) (App Seq$int.len [(Var t$2)]))
          (BinOp <= (App Seq$int.len [(Var t$2)]) (App Seq$int.len [(Var t$2)]))))
      (Assign t$2
        (App Seq$int.sub [(Var t$2) (Int 1) (BinOp - (App Seq$int.len [(Var t$2)]) (Int 1))]))])])
(Unit count$4 linear
  [(VarDecl b$5 elaborate.seqs.Bag$) (VarDecl result$6 int) (VarDecl flags$7 Seq$bool)]
  [(Assume 5 (App elaborate.seqs.Bag$wf [(Var b$5)]))
   (Block body
     [(Assign flags$7
        (App Seq$bool.push
          [(App Seq$bool.push [(App Seq$bool.empty []) (Bool true)]) (Bool false)]))
      (Check 7
        (BinOp and
          (BinOp <=
            (Int -9007199254740992)
            (BinOp +
              (App Seq$int.len [(Field elaborate.seqs.Bag$.items (Var b$5))])
              (App Seq$bool.len [(Var flags$7)])))
          (BinOp <=
            (BinOp +
              (App Seq$int.len [(Field elaborate.seqs.Bag$.items (Var b$5))])
              (App Seq$bool.len [(Var flags$7)]))
            (Int 9007199254740992))))
      (Assign result$6
        (BinOp +
          (App Seq$int.len [(Field elaborate.seqs.Bag$.items (Var b$5))])
          (App Seq$bool.len [(Var flags$7)])))
      (Exit body)
      (Check 8 (Bool false))])])
(Unit sized$8 linear
  [(VarDecl t$9 Seq$int) (VarDecl b$10 elaborate.seqs.Bag$)]
  [(Assume 6 (App Seq$Nat$gwf [(Var t$9)]))
   (Assume 7 (App elaborate.seqs.Bag$gwf [(Var b$10)]))
   (Block body [(Check 9 (BinOp >= (App Seq$int.len [(Var t$9)]) (Int 0)))])])

(obligation 1 :kind index :node 28)
(obligation 2 :kind range :node 30)
(obligation 3 :kind index :node 25)
(obligation 4 :kind range :node 36)
(obligation 5 :kind index :node 40)
(obligation 6 :kind index :node 45)
(obligation 7 :kind range :node 73)
(obligation 8 :kind missing_return :node 76)
(obligation 9 :kind post :node 92 :clause 87)

(assumption 1 :kind boundary :node 21 :decl 49)
(assumption 2 :kind trusted :node 22 :decl 49)
(assumption 3 :kind trusted :node 19 :decl 49)
(assumption 4 :kind type_fact :node 37)
(assumption 5 :kind boundary :node 56 :decl 76)
(assumption 6 :kind precondition :node 89)
(assumption 7 :kind precondition :node 90)
