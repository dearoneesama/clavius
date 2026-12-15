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

(Unit second$1 linear
  [(VarDecl s$2 Seq$int) (VarDecl result$3 int) (VarDecl $t1 int)]
  [(Assume 1 (App string$wf [(Var s$2)]))
   (Block body
     [(Check 1
        (BinOp or
          (BinOp and (BinOp <= (Int 1) (Int 2)) (BinOp <= (Int 2) (App Seq$int.len [(Var s$2)])))
          (BinOp and
            (BinOp <= (BinOp - (Int 0) (App Seq$int.len [(Var s$2)])) (Int 2))
            (BinOp <= (Int 2) (Int -1)))))
      (Havoc $t1)
      (Assume 2
        (BinOp and
          (BinOp <= (Int -9007199254740992) (Var $t1))
          (BinOp <= (Var $t1) (Int 9007199254740992))))
      (Assume 3
        (BinOp =>
          (BinOp >= (Int 2) (Int 1))
          (BinOp == (Var $t1) (App Seq$int.at [(Var s$2) (Int 2)]))))
      (Assume 4
        (BinOp =>
          (BinOp <= (Int 2) (Int -1))
          (BinOp ==
            (Var $t1)
            (App Seq$int.at
              [(Var s$2) (BinOp + (BinOp + (App Seq$int.len [(Var s$2)]) (Int 1)) (Int 2))]))))
      (Assign result$3 (Var $t1))
      (Exit body)
      (Check 2 (Bool false))])])
(Unit last$4 linear
  [(VarDecl s$5 Seq$int) (VarDecl result$6 Seq$int) (VarDecl $t1 Seq$int) (VarDecl $t2 Seq$int)]
  [(Assume 5 (App string$wf [(Var s$5)]))
   (Block body
     [(Check 3
        (BinOp and (BinOp <= (Int -2147483648) (Int -3)) (BinOp <= (Int -3) (Int 2147483647))))
      (Havoc $t1)
      (Assume 6 (App string$wf [(Var $t1)]))
      (Assume 7
        (BinOp =>
          (BinOp >= (Int -3) (Int 1))
          (BinOp or
            (BinOp and
              (BinOp <= (Int -3) (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)))
              (App Seq$int.equal
                [(Var $t1) (App Seq$int.sub [(Var s$5) (Int -3) (App Seq$int.len [(Var s$5)])])]))
            (BinOp and
              (BinOp > (Int -3) (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)))
              (BinOp == (App Seq$int.len [(Var $t1)]) (Int 0))))))
      (Assume 8
        (BinOp =>
          (BinOp and
            (BinOp <= (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int -3))
            (BinOp <= (Int -3) (Int -1)))
          (App Seq$int.equal
            [(Var $t1)
             (App Seq$int.sub
               [(Var s$5)
                (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -3))
                (App Seq$int.len [(Var s$5)])])])))
      (Assume 9
        (BinOp =>
          (BinOp or
            (BinOp == (Int -3) (Int 0))
            (BinOp < (Int -3) (BinOp - (Int 0) (App Seq$int.len [(Var s$5)]))))
          (App Seq$int.equal [(Var $t1) (Var s$5)])))
      (Check 4 (BinOp and (BinOp <= (Int -2147483648) (Int 1)) (BinOp <= (Int 1) (Int 2147483647))))
      (Check 5
        (BinOp and (BinOp <= (Int -2147483648) (Int -2)) (BinOp <= (Int -2) (Int 2147483647))))
      (Havoc $t2)
      (Assume 10 (App string$wf [(Var $t2)]))
      (Assume 11
        (BinOp =>
          (BinOp and
            (BinOp and (BinOp >= (Int 1) (Int 1)) (BinOp <= (Int 0) (Int -2)))
            (BinOp <= (Int -2) (App Seq$int.len [(Var s$5)])))
          (BinOp or
            (BinOp and
              (BinOp <= (Int 1) (BinOp + (Int -2) (Int 1)))
              (App Seq$int.equal [(Var $t2) (App Seq$int.sub [(Var s$5) (Int 1) (Int -2)])]))
            (BinOp and
              (BinOp > (Int 1) (BinOp + (Int -2) (Int 1)))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 12
        (BinOp =>
          (BinOp and (BinOp >= (Int 1) (Int 1)) (BinOp > (Int -2) (App Seq$int.len [(Var s$5)])))
          (BinOp or
            (BinOp and
              (BinOp <= (Int 1) (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)))
              (App Seq$int.equal
                [(Var $t2) (App Seq$int.sub [(Var s$5) (Int 1) (App Seq$int.len [(Var s$5)])])]))
            (BinOp and
              (BinOp > (Int 1) (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 13
        (BinOp =>
          (BinOp and (BinOp >= (Int 1) (Int 1)) (BinOp <= (Int -2) (Int -1)))
          (BinOp or
            (BinOp and
              (BinOp <= (Int 1) (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 2)) (Int -2)))
              (App Seq$int.equal
                [(Var $t2)
                 (App Seq$int.sub
                   [(Var s$5)
                    (Int 1)
                    (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -2))])]))
            (BinOp and
              (BinOp > (Int 1) (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 2)) (Int -2)))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 14
        (BinOp =>
          (BinOp and
            (BinOp and
              (BinOp and
                (BinOp <= (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int 1))
                (BinOp <= (Int 1) (Int -1)))
              (BinOp <= (Int 0) (Int -2)))
            (BinOp <= (Int -2) (App Seq$int.len [(Var s$5)])))
          (BinOp or
            (BinOp and
              (BinOp <= (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -2))
              (App Seq$int.equal
                [(Var $t2)
                 (App Seq$int.sub
                   [(Var s$5)
                    (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int 1))
                    (Int -2)])]))
            (BinOp and
              (BinOp > (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -2))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 15
        (BinOp =>
          (BinOp and
            (BinOp and
              (BinOp <= (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int 1))
              (BinOp <= (Int 1) (Int -1)))
            (BinOp > (Int -2) (App Seq$int.len [(Var s$5)])))
          (App Seq$int.equal
            [(Var $t2)
             (App Seq$int.sub
               [(Var s$5)
                (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int 1))
                (App Seq$int.len [(Var s$5)])])])))
      (Assume 16
        (BinOp =>
          (BinOp and
            (BinOp and
              (BinOp <= (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int 1))
              (BinOp <= (Int 1) (Int -1)))
            (BinOp <= (Int -2) (Int -1)))
          (BinOp or
            (BinOp and
              (BinOp <= (Int 1) (BinOp + (Int -2) (Int 1)))
              (App Seq$int.equal
                [(Var $t2)
                 (App Seq$int.sub
                   [(Var s$5)
                    (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int 1))
                    (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -2))])]))
            (BinOp and
              (BinOp > (Int 1) (BinOp + (Int -2) (Int 1)))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 17
        (BinOp =>
          (BinOp and
            (BinOp and
              (BinOp or
                (BinOp == (Int 1) (Int 0))
                (BinOp < (Int 1) (BinOp - (Int 0) (App Seq$int.len [(Var s$5)]))))
              (BinOp <= (Int 0) (Int -2)))
            (BinOp <= (Int -2) (App Seq$int.len [(Var s$5)])))
          (App Seq$int.equal [(Var $t2) (App Seq$int.sub [(Var s$5) (Int 1) (Int -2)])])))
      (Assume 18
        (BinOp =>
          (BinOp and
            (BinOp or
              (BinOp == (Int 1) (Int 0))
              (BinOp < (Int 1) (BinOp - (Int 0) (App Seq$int.len [(Var s$5)]))))
            (BinOp > (Int -2) (App Seq$int.len [(Var s$5)])))
          (App Seq$int.equal [(Var $t2) (Var s$5)])))
      (Assume 19
        (BinOp =>
          (BinOp and
            (BinOp or
              (BinOp == (Int 1) (Int 0))
              (BinOp < (Int 1) (BinOp - (Int 0) (App Seq$int.len [(Var s$5)]))))
            (BinOp <= (Int -2) (Int -1)))
          (BinOp or
            (BinOp and
              (BinOp >= (Int -2) (BinOp - (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int 1)))
              (App Seq$int.equal
                [(Var $t2)
                 (App Seq$int.sub
                   [(Var s$5)
                    (Int 1)
                    (BinOp + (BinOp + (App Seq$int.len [(Var s$5)]) (Int 1)) (Int -2))])]))
            (BinOp and
              (BinOp < (Int -2) (BinOp - (BinOp - (Int 0) (App Seq$int.len [(Var s$5)])) (Int 1)))
              (BinOp == (App Seq$int.len [(Var $t2)]) (Int 0))))))
      (Assume 20
        (BinOp <= (App Seq$int.len [(App Seq$int.concat [(Var $t1) (Var $t2)])]) (Int 2147483391)))
      (Assign result$6 (App Seq$int.concat [(Var $t1) (Var $t2)]))
      (Exit body)
      (Check 6 (Bool false))])])

(obligation 1 :kind pre :node 9 :clause 671)
(obligation 2 :kind missing_return :node 12)
(obligation 3 :kind pre :node 26 :clause 728)
(obligation 4 :kind pre :node 31 :clause 833)
(obligation 5 :kind pre :node 31 :clause 842)
(obligation 6 :kind missing_return :node 35)

(assumption 1 :kind trusted :node 6 :decl 12)
(assumption 2 :kind trusted :node 9 :decl 712)
(assumption 3 :kind trusted :node 9 :decl 712)
(assumption 4 :kind trusted :node 9 :decl 712)
(assumption 5 :kind trusted :node 19 :decl 35)
(assumption 6 :kind trusted :node 26 :decl 815)
(assumption 7 :kind trusted :node 26 :decl 815)
(assumption 8 :kind trusted :node 26 :decl 815)
(assumption 9 :kind trusted :node 26 :decl 815)
(assumption 10 :kind trusted :node 31 :decl 1238)
(assumption 11 :kind trusted :node 31 :decl 1238)
(assumption 12 :kind trusted :node 31 :decl 1238)
(assumption 13 :kind trusted :node 31 :decl 1238)
(assumption 14 :kind trusted :node 31 :decl 1238)
(assumption 15 :kind trusted :node 31 :decl 1238)
(assumption 16 :kind trusted :node 31 :decl 1238)
(assumption 17 :kind trusted :node 31 :decl 1238)
(assumption 18 :kind trusted :node 31 :decl 1238)
(assumption 19 :kind trusted :node 31 :decl 1238)
(assumption 20 :kind length_bound :node 32)
