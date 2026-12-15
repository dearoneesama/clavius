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
(SortDecl Seq$Seq$int)
(FunDecl Seq$Seq$int.len [(VarDecl x1 Seq$Seq$int)] int)
(FunDecl Seq$Seq$int.at [(VarDecl x1 Seq$Seq$int) (VarDecl x2 int)] Seq$int)
(FunDecl Seq$Seq$int.empty [] Seq$Seq$int)
(FunDecl Seq$Seq$int.push [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$int)] Seq$Seq$int)
(FunDecl Seq$Seq$int.update
  [(VarDecl x1 Seq$Seq$int) (VarDecl x2 int) (VarDecl x3 Seq$int)]
  Seq$Seq$int)
(FunDecl Seq$Seq$int.sub [(VarDecl x1 Seq$Seq$int) (VarDecl x2 int) (VarDecl x3 int)] Seq$Seq$int)
(FunDecl Seq$Seq$int.concat [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$Seq$int)] Seq$Seq$int)
(FunDecl Seq$Seq$int.count [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$int)] int)
(FunDecl Seq$Seq$int.perm [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$Seq$int)] bool)
(FunDecl Seq$Seq$int.equal [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$int.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$Seq$int.len [(Var s)]))))
(Axiom (BinOp == (App Seq$Seq$int.len [(App Seq$Seq$int.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl v Seq$int)]
    [(Trigger [(App Seq$Seq$int.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$Seq$int.len [(App Seq$Seq$int.push [(Var s) (Var v)])])
      (BinOp + (App Seq$Seq$int.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl v Seq$int) (VarDecl i int)]
    [(Trigger [(App Seq$Seq$int.at [(App Seq$Seq$int.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$Seq$int.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$Seq$int.at [(App Seq$Seq$int.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$Seq$int.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$Seq$int.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl i int) (VarDecl v Seq$int)]
    [(Trigger [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$Seq$int.len [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)])])
      (App Seq$Seq$int.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl i int) (VarDecl v Seq$int) (VarDecl j int)]
    [(Trigger [(App Seq$Seq$int.at [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$Seq$int.len [(Var s)])))
      (BinOp ==
        (App Seq$Seq$int.at [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite (BinOp == (Var j) (Var i)) (Var v) (App Seq$Seq$int.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$Seq$int.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$Seq$int.len [(Var s)]))))
      (BinOp ==
        (App Seq$Seq$int.len [(App Seq$Seq$int.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger [(App Seq$Seq$int.at [(App Seq$Seq$int.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$Seq$int.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$Seq$int.at [(App Seq$Seq$int.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$Seq$int.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$int.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$int.len [(App Seq$Seq$int.concat [(Var a) (Var b)])])
      (BinOp + (App Seq$Seq$int.len [(Var a)]) (App Seq$Seq$int.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int) (VarDecl k int)]
    [(Trigger [(App Seq$Seq$int.at [(App Seq$Seq$int.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <= (Var k) (BinOp + (App Seq$Seq$int.len [(Var a)]) (App Seq$Seq$int.len [(Var b)])))
      (BinOp ==
        (App Seq$Seq$int.at [(App Seq$Seq$int.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$Seq$int.len [(Var a)]))
          (App Seq$Seq$int.at [(Var a) (Var k)])
          (App Seq$Seq$int.at [(Var b) (BinOp - (Var k) (App Seq$Seq$int.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$int.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$int.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp == (App Seq$Seq$int.len [(Var a)]) (App Seq$Seq$int.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$Seq$int.at [(Var a) (Var k)])])
           (Trigger [(App Seq$Seq$int.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$Seq$int.len [(Var a)])))
            (BinOp ==
              (App Seq$Seq$int.at [(Var a) (Var k)])
              (App Seq$Seq$int.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$int.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$Seq$int.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x Seq$int)]
    [(Trigger [(App Seq$Seq$int.count [(App Seq$Seq$int.empty []) (Var x)])])]
    (BinOp == (App Seq$Seq$int.count [(App Seq$Seq$int.empty []) (Var x)]) (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl v Seq$int) (VarDecl x Seq$int)]
    [(Trigger [(App Seq$Seq$int.count [(App Seq$Seq$int.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$Seq$int.count [(App Seq$Seq$int.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$Seq$int.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl i int) (VarDecl v Seq$int) (VarDecl x Seq$int)]
    [(Trigger
       [(App Seq$Seq$int.count [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$Seq$int.len [(Var s)])))
      (BinOp ==
        (App Seq$Seq$int.count [(App Seq$Seq$int.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$Seq$int.count [(Var s) (Var x)])
            (Ite (BinOp == (App Seq$Seq$int.at [(Var s) (Var i)]) (Var x)) (Int 1) (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int) (VarDecl x Seq$int)]
    [(Trigger [(App Seq$Seq$int.count [(App Seq$Seq$int.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$Seq$int.count [(App Seq$Seq$int.concat [(Var a) (Var b)]) (Var x)])
      (BinOp +
        (App Seq$Seq$int.count [(Var a) (Var x)])
        (App Seq$Seq$int.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl x Seq$int)]
    [(Trigger [(App Seq$Seq$int.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$Seq$int.count [(Var s) (Var x)]))
      (BinOp <= (App Seq$Seq$int.count [(Var s) (Var x)]) (App Seq$Seq$int.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl x Seq$int)]
    [(Trigger [(App Seq$Seq$int.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$Seq$int.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$Seq$int.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (App Seq$Seq$int.len [(Var s)])))
          (BinOp == (App Seq$Seq$int.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$int) (VarDecl b Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$int.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$int.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x Seq$int)]
        [(Trigger [(App Seq$Seq$int.count [(Var a) (Var x)])])
         (Trigger [(App Seq$Seq$int.count [(Var b) (Var x)])])]
        (BinOp ==
          (App Seq$Seq$int.count [(Var a) (Var x)])
          (App Seq$Seq$int.count [(Var b) (Var x)]))))))
(FunDecl Seq$Seq$int.join [(VarDecl x1 Seq$Seq$int) (VarDecl x2 Seq$int)] Seq$int)
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl sep Seq$int)]
    [(Trigger [(App Seq$Seq$int.join [(Var s) (Var sep)])])]
    (BinOp =>
      (BinOp == (App Seq$Seq$int.len [(Var s)]) (Int 0))
      (BinOp == (App Seq$Seq$int.join [(Var s) (Var sep)]) (App Seq$int.empty [])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl sep Seq$int)]
    [(Trigger [(App Seq$Seq$int.join [(Var s) (Var sep)])])]
    (BinOp =>
      (BinOp == (App Seq$Seq$int.len [(Var s)]) (Int 1))
      (BinOp ==
        (App Seq$Seq$int.join [(Var s) (Var sep)])
        (App Seq$Seq$int.at [(Var s) (Int 1)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$int) (VarDecl x Seq$int) (VarDecl sep Seq$int)]
    [(Trigger [(App Seq$Seq$int.join [(App Seq$Seq$int.push [(Var s) (Var x)]) (Var sep)])])]
    (BinOp =>
      (BinOp <= (Int 1) (App Seq$Seq$int.len [(Var s)]))
      (BinOp ==
        (App Seq$Seq$int.join [(App Seq$Seq$int.push [(Var s) (Var x)]) (Var sep)])
        (App Seq$int.concat
          [(App Seq$int.concat [(App Seq$Seq$int.join [(Var s) (Var sep)]) (Var sep)]) (Var x)])))))
(FunDecl string$wf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App string$wf [(Var v)])])]
    (BinOp ==
      (App string$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$int.len [(Var v)]) (Int 2147483391))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
            (BinOp and
              (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)]))
              (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 255)))))))))
(FunDecl string$gwf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App string$gwf [(Var v)])])]
    (BinOp ==
      (App string$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
          (BinOp and
            (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)]))
            (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 255))))))))
(FunDecl Seq$int53$wf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$int53$wf [(Var v)])])]
    (BinOp ==
      (App Seq$int53$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$int.len [(Var v)]) (Int 201326592))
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
(FunDecl Seq$uint8$wf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$uint8$wf [(Var v)])])]
    (BinOp ==
      (App Seq$uint8$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$int.len [(Var v)]) (Int 201326592))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
            (BinOp and
              (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)]))
              (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 255)))))))))
(FunDecl Seq$uint8$gwf [(VarDecl v Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$int)]
    [(Trigger [(App Seq$uint8$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$uint8$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$int.len [(Var v)])))
          (BinOp and
            (BinOp <= (Int 0) (App Seq$int.at [(Var v) (Var k)]))
            (BinOp <= (App Seq$int.at [(Var v) (Var k)]) (Int 255))))))))
(FunDecl Seq$Seq$uint8$wf [(VarDecl v Seq$Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$uint8$wf [(Var v)])])]
    (BinOp ==
      (App Seq$Seq$uint8$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$Seq$int.len [(Var v)]) (Int 201326592))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$Seq$int.len [(Var v)])))
            (App Seq$uint8$wf [(App Seq$Seq$int.at [(Var v) (Var k)])])))))))
(FunDecl Seq$Seq$uint8$gwf [(VarDecl v Seq$Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$int)]
    [(Trigger [(App Seq$Seq$uint8$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$Seq$uint8$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$Seq$int.len [(Var v)])))
          (App Seq$uint8$gwf [(App Seq$Seq$int.at [(Var v) (Var k)])]))))))
(FunDecl Seq$string$wf [(VarDecl v Seq$Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$int)]
    [(Trigger [(App Seq$string$wf [(Var v)])])]
    (BinOp ==
      (App Seq$string$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$Seq$int.len [(Var v)]) (Int 201326592))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$Seq$int.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$Seq$int.len [(Var v)])))
            (App string$wf [(App Seq$Seq$int.at [(Var v) (Var k)])])))))))
(FunDecl Seq$string$gwf [(VarDecl v Seq$Seq$int)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$int)]
    [(Trigger [(App Seq$string$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$string$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$Seq$int.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and (BinOp <= (Int 1) (Var k)) (BinOp <= (Var k) (App Seq$Seq$int.len [(Var v)])))
          (App string$gwf [(App Seq$Seq$int.at [(Var v) (Var k)])]))))))
(FunDecl string$lit$ [] Seq$int)
(Axiom (BinOp == (App Seq$int.len [(App string$lit$ [])]) (Int 0)))
(FunDecl string$lit$_2c_20 [] Seq$int)
(Axiom
  (BinOp and
    (BinOp == (App Seq$int.len [(App string$lit$_2c_20 [])]) (Int 2))
    (BinOp and
      (BinOp == (App Seq$int.at [(App string$lit$_2c_20 []) (Int 1)]) (Int 44))
      (BinOp == (App Seq$int.at [(App string$lit$_2c_20 []) (Int 2)]) (Int 32)))))

(Unit shared$1 linear
  [(VarDecl a$2 Seq$Seq$int) (VarDecl t$3 Seq$Seq$int)]
  [(Assume 1 (App Seq$Seq$uint8$gwf [(Var a$2)]))
   (Assume 2 (App Seq$string$gwf [(Var t$3)]))
   (Block body
     [(Check 1
        (App Seq$int.equal
          [(App Seq$Seq$int.join [(Var t$3) (App string$lit$ [])])
           (App Seq$Seq$int.join [(Var t$3) (App string$lit$ [])])]))])])
(Unit join$4 linear
  [(VarDecl t$5 Seq$Seq$int)
   (VarDecl u$6 Seq$int)
   (VarDecl i$7 int)
   (VarDecl result$8 Seq$int)
   (VarDecl $t1 Seq$int)]
  [(Assume 3 (App Seq$string$wf [(Var t$5)]))
   (Assume 4 (App Seq$int53$wf [(Var u$6)]))
   (Assume 5
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var i$7))
       (BinOp <= (Var i$7) (Int 9007199254740992))))
   (Block body
     [(Check 2
        (BinOp =>
          (BinOp <= (Int 1) (App Seq$Seq$int.len [(Var t$5)]))
          (BinOp and
            (BinOp <= (Int 1) (Int 1))
            (BinOp <= (App Seq$Seq$int.len [(Var t$5)]) (App Seq$Seq$int.len [(Var t$5)])))))
      (Assume 6 (Bool true))
      (Assume 7
        (BinOp <=
          (App Seq$int.len [(App Seq$Seq$int.join [(Var t$5) (App string$lit$_2c_20 [])])])
          (Int 2147483391)))
      (Check 3
        (BinOp and
          (BinOp and
            (BinOp <= (Int -2147483648) (App Seq$Seq$int.len [(Var t$5)]))
            (BinOp <= (App Seq$Seq$int.len [(Var t$5)]) (Int 2147483647)))
          (BinOp and
            (BinOp and (BinOp <= (Int -2147483648) (Var i$7)) (BinOp <= (Var i$7) (Int 2147483647)))
            (BinOp =>
              (BinOp <= (Var i$7) (App Seq$Seq$int.len [(Var t$5)]))
              (BinOp and
                (BinOp <= (Int 1) (Var i$7))
                (BinOp <= (App Seq$Seq$int.len [(Var t$5)]) (App Seq$Seq$int.len [(Var t$5)])))))))
      (Assume 8 (Bool true))
      (Assume 9
        (BinOp <=
          (App Seq$int.len
            [(Ite
               (BinOp <= (Var i$7) (App Seq$Seq$int.len [(Var t$5)]))
               (App Seq$Seq$int.join
                 [(App Seq$Seq$int.sub [(Var t$5) (Var i$7) (App Seq$Seq$int.len [(Var t$5)])])
                  (App string$lit$ [])])
               (App Seq$int.empty []))])
          (Int 2147483391)))
      (Check 4
        (BinOp =>
          (BinOp <= (Int 1) (App Seq$int.len [(Var u$6)]))
          (BinOp and
            (BinOp <= (Int 1) (Int 1))
            (BinOp <= (App Seq$int.len [(Var u$6)]) (App Seq$int.len [(Var u$6)])))))
      (Havoc $t1)
      (Assume 10 (App string$wf [(Var $t1)]))
      (Assume 11
        (BinOp <=
          (App Seq$int.len
            [(App Seq$int.concat
               [(Ite
                  (BinOp <= (Var i$7) (App Seq$Seq$int.len [(Var t$5)]))
                  (App Seq$Seq$int.join
                    [(App Seq$Seq$int.sub [(Var t$5) (Var i$7) (App Seq$Seq$int.len [(Var t$5)])])
                     (App string$lit$ [])])
                  (App Seq$int.empty []))
                (Var $t1)])])
          (Int 2147483391)))
      (Assume 12
        (BinOp <=
          (App Seq$int.len
            [(App Seq$int.concat
               [(App Seq$Seq$int.join [(Var t$5) (App string$lit$_2c_20 [])])
                (App Seq$int.concat
                  [(Ite
                     (BinOp <= (Var i$7) (App Seq$Seq$int.len [(Var t$5)]))
                     (App Seq$Seq$int.join
                       [(App Seq$Seq$int.sub
                          [(Var t$5) (Var i$7) (App Seq$Seq$int.len [(Var t$5)])])
                        (App string$lit$ [])])
                     (App Seq$int.empty []))
                   (Var $t1)])])])
          (Int 2147483391)))
      (Assign result$8
        (App Seq$int.concat
          [(App Seq$Seq$int.join [(Var t$5) (App string$lit$_2c_20 [])])
           (App Seq$int.concat
             [(Ite
                (BinOp <= (Var i$7) (App Seq$Seq$int.len [(Var t$5)]))
                (App Seq$Seq$int.join
                  [(App Seq$Seq$int.sub [(Var t$5) (Var i$7) (App Seq$Seq$int.len [(Var t$5)])])
                   (App string$lit$ [])])
                (App Seq$int.empty []))
              (Var $t1)])]))
      (Exit body)
      (Check 5 (Bool false))])])

(obligation 1 :kind post :node 26 :clause 21)
(obligation 2 :kind index :node 48)
(obligation 3 :kind index :node 57)
(obligation 4 :kind index :node 62)
(obligation 5 :kind missing_return :node 67)

(assumption 1 :kind precondition :node 23)
(assumption 2 :kind precondition :node 24)
(assumption 3 :kind boundary :node 40 :decl 67)
(assumption 4 :kind boundary :node 41 :decl 67)
(assumption 5 :kind trusted :node 42 :decl 67)
(assumption 6 :kind stdlib :node 48)
(assumption 7 :kind length_bound :node 48)
(assumption 8 :kind stdlib :node 57)
(assumption 9 :kind length_bound :node 57)
(assumption 10 :kind stdlib :node 62)
(assumption 11 :kind length_bound :node 63)
(assumption 12 :kind length_bound :node 64)
