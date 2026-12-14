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
(FunDecl string$lit$s [] Seq$int)
(Axiom
  (BinOp and
    (BinOp == (App Seq$int.len [(App string$lit$s [])]) (Int 1))
    (BinOp == (App Seq$int.at [(App string$lit$s []) (Int 1)]) (Int 115))))
(FunDecl string$lit$_25d [] Seq$int)
(Axiom
  (BinOp and
    (BinOp == (App Seq$int.len [(App string$lit$_25d [])]) (Int 2))
    (BinOp and
      (BinOp == (App Seq$int.at [(App string$lit$_25d []) (Int 1)]) (Int 37))
      (BinOp == (App Seq$int.at [(App string$lit$_25d []) (Int 2)]) (Int 100)))))
(FunDecl string$lit$_23 [] Seq$int)
(Axiom
  (BinOp and
    (BinOp == (App Seq$int.len [(App string$lit$_23 [])]) (Int 1))
    (BinOp == (App Seq$int.at [(App string$lit$_23 []) (Int 1)]) (Int 35))))

(Unit show$1 linear
  [(VarDecl n$2 int)
   (VarDecl result$3 Seq$int)
   (VarDecl $t1 Seq$int)
   (VarDecl $t2 Seq$int)
   (VarDecl $t3 Seq$int)]
  [(Assume 1
     (BinOp and
       (BinOp <= (Int -9007199254740992) (Var n$2))
       (BinOp <= (Var n$2) (Int 9007199254740992))))
   (Block body
     [(Check 1 (BinOp and (BinOp <= (Int 0) (Var n$2)) (BinOp <= (Var n$2) (Int 255))))
      (Check 2 (BinOp and (BinOp <= (Int 0) (Int 65)) (BinOp <= (Int 65) (Int 255))))
      (Assume 2 (Bool true))
      (Assume 3 (Bool true))
      (Havoc $t1)
      (Assume 4 (App string$wf [(Var $t1)]))
      (Havoc $t2)
      (Assume 5 (App string$wf [(Var $t2)]))
      (Havoc $t3)
      (Assume 6 (App string$wf [(Var $t3)]))
      (Assume 7
        (BinOp <= (App Seq$int.len [(App Seq$int.concat [(Var $t2) (Var $t3)])]) (Int 2147483391)))
      (Assume 8
        (BinOp <=
          (App Seq$int.len
            [(App Seq$int.concat [(Var $t1) (App Seq$int.concat [(Var $t2) (Var $t3)])])])
          (Int 2147483391)))
      (Assume 9
        (BinOp <=
          (App Seq$int.len
            [(App Seq$int.concat
               [(App string$lit$s [])
                (App Seq$int.concat [(Var $t1) (App Seq$int.concat [(Var $t2) (Var $t3)])])])])
          (Int 2147483391)))
      (Assume 10
        (BinOp <=
          (App Seq$int.len
            [(App Seq$int.concat
               [(App Seq$int.push [(App Seq$int.push [(App Seq$int.empty []) (Var n$2)]) (Int 65)])
                (App Seq$int.concat
                  [(App string$lit$s [])
                   (App Seq$int.concat [(Var $t1) (App Seq$int.concat [(Var $t2) (Var $t3)])])])])])
          (Int 2147483391)))
      (Assign result$3
        (App Seq$int.concat
          [(App Seq$int.push [(App Seq$int.push [(App Seq$int.empty []) (Var n$2)]) (Int 65)])
           (App Seq$int.concat
             [(App string$lit$s [])
              (App Seq$int.concat [(Var $t1) (App Seq$int.concat [(Var $t2) (Var $t3)])])])]))
      (Exit body)
      (Check 3 (Bool false))])])

(obligation 1 :kind byte :node 10)
(obligation 2 :kind byte :node 11)
(obligation 3 :kind missing_return :node 35)

(assumption 1 :kind trusted :node 6 :decl 35)
(assumption 2 :kind stdlib :node 12)
(assumption 3 :kind stdlib :node 15)
(assumption 4 :kind stdlib :node 21)
(assumption 5 :kind stdlib :node 24)
(assumption 6 :kind stdlib :node 27)
(assumption 7 :kind length_bound :node 29)
(assumption 8 :kind length_bound :node 30)
(assumption 9 :kind length_bound :node 31)
(assumption 10 :kind length_bound :node 32)
