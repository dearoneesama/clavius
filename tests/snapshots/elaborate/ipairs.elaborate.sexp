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
(RecordDecl elaborate.ipairs.P$ elaborate.ipairs.P$mk [(VarDecl elaborate.ipairs.P$.x int)])
(SortDecl Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.len [(VarDecl x1 Seq$elaborate.ipairs.P$)] int)
(FunDecl Seq$elaborate.ipairs.P$.at
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 int)]
  elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.empty [] Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.push
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 elaborate.ipairs.P$)]
  Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.update
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 int) (VarDecl x3 elaborate.ipairs.P$)]
  Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.sub
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 int) (VarDecl x3 int)]
  Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.concat
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$elaborate.ipairs.P$)]
  Seq$elaborate.ipairs.P$)
(FunDecl Seq$elaborate.ipairs.P$.count
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 elaborate.ipairs.P$)]
  int)
(FunDecl Seq$elaborate.ipairs.P$.perm
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$elaborate.ipairs.P$)]
  bool)
(FunDecl Seq$elaborate.ipairs.P$.equal
  [(VarDecl x1 Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$elaborate.ipairs.P$)]
  bool)
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$elaborate.ipairs.P$.len [(Var s)]))))
(Axiom
  (BinOp == (App Seq$elaborate.ipairs.P$.len [(App Seq$elaborate.ipairs.P$.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl v elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.len [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)])])
      (BinOp + (App Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl v elaborate.ipairs.P$) (VarDecl i int)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl v elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.len
        [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)])])
      (App Seq$elaborate.ipairs.P$.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$)
     (VarDecl i int)
     (VarDecl v elaborate.ipairs.P$)
     (VarDecl j int)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$elaborate.ipairs.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite
          (BinOp == (Var j) (Var i))
          (Var v)
          (App Seq$elaborate.ipairs.P$.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$elaborate.ipairs.P$.len [(Var s)]))))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.len
          [(App Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$elaborate.ipairs.P$.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$elaborate.ipairs.P$.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$) (VarDecl b Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.len [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)])])
      (BinOp +
        (App Seq$elaborate.ipairs.P$.len [(Var a)])
        (App Seq$elaborate.ipairs.P$.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$) (VarDecl b Seq$elaborate.ipairs.P$) (VarDecl k int)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <=
        (Var k)
        (BinOp +
          (App Seq$elaborate.ipairs.P$.len [(Var a)])
          (App Seq$elaborate.ipairs.P$.len [(Var b)])))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.at
          [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$elaborate.ipairs.P$.len [(Var a)]))
          (App Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])
          (App Seq$elaborate.ipairs.P$.at
            [(Var b) (BinOp - (Var k) (App Seq$elaborate.ipairs.P$.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$) (VarDecl b Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp ==
          (App Seq$elaborate.ipairs.P$.len [(Var a)])
          (App Seq$elaborate.ipairs.P$.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])])
           (Trigger [(App Seq$elaborate.ipairs.P$.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$elaborate.ipairs.P$.len [(Var a)])))
            (BinOp ==
              (App Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])
              (App Seq$elaborate.ipairs.P$.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$) (VarDecl b Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.count [(App Seq$elaborate.ipairs.P$.empty []) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.count [(App Seq$elaborate.ipairs.P$.empty []) (Var x)])
      (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$)
     (VarDecl v elaborate.ipairs.P$)
     (VarDecl x elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.count
          [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.count
        [(App Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$)
     (VarDecl i int)
     (VarDecl v elaborate.ipairs.P$)
     (VarDecl x elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.count
          [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$elaborate.ipairs.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$elaborate.ipairs.P$.count
          [(App Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
            (Ite
              (BinOp == (App Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]) (Var x))
              (Int 1)
              (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$)
     (VarDecl b Seq$elaborate.ipairs.P$)
     (VarDecl x elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$elaborate.ipairs.P$.count
          [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.count
        [(App Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var x)])
      (BinOp +
        (App Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])
        (App Seq$elaborate.ipairs.P$.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl x elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)]))
      (BinOp <=
        (App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
        (App Seq$elaborate.ipairs.P$.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.ipairs.P$) (VarDecl x elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$elaborate.ipairs.P$.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$elaborate.ipairs.P$.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and
            (BinOp <= (Int 1) (Var i))
            (BinOp <= (Var i) (App Seq$elaborate.ipairs.P$.len [(Var s)])))
          (BinOp == (App Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.ipairs.P$) (VarDecl b Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x elaborate.ipairs.P$)]
        [(Trigger [(App Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])])
         (Trigger [(App Seq$elaborate.ipairs.P$.count [(Var b) (Var x)])])]
        (BinOp ==
          (App Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])
          (App Seq$elaborate.ipairs.P$.count [(Var b) (Var x)]))))))
(SortDecl Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.len [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$)] int)
(FunDecl Seq$Seq$elaborate.ipairs.P$.at
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 int)]
  Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.empty [] Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.push
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$elaborate.ipairs.P$)]
  Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.update
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 int) (VarDecl x3 Seq$elaborate.ipairs.P$)]
  Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.sub
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 int) (VarDecl x3 int)]
  Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.concat
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$Seq$elaborate.ipairs.P$)]
  Seq$Seq$elaborate.ipairs.P$)
(FunDecl Seq$Seq$elaborate.ipairs.P$.count
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$elaborate.ipairs.P$)]
  int)
(FunDecl Seq$Seq$elaborate.ipairs.P$.perm
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$Seq$elaborate.ipairs.P$)]
  bool)
(FunDecl Seq$Seq$elaborate.ipairs.P$.equal
  [(VarDecl x1 Seq$Seq$elaborate.ipairs.P$) (VarDecl x2 Seq$Seq$elaborate.ipairs.P$)]
  bool)
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]))))
(Axiom
  (BinOp ==
    (App Seq$Seq$elaborate.ipairs.P$.len [(App Seq$Seq$elaborate.ipairs.P$.empty [])])
    (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl v Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.len
        [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)])])
      (BinOp + (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl v Seq$elaborate.ipairs.P$) (VarDecl i int)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl v Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.len
        [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)])])
      (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$)
     (VarDecl i int)
     (VarDecl v Seq$elaborate.ipairs.P$)
     (VarDecl j int)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite
          (BinOp == (Var j) (Var i))
          (Var v)
          (App Seq$Seq$elaborate.ipairs.P$.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]))))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.len
          [(App Seq$Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$Seq$elaborate.ipairs.P$.at
          [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$) (VarDecl b Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.len
        [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)])])
      (BinOp +
        (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)])
        (App Seq$Seq$elaborate.ipairs.P$.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$)
     (VarDecl b Seq$Seq$elaborate.ipairs.P$)
     (VarDecl k int)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <=
        (Var k)
        (BinOp +
          (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)])
          (App Seq$Seq$elaborate.ipairs.P$.len [(Var b)])))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.at
          [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)]))
          (App Seq$Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])
          (App Seq$Seq$elaborate.ipairs.P$.at
            [(Var b) (BinOp - (Var k) (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$) (VarDecl b Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp ==
          (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)])
          (App Seq$Seq$elaborate.ipairs.P$.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])])
           (Trigger [(App Seq$Seq$elaborate.ipairs.P$.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$Seq$elaborate.ipairs.P$.len [(Var a)])))
            (BinOp ==
              (App Seq$Seq$elaborate.ipairs.P$.at [(Var a) (Var k)])
              (App Seq$Seq$elaborate.ipairs.P$.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$) (VarDecl b Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])])]
    (BinOp =>
      (App Seq$Seq$elaborate.ipairs.P$.equal [(Var a) (Var b)])
      (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.count
          [(App Seq$Seq$elaborate.ipairs.P$.empty []) (Var x)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.count [(App Seq$Seq$elaborate.ipairs.P$.empty []) (Var x)])
      (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$)
     (VarDecl v Seq$elaborate.ipairs.P$)
     (VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.count
          [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.count
        [(App Seq$Seq$elaborate.ipairs.P$.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$)
     (VarDecl i int)
     (VarDecl v Seq$elaborate.ipairs.P$)
     (VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.count
          [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$Seq$elaborate.ipairs.P$.count
          [(App Seq$Seq$elaborate.ipairs.P$.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
            (Ite
              (BinOp == (App Seq$Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]) (Var x))
              (Int 1)
              (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$)
     (VarDecl b Seq$Seq$elaborate.ipairs.P$)
     (VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger
       [(App Seq$Seq$elaborate.ipairs.P$.count
          [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.count
        [(App Seq$Seq$elaborate.ipairs.P$.concat [(Var a) (Var b)]) (Var x)])
      (BinOp +
        (App Seq$Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])
        (App Seq$Seq$elaborate.ipairs.P$.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)]))
      (BinOp <=
        (App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])
        (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$Seq$elaborate.ipairs.P$) (VarDecl x Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$Seq$elaborate.ipairs.P$.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and
            (BinOp <= (Int 1) (Var i))
            (BinOp <= (Var i) (App Seq$Seq$elaborate.ipairs.P$.len [(Var s)])))
          (BinOp == (App Seq$Seq$elaborate.ipairs.P$.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$Seq$elaborate.ipairs.P$) (VarDecl b Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x Seq$elaborate.ipairs.P$)]
        [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])])
         (Trigger [(App Seq$Seq$elaborate.ipairs.P$.count [(Var b) (Var x)])])]
        (BinOp ==
          (App Seq$Seq$elaborate.ipairs.P$.count [(Var a) (Var x)])
          (App Seq$Seq$elaborate.ipairs.P$.count [(Var b) (Var x)]))))))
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
(FunDecl elaborate.ipairs.P$wf [(VarDecl v elaborate.ipairs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.ipairs.P$)]
    [(Trigger [(App elaborate.ipairs.P$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.ipairs.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.ipairs.P$.x (Var v)))
        (BinOp <= (Field elaborate.ipairs.P$.x (Var v)) (Int 9007199254740992))))))
(FunDecl Seq$elaborate.ipairs.P$wf [(VarDecl v Seq$elaborate.ipairs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$wf [(Var v)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$elaborate.ipairs.P$.len [(Var v)]) (Int 9007199254740991))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$elaborate.ipairs.P$.len [(Var v)])))
            (App elaborate.ipairs.P$wf [(App Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])))))))
(FunDecl Seq$elaborate.ipairs.P$gwf [(VarDecl v Seq$elaborate.ipairs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$elaborate.ipairs.P$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$elaborate.ipairs.P$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and
            (BinOp <= (Int 1) (Var k))
            (BinOp <= (Var k) (App Seq$elaborate.ipairs.P$.len [(Var v)])))
          (App elaborate.ipairs.P$wf [(App Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])]))))))
(FunDecl Seq$Seq$elaborate.ipairs.P$wf [(VarDecl v Seq$Seq$elaborate.ipairs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$wf [(Var v)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$Seq$elaborate.ipairs.P$.len [(Var v)]) (Int 9007199254740991))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$Seq$elaborate.ipairs.P$.len [(Var v)])))
            (App Seq$elaborate.ipairs.P$wf
              [(App Seq$Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])))))))
(FunDecl Seq$Seq$elaborate.ipairs.P$gwf [(VarDecl v Seq$Seq$elaborate.ipairs.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$Seq$elaborate.ipairs.P$)]
    [(Trigger [(App Seq$Seq$elaborate.ipairs.P$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$Seq$elaborate.ipairs.P$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and
            (BinOp <= (Int 1) (Var k))
            (BinOp <= (Var k) (App Seq$Seq$elaborate.ipairs.P$.len [(Var v)])))
          (App Seq$elaborate.ipairs.P$gwf
            [(App Seq$Seq$elaborate.ipairs.P$.at [(Var v) (Var k)])]))))))

(Unit make$1 linear
  [(VarDecl result$2 Seq$int)]
  [(Block body
     [(Assign result$2
        (App Seq$int.push [(App Seq$int.push [(App Seq$int.empty []) (Int 1)]) (Int 2)]))
      (Exit body)
      (Check 1 (Bool false))])])
(Unit count$3 linear
  [(VarDecl t$4 Seq$int)
   (VarDecl result$5 int)
   (VarDecl s$6 int)
   (VarDecl $t1 int)
   (VarDecl i$7 int)
   (VarDecl x$8 int)]
  [(Assume 1 (App Seq$int53$wf [(Var t$4)]))
   (Block body
     [(Assign s$6 (Int 0))
      (Assign $t1 (App Seq$int.len [(Var t$4)]))
      (Check 2
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp + (Var $t1) (Int 1)))
          (BinOp <= (BinOp + (Var $t1) (Int 1)) (Int 9007199254740992))))
      (Branch
        (BinOp <= (Int 1) (Var $t1))
        [(Assign i$7 (Int 1))
         (Check 3
           (BinOp and
             (BinOp <= (Int 1) (Var i$7))
             (BinOp <= (Var i$7) (BinOp + (Var $t1) (Int 1)))))
         (Check 4 (BinOp == (App Seq$int.len [(Var t$4)]) (Var $t1)))
         (Check 5 (BinOp == (Var s$6) (BinOp - (Var i$7) (Int 1))))
         (Block loop$1
           [(Havoc i$7)
            (Assume 2
              (BinOp and
                (BinOp <= (Int 1) (Var i$7))
                (BinOp <= (Var i$7) (BinOp + (Var $t1) (Int 1)))))
            (Havoc s$6)
            (Assume 3
              (BinOp and
                (BinOp <= (Int -9007199254740992) (Var s$6))
                (BinOp <= (Var s$6) (Int 9007199254740992))))
            (Assume 4 (BinOp == (Var s$6) (BinOp - (Var i$7) (Int 1))))
            (Assume 5 (BinOp == (App Seq$int.len [(Var t$4)]) (Var $t1)))
            (Branch
              (BinOp <= (Var i$7) (Var $t1))
              [(Assign x$8 (App Seq$int.at [(Var t$4) (Var i$7)]))
               (Check 6
                 (BinOp and
                   (BinOp <= (Int -9007199254740992) (BinOp + (Var s$6) (Int 1)))
                   (BinOp <= (BinOp + (Var s$6) (Int 1)) (Int 9007199254740992))))
               (Assign s$6 (BinOp + (Var s$6) (Int 1)))
               (Assign i$7 (BinOp + (Var i$7) (Int 1)))
               (Check 7
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$7))
                   (BinOp <= (Var i$7) (BinOp + (Var $t1) (Int 1)))))
               (Check 8 (BinOp == (App Seq$int.len [(Var t$4)]) (Var $t1)))
               (Check 9 (BinOp == (Var s$6) (BinOp - (Var i$7) (Int 1))))
               (Assume 6 (Bool false))]
              [])])]
        [])
      (Assign result$5 (Var s$6))
      (Exit body)
      (Check 10 (Bool false))])])
(Unit reset$9 linear
  [(VarDecl qs$10 Seq$Seq$elaborate.ipairs.P$)
   (VarDecl k$11 int)
   (VarDecl $t1 Seq$Seq$elaborate.ipairs.P$)
   (VarDecl $t2 int)
   (VarDecl $t3 int)
   (VarDecl $t4 int)
   (VarDecl _$12 int)
   (VarDecl $t5 Seq$Seq$elaborate.ipairs.P$)]
  [(Assume 7 (App Seq$Seq$elaborate.ipairs.P$wf [(Var qs$10)]))
   (Assume 8
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var k$11))
       (BinOp <= (Var k$11) (Int 9007199254740992))))
   (Assign $t1 (Var qs$10))
   (Assign $t2 (Var k$11))
   (Assume 9
     (BinOp and
       (BinOp <= (Int 1) (Var k$11))
       (BinOp <= (Var k$11) (App Seq$Seq$elaborate.ipairs.P$.len [(Var qs$10)]))))
   (Block body
     [(Check 11
        (BinOp and
          (BinOp <= (Int 1) (Var k$11))
          (BinOp <= (Var k$11) (App Seq$Seq$elaborate.ipairs.P$.len [(Var qs$10)]))))
      (Assign $t3 (Var k$11))
      (Assign $t4
        (App Seq$elaborate.ipairs.P$.len
          [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var k$11)])]))
      (Check 12
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp + (Var $t4) (Int 1)))
          (BinOp <= (BinOp + (Var $t4) (Int 1)) (Int 9007199254740992))))
      (Branch
        (BinOp <= (Int 1) (Var $t4))
        [(Assign _$12 (Int 1))
         (Check 13
           (BinOp and
             (BinOp <= (Int 1) (Var _$12))
             (BinOp <= (Var _$12) (BinOp + (Var $t4) (Int 1)))))
         (Check 14
           (BinOp ==
             (App Seq$elaborate.ipairs.P$.len
               [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var $t3)])])
             (Var $t4)))
         (Assign $t5 (Var qs$10))
         (Check 15
           (BinOp ==
             (App Seq$Seq$elaborate.ipairs.P$.len [(Var qs$10)])
             (App Seq$Seq$elaborate.ipairs.P$.len [(Var $t5)])))
         (Block loop$1
           [(Havoc _$12)
            (Assume 10
              (BinOp and
                (BinOp <= (Int 1) (Var _$12))
                (BinOp <= (Var _$12) (BinOp + (Var $t4) (Int 1)))))
            (Havoc qs$10)
            (Assume 11 (App Seq$Seq$elaborate.ipairs.P$wf [(Var qs$10)]))
            (Havoc k$11)
            (Assume 12
              (BinOp and
                (BinOp <= (Int -9007199254740992) (Var k$11))
                (BinOp <= (Var k$11) (Int 9007199254740992))))
            (Assume 13
              (BinOp ==
                (App Seq$Seq$elaborate.ipairs.P$.len [(Var qs$10)])
                (App Seq$Seq$elaborate.ipairs.P$.len [(Var $t5)])))
            (Assume 14
              (BinOp ==
                (App Seq$elaborate.ipairs.P$.len
                  [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var $t3)])])
                (Var $t4)))
            (Branch
              (BinOp <= (Var _$12) (Var $t4))
              [(Assign qs$10
                 (App Seq$Seq$elaborate.ipairs.P$.update
                   [(Var qs$10)
                    (Var $t3)
                    (App Seq$elaborate.ipairs.P$.update
                      [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var $t3)])
                       (Var _$12)
                       (With elaborate.ipairs.P$.x
                         (App Seq$elaborate.ipairs.P$.at
                           [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var $t3)])
                            (Var _$12)])
                         (Int 0))])]))
               (Assign k$11 (Int 1))
               (Assign _$12 (BinOp + (Var _$12) (Int 1)))
               (Check 16
                 (BinOp and
                   (BinOp <= (Int 1) (Var _$12))
                   (BinOp <= (Var _$12) (BinOp + (Var $t4) (Int 1)))))
               (Check 17
                 (BinOp ==
                   (App Seq$elaborate.ipairs.P$.len
                     [(App Seq$Seq$elaborate.ipairs.P$.at [(Var qs$10) (Var $t3)])])
                   (Var $t4)))
               (Check 18
                 (BinOp ==
                   (App Seq$Seq$elaborate.ipairs.P$.len [(Var qs$10)])
                   (App Seq$Seq$elaborate.ipairs.P$.len [(Var $t5)])))
               (Assume 15 (Bool false))]
              [])])]
        [])])])
(Unit last$14 linear
  [(VarDecl result$15 int)
   (VarDecl s$16 int)
   (VarDecl $t1 Seq$int)
   (VarDecl $t2 Seq$int)
   (VarDecl $t3 int)
   (VarDecl _$17 int)
   (VarDecl x$18 int)]
  [(Block body
     [(Assign s$16 (Int 0))
      (Havoc $t1)
      (Assume 16 (App Seq$int53$wf [(Var $t1)]))
      (Assign $t2 (Var $t1))
      (Assign $t3 (App Seq$int.len [(Var $t1)]))
      (Check 19
        (BinOp and
          (BinOp <= (Int -9007199254740992) (BinOp + (Var $t3) (Int 1)))
          (BinOp <= (BinOp + (Var $t3) (Int 1)) (Int 9007199254740992))))
      (Branch
        (BinOp <= (Int 1) (Var $t3))
        [(Assign _$17 (Int 1))
         (Check 20
           (BinOp and
             (BinOp <= (Int 1) (Var _$17))
             (BinOp <= (Var _$17) (BinOp + (Var $t3) (Int 1)))))
         (Check 21 (BinOp == (App Seq$int.len [(Var $t2)]) (Var $t3)))
         (Block loop$1
           [(Havoc _$17)
            (Assume 17
              (BinOp and
                (BinOp <= (Int 1) (Var _$17))
                (BinOp <= (Var _$17) (BinOp + (Var $t3) (Int 1)))))
            (Havoc s$16)
            (Assume 18
              (BinOp and
                (BinOp <= (Int -9007199254740992) (Var s$16))
                (BinOp <= (Var s$16) (Int 9007199254740992))))
            (Assume 19 (BinOp == (App Seq$int.len [(Var $t2)]) (Var $t3)))
            (Branch
              (BinOp <= (Var _$17) (Var $t3))
              [(Assign x$18 (App Seq$int.at [(Var $t2) (Var _$17)]))
               (Assign s$16 (Var x$18))
               (Assign _$17 (BinOp + (Var _$17) (Int 1)))
               (Check 22
                 (BinOp and
                   (BinOp <= (Int 1) (Var _$17))
                   (BinOp <= (Var _$17) (BinOp + (Var $t3) (Int 1)))))
               (Check 23 (BinOp == (App Seq$int.len [(Var $t2)]) (Var $t3)))
               (Assume 20 (Bool false))]
              [])])]
        [])
      (Assign result$15 (Var s$16))
      (Exit body)
      (Check 24 (Bool false))])])
(Unit ghost$19 linear
  [(VarDecl t$20 Seq$int) (VarDecl $t1 Seq$int) (VarDecl $t2 int) (VarDecl i$21 int)]
  [(Assume 21 (App Seq$int53$wf [(Var t$20)]))
   (Block body
     [(Assign $t1 (Var t$20))
      (Assign $t2 (App Seq$int.len [(Var t$20)]))
      (Branch
        (BinOp <= (Int 1) (Var $t2))
        [(Assign i$21 (Int 1))
         (Check 25
           (BinOp and
             (BinOp <= (Int 1) (Var i$21))
             (BinOp <= (Var i$21) (BinOp + (Var $t2) (Int 1)))))
         (Check 26 (BinOp == (App Seq$int.len [(Var $t1)]) (Var $t2)))
         (Block loop$1
           [(Havoc i$21)
            (Assume 22
              (BinOp and
                (BinOp <= (Int 1) (Var i$21))
                (BinOp <= (Var i$21) (BinOp + (Var $t2) (Int 1)))))
            (Assume 23 (BinOp == (App Seq$int.len [(Var $t1)]) (Var $t2)))
            (Branch
              (BinOp <= (Var i$21) (Var $t2))
              [(Assign i$21 (BinOp + (Var i$21) (Int 1)))
               (Check 27
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$21))
                   (BinOp <= (Var i$21) (BinOp + (Var $t2) (Int 1)))))
               (Check 28 (BinOp == (App Seq$int.len [(Var $t1)]) (Var $t2)))
               (Assume 24 (Bool false))]
              [])])]
        [])])])

(obligation 1 :kind missing_return :node 15)
(obligation 2 :kind for_bound :node 44)
(obligation 3 :kind invariant_entry :node 44)
(obligation 4 :kind invariant_entry :node 34)
(obligation 5 :kind invariant_entry :node 44 :clause 32)
(obligation 6 :kind range :node 41)
(obligation 7 :kind invariant_preserved :node 44)
(obligation 8 :kind invariant_preserved :node 34)
(obligation 9 :kind invariant_preserved :node 44 :clause 32)
(obligation 10 :kind missing_return :node 48)
(obligation 11 :kind index :node 72)
(obligation 12 :kind for_bound :node 85)
(obligation 13 :kind invariant_entry :node 85)
(obligation 14 :kind invariant_entry :node 72)
(obligation 15 :kind invariant_entry :node 85)
(obligation 16 :kind invariant_preserved :node 85)
(obligation 17 :kind invariant_preserved :node 72)
(obligation 18 :kind invariant_preserved :node 85)
(obligation 19 :kind for_bound :node 105)
(obligation 20 :kind invariant_entry :node 105)
(obligation 21 :kind invariant_entry :node 97)
(obligation 22 :kind invariant_preserved :node 105)
(obligation 23 :kind invariant_preserved :node 97)
(obligation 24 :kind missing_return :node 109)
(obligation 25 :kind invariant_entry :node 121)
(obligation 26 :kind invariant_entry :node 117)
(obligation 27 :kind invariant_preserved :node 121)
(obligation 28 :kind invariant_preserved :node 117)

(assumption 1 :kind boundary :node 23 :decl 48)
(assumption 2 :kind invariant :node 44)
(assumption 3 :kind type_fact :node 44)
(assumption 4 :kind invariant :node 32)
(assumption 5 :kind invariant :node 34)
(assumption 6 :kind back_edge :node 44)
(assumption 7 :kind boundary :node 67 :decl 87)
(assumption 8 :kind trusted :node 68 :decl 87)
(assumption 9 :kind trusted :node 65 :decl 87)
(assumption 10 :kind invariant :node 85)
(assumption 11 :kind type_fact :node 85)
(assumption 12 :kind type_fact :node 85)
(assumption 13 :kind invariant :node 85)
(assumption 14 :kind invariant :node 72)
(assumption 15 :kind back_edge :node 85)
(assumption 16 :kind type_fact :node 97)
(assumption 17 :kind invariant :node 105)
(assumption 18 :kind type_fact :node 105)
(assumption 19 :kind invariant :node 97)
(assumption 20 :kind back_edge :node 105)
(assumption 21 :kind boundary :node 115 :decl 124)
(assumption 22 :kind invariant :node 121)
(assumption 23 :kind invariant :node 117)
(assumption 24 :kind back_edge :node 121)
