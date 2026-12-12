(SortDecl Seq$int)
(FunDecl Seq$int.len [(VarDecl x1 Seq$int)] int)
(FunDecl Seq$int.at [(VarDecl x1 Seq$int) (VarDecl x2 int)] int)
(FunDecl Seq$int.empty [] Seq$int)
(FunDecl Seq$int.push [(VarDecl x1 Seq$int) (VarDecl x2 int)] Seq$int)
(FunDecl Seq$int.update [(VarDecl x1 Seq$int) (VarDecl x2 int) (VarDecl x3 int)] Seq$int)
(FunDecl Seq$int.sub [(VarDecl x1 Seq$int) (VarDecl x2 int) (VarDecl x3 int)] Seq$int)
(FunDecl Seq$int.concat [(VarDecl x1 Seq$int) (VarDecl x2 Seq$int)] Seq$int)
(FunDecl Seq$int.count [(VarDecl x1 Seq$int) (VarDecl x2 int)] int)
(FunDecl Seq$int.perm [(VarDecl x1 Seq$int) (VarDecl x2 Seq$int)] bool)
(FunDecl Seq$int.equal [(VarDecl x1 Seq$int) (VarDecl x2 Seq$int)] bool)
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
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int)]
    [(Trigger [(App Seq$int.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$int.len [(App Seq$int.concat [(Var a) (Var b)])])
      (BinOp + (App Seq$int.len [(Var a)]) (App Seq$int.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int) (VarDecl k int)]
    [(Trigger [(App Seq$int.at [(App Seq$int.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <= (Var k) (BinOp + (App Seq$int.len [(Var a)]) (App Seq$int.len [(Var b)])))
      (BinOp ==
        (App Seq$int.at [(App Seq$int.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$int.len [(Var a)]))
          (App Seq$int.at [(Var a) (Var k)])
          (App Seq$int.at [(Var b) (BinOp - (Var k) (App Seq$int.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int)]
    [(Trigger [(App Seq$int.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$int.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp == (App Seq$int.len [(Var a)]) (App Seq$int.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$int.at [(Var a) (Var k)])])
           (Trigger [(App Seq$int.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var a)])))
            (BinOp == (App Seq$int.at [(Var a) (Var k)]) (App Seq$int.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int)]
    [(Trigger [(App Seq$int.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$int.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x int)]
    [(Trigger [(App Seq$int.count [(App Seq$int.empty []) (Var x)])])]
    (BinOp == (App Seq$int.count [(App Seq$int.empty []) (Var x)]) (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl v int) (VarDecl x int)]
    [(Trigger [(App Seq$int.count [(App Seq$int.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$int.count [(App Seq$int.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$int.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl i int) (VarDecl v int) (VarDecl x int)]
    [(Trigger [(App Seq$int.count [(App Seq$int.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$int.len [(Var s)])))
      (BinOp ==
        (App Seq$int.count [(App Seq$int.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$int.count [(Var s) (Var x)])
            (Ite (BinOp == (App Seq$int.at [(Var s) (Var i)]) (Var x)) (Int 1) (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int) (VarDecl x int)]
    [(Trigger [(App Seq$int.count [(App Seq$int.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$int.count [(App Seq$int.concat [(Var a) (Var b)]) (Var x)])
      (BinOp + (App Seq$int.count [(Var a) (Var x)]) (App Seq$int.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl x int)]
    [(Trigger [(App Seq$int.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$int.count [(Var s) (Var x)]))
      (BinOp <= (App Seq$int.count [(Var s) (Var x)]) (App Seq$int.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$int) (VarDecl x int)]
    [(Trigger [(App Seq$int.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$int.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$int.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$int.len [(Var s)])))
          (BinOp == (App Seq$int.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$int) (VarDecl b Seq$int)]
    [(Trigger [(App Seq$int.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$int.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x int)]
        [(Trigger [(App Seq$int.count [(Var a) (Var x)])])
         (Trigger [(App Seq$int.count [(Var b) (Var x)])])]
        (BinOp == (App Seq$int.count [(Var a) (Var x)]) (App Seq$int.count [(Var b) (Var x)]))))))
(RecordDecl elaborate.seqs.Bag$ elaborate.seqs.Bag$mk [(VarDecl elaborate.seqs.Bag$.items Seq$int)])
(SortDecl Seq$bool)
(FunDecl Seq$bool.len [(VarDecl x1 Seq$bool)] int)
(FunDecl Seq$bool.at [(VarDecl x1 Seq$bool) (VarDecl x2 int)] bool)
(FunDecl Seq$bool.empty [] Seq$bool)
(FunDecl Seq$bool.push [(VarDecl x1 Seq$bool) (VarDecl x2 bool)] Seq$bool)
(FunDecl Seq$bool.update [(VarDecl x1 Seq$bool) (VarDecl x2 int) (VarDecl x3 bool)] Seq$bool)
(FunDecl Seq$bool.sub [(VarDecl x1 Seq$bool) (VarDecl x2 int) (VarDecl x3 int)] Seq$bool)
(FunDecl Seq$bool.concat [(VarDecl x1 Seq$bool) (VarDecl x2 Seq$bool)] Seq$bool)
(FunDecl Seq$bool.count [(VarDecl x1 Seq$bool) (VarDecl x2 bool)] int)
(FunDecl Seq$bool.perm [(VarDecl x1 Seq$bool) (VarDecl x2 Seq$bool)] bool)
(FunDecl Seq$bool.equal [(VarDecl x1 Seq$bool) (VarDecl x2 Seq$bool)] bool)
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
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool)]
    [(Trigger [(App Seq$bool.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$bool.len [(App Seq$bool.concat [(Var a) (Var b)])])
      (BinOp + (App Seq$bool.len [(Var a)]) (App Seq$bool.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool) (VarDecl k int)]
    [(Trigger [(App Seq$bool.at [(App Seq$bool.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <= (Var k) (BinOp + (App Seq$bool.len [(Var a)]) (App Seq$bool.len [(Var b)])))
      (BinOp ==
        (App Seq$bool.at [(App Seq$bool.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$bool.len [(Var a)]))
          (App Seq$bool.at [(Var a) (Var k)])
          (App Seq$bool.at [(Var b) (BinOp - (Var k) (App Seq$bool.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool)]
    [(Trigger [(App Seq$bool.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$bool.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp == (App Seq$bool.len [(Var a)]) (App Seq$bool.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$bool.at [(Var a) (Var k)])])
           (Trigger [(App Seq$bool.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$bool.len [(Var a)])))
            (BinOp == (App Seq$bool.at [(Var a) (Var k)]) (App Seq$bool.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool)]
    [(Trigger [(App Seq$bool.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$bool.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(App Seq$bool.empty []) (Var x)])])]
    (BinOp == (App Seq$bool.count [(App Seq$bool.empty []) (Var x)]) (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl v bool) (VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(App Seq$bool.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$bool.count [(App Seq$bool.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$bool.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl i int) (VarDecl v bool) (VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(App Seq$bool.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$bool.len [(Var s)])))
      (BinOp ==
        (App Seq$bool.count [(App Seq$bool.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$bool.count [(Var s) (Var x)])
            (Ite (BinOp == (App Seq$bool.at [(Var s) (Var i)]) (Var x)) (Int 1) (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool) (VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(App Seq$bool.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$bool.count [(App Seq$bool.concat [(Var a) (Var b)]) (Var x)])
      (BinOp + (App Seq$bool.count [(Var a) (Var x)]) (App Seq$bool.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$bool.count [(Var s) (Var x)]))
      (BinOp <= (App Seq$bool.count [(Var s) (Var x)]) (App Seq$bool.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$bool) (VarDecl x bool)]
    [(Trigger [(App Seq$bool.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$bool.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$bool.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$bool.len [(Var s)])))
          (BinOp == (App Seq$bool.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$bool) (VarDecl b Seq$bool)]
    [(Trigger [(App Seq$bool.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$bool.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x bool)]
        [(Trigger [(App Seq$bool.count [(Var a) (Var x)])])
         (Trigger [(App Seq$bool.count [(Var b) (Var x)])])]
        (BinOp == (App Seq$bool.count [(Var a) (Var x)]) (App Seq$bool.count [(Var b) (Var x)]))))))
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
(Unit specs$8 linear
  [(VarDecl a$9 Seq$int) (VarDecl b$10 Seq$int) (VarDecl i$11 int)]
  [(Assume 6 (App Seq$int53$wf [(Var a$9)]))
   (Assume 7 (App Seq$int53$wf [(Var b$10)]))
   (Assume 8
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var i$11))
       (BinOp <= (Var i$11) (Int 9007199254740992))))
   (Block body
     [(Check 9
        (BinOp ==
          (App Seq$int.equal [(Var a$9) (App Seq$int.concat [(Var b$10) (App Seq$int.empty [])])])
          (App Seq$int.perm [(Var a$9) (Var b$10)])))
      (Check 10
        (BinOp >= (App Seq$int.count [(App Seq$int.push [(Var a$9) (Int 1)]) (Int 1)]) (Int 1)))
      (Check 11
        (Not
          (App Seq$int.equal
            [(App Seq$int.update [(Var a$9) (Var i$11) (Int 2)])
             (App Seq$int.sub [(Var b$10) (Int 1) (Var i$11)])])))
      (Check 12
        (BinOp ==
          (App Seq$int.at [(Var a$9) (App Seq$int.len [(Var a$9)])])
          (App Seq$int.at
            [(App Seq$int.sub [(Var b$10) (Int 1) (BinOp - (App Seq$int.len [(Var b$10)]) (Int 1))])
             (App Seq$int.len
               [(App Seq$int.sub
                  [(Var b$10) (Int 1) (BinOp - (App Seq$int.len [(Var b$10)]) (Int 1))])])])))])])
(Unit sized$12 linear
  [(VarDecl t$13 Seq$int) (VarDecl b$14 elaborate.seqs.Bag$)]
  [(Assume 9 (App Seq$Nat$gwf [(Var t$13)]))
   (Assume 10 (App elaborate.seqs.Bag$gwf [(Var b$14)]))
   (Block body [(Check 13 (BinOp >= (App Seq$int.len [(Var t$13)]) (Int 0)))])])

(obligation 1 :kind index :node 28)
(obligation 2 :kind range :node 30)
(obligation 3 :kind index :node 25)
(obligation 4 :kind range :node 36)
(obligation 5 :kind index :node 40)
(obligation 6 :kind index :node 45)
(obligation 7 :kind range :node 73)
(obligation 8 :kind missing_return :node 76)
(obligation 9 :kind post :node 154 :clause 102)
(obligation 10 :kind post :node 154 :clause 116)
(obligation 11 :kind post :node 154 :clause 132)
(obligation 12 :kind post :node 154 :clause 148)
(obligation 13 :kind post :node 170 :clause 165)

(assumption 1 :kind boundary :node 21 :decl 49)
(assumption 2 :kind trusted :node 22 :decl 49)
(assumption 3 :kind trusted :node 19 :decl 49)
(assumption 4 :kind length_bound :node 37)
(assumption 5 :kind boundary :node 56 :decl 76)
(assumption 6 :kind boundary :node 150 :decl 154)
(assumption 7 :kind boundary :node 151 :decl 154)
(assumption 8 :kind trusted :node 152 :decl 154)
(assumption 9 :kind precondition :node 167)
(assumption 10 :kind precondition :node 168)
