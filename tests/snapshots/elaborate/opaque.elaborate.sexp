(SortDecl fun_28key_3a_20thread_29_3a_20integer$opaque)
(RecordDecl elaborate.opaque.Inventory$ elaborate.opaque.Inventory$mk
  [(VarDecl elaborate.opaque.Inventory$.gold int)
   (VarDecl elaborate.opaque.Inventory$.items fun_28key_3a_20thread_29_3a_20integer$opaque)])
(SortDecl thread$opaque)
(SortDecl Seq$thread$opaque)
(FunDecl Seq$thread$opaque.len [(VarDecl x1 Seq$thread$opaque)] int)
(FunDecl Seq$thread$opaque.at [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 int)] thread$opaque)
(FunDecl Seq$thread$opaque.empty [] Seq$thread$opaque)
(FunDecl Seq$thread$opaque.push
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 thread$opaque)]
  Seq$thread$opaque)
(FunDecl Seq$thread$opaque.update
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 int) (VarDecl x3 thread$opaque)]
  Seq$thread$opaque)
(FunDecl Seq$thread$opaque.sub
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 int) (VarDecl x3 int)]
  Seq$thread$opaque)
(FunDecl Seq$thread$opaque.concat
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 Seq$thread$opaque)]
  Seq$thread$opaque)
(FunDecl Seq$thread$opaque.count [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 thread$opaque)] int)
(FunDecl Seq$thread$opaque.perm
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 Seq$thread$opaque)]
  bool)
(FunDecl Seq$thread$opaque.equal
  [(VarDecl x1 Seq$thread$opaque) (VarDecl x2 Seq$thread$opaque)]
  bool)
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$thread$opaque.len [(Var s)]))))
(Axiom (BinOp == (App Seq$thread$opaque.len [(App Seq$thread$opaque.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl v thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$thread$opaque.len [(App Seq$thread$opaque.push [(Var s) (Var v)])])
      (BinOp + (App Seq$thread$opaque.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl v thread$opaque) (VarDecl i int)]
    [(Trigger
       [(App Seq$thread$opaque.at [(App Seq$thread$opaque.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$thread$opaque.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$thread$opaque.at [(App Seq$thread$opaque.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$thread$opaque.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$thread$opaque.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl i int) (VarDecl v thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$thread$opaque.len [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)])])
      (App Seq$thread$opaque.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl i int) (VarDecl v thread$opaque) (VarDecl j int)]
    [(Trigger
       [(App Seq$thread$opaque.at
          [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$thread$opaque.len [(Var s)])))
      (BinOp ==
        (App Seq$thread$opaque.at
          [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite (BinOp == (Var j) (Var i)) (Var v) (App Seq$thread$opaque.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$thread$opaque.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$thread$opaque.len [(Var s)]))))
      (BinOp ==
        (App Seq$thread$opaque.len [(App Seq$thread$opaque.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger
       [(App Seq$thread$opaque.at
          [(App Seq$thread$opaque.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$thread$opaque.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$thread$opaque.at [(App Seq$thread$opaque.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$thread$opaque.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$thread$opaque.len [(App Seq$thread$opaque.concat [(Var a) (Var b)])])
      (BinOp + (App Seq$thread$opaque.len [(Var a)]) (App Seq$thread$opaque.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque) (VarDecl k int)]
    [(Trigger
       [(App Seq$thread$opaque.at [(App Seq$thread$opaque.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <=
        (Var k)
        (BinOp + (App Seq$thread$opaque.len [(Var a)]) (App Seq$thread$opaque.len [(Var b)])))
      (BinOp ==
        (App Seq$thread$opaque.at [(App Seq$thread$opaque.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$thread$opaque.len [(Var a)]))
          (App Seq$thread$opaque.at [(Var a) (Var k)])
          (App Seq$thread$opaque.at
            [(Var b) (BinOp - (Var k) (App Seq$thread$opaque.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$thread$opaque.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp == (App Seq$thread$opaque.len [(Var a)]) (App Seq$thread$opaque.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$thread$opaque.at [(Var a) (Var k)])])
           (Trigger [(App Seq$thread$opaque.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$thread$opaque.len [(Var a)])))
            (BinOp ==
              (App Seq$thread$opaque.at [(Var a) (Var k)])
              (App Seq$thread$opaque.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$thread$opaque.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.count [(App Seq$thread$opaque.empty []) (Var x)])])]
    (BinOp == (App Seq$thread$opaque.count [(App Seq$thread$opaque.empty []) (Var x)]) (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl v thread$opaque) (VarDecl x thread$opaque)]
    [(Trigger
       [(App Seq$thread$opaque.count [(App Seq$thread$opaque.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$thread$opaque.count [(App Seq$thread$opaque.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$thread$opaque.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque)
     (VarDecl i int)
     (VarDecl v thread$opaque)
     (VarDecl x thread$opaque)]
    [(Trigger
       [(App Seq$thread$opaque.count
          [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$thread$opaque.len [(Var s)])))
      (BinOp ==
        (App Seq$thread$opaque.count
          [(App Seq$thread$opaque.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$thread$opaque.count [(Var s) (Var x)])
            (Ite (BinOp == (App Seq$thread$opaque.at [(Var s) (Var i)]) (Var x)) (Int 1) (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque) (VarDecl x thread$opaque)]
    [(Trigger
       [(App Seq$thread$opaque.count [(App Seq$thread$opaque.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$thread$opaque.count [(App Seq$thread$opaque.concat [(Var a) (Var b)]) (Var x)])
      (BinOp +
        (App Seq$thread$opaque.count [(Var a) (Var x)])
        (App Seq$thread$opaque.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl x thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$thread$opaque.count [(Var s) (Var x)]))
      (BinOp <=
        (App Seq$thread$opaque.count [(Var s) (Var x)])
        (App Seq$thread$opaque.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$thread$opaque) (VarDecl x thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$thread$opaque.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$thread$opaque.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and
            (BinOp <= (Int 1) (Var i))
            (BinOp <= (Var i) (App Seq$thread$opaque.len [(Var s)])))
          (BinOp == (App Seq$thread$opaque.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$thread$opaque) (VarDecl b Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$opaque.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$thread$opaque.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x thread$opaque)]
        [(Trigger [(App Seq$thread$opaque.count [(Var a) (Var x)])])
         (Trigger [(App Seq$thread$opaque.count [(Var b) (Var x)])])]
        (BinOp ==
          (App Seq$thread$opaque.count [(Var a) (Var x)])
          (App Seq$thread$opaque.count [(Var b) (Var x)]))))))
(SortDecl elaborate.opaque.Node$opaque)
(RecordDecl float64$ float64$mk [(VarDecl float64$.bits int)])
(SortDecl _31$opaque)
(SortDecl float64$opaque)
(FunDecl elaborate.opaque.Inventory$wf [(VarDecl v elaborate.opaque.Inventory$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.opaque.Inventory$)]
    [(Trigger [(App elaborate.opaque.Inventory$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.opaque.Inventory$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.opaque.Inventory$.gold (Var v)))
        (BinOp <= (Field elaborate.opaque.Inventory$.gold (Var v)) (Int 9007199254740992))))))
(FunDecl Seq$thread$wf [(VarDecl v Seq$thread$opaque)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$thread$opaque)]
    [(Trigger [(App Seq$thread$wf [(Var v)])])]
    (BinOp ==
      (App Seq$thread$wf [(Var v)])
      (BinOp <= (App Seq$thread$opaque.len [(Var v)]) (Int 9007199254740991)))))
(FunDecl float64$wf [(VarDecl v float64$)] bool)
(Axiom
  (Forall
    [(VarDecl v float64$)]
    [(Trigger [(App float64$wf [(Var v)])])]
    (BinOp ==
      (App float64$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field float64$.bits (Var v)))
        (BinOp <= (Field float64$.bits (Var v)) (Int 9007199254740992))))))
(FunDecl float64$opaque$1.5 [] float64$opaque)
(FunDecl float64$opaque$1e3 [] float64$opaque)

(Unit total$5 linear
  [(VarDecl inv$6 elaborate.opaque.Inventory$)
   (VarDecl keys$7 Seq$thread$opaque)
   (VarDecl node$8 elaborate.opaque.Node$opaque)
   (VarDecl f$9 float64$)
   (VarDecl one$10 _31$opaque)
   (VarDecl result$11 int)
   (VarDecl half$12 float64$opaque)
   (VarDecl again$13 float64$opaque)
   (VarDecl big$14 float64$opaque)
   (VarDecl n$15 int)
   (VarDecl $t1 int)]
  [(Assume 1 (App elaborate.opaque.Inventory$wf [(Var inv$6)]))
   (Assume 2 (App Seq$thread$wf [(Var keys$7)]))
   (Assume 3 (Bool true))
   (Assume 4 (App float64$wf [(Var f$9)]))
   (Assume 5 (Bool true))
   (Assume 6
     (BinOp and
       (BinOp <= (Int 0) (Field elaborate.opaque.Inventory$.gold (Var inv$6)))
       (BinOp <= (Field elaborate.opaque.Inventory$.gold (Var inv$6)) (Int 1000))))
   (Block body
     [(Assign half$12 (App float64$opaque$1.5 []))
      (Assign again$13 (App float64$opaque$1.5 []))
      (Assign big$14 (App float64$opaque$1e3 []))
      (Assign n$15 (Int 0))
      (Branch
        (BinOp > (App Seq$thread$opaque.len [(Var keys$7)]) (Int 0))
        [(Check 1
           (BinOp and
             (BinOp <= (Int 1) (Int 1))
             (BinOp <= (Int 1) (App Seq$thread$opaque.len [(Var keys$7)]))))
         (Havoc $t1)
         (Assume 7
           (BinOp and
             (BinOp <= (Int -9007199254740992) (Var $t1))
             (BinOp <= (Var $t1) (Int 9007199254740992))))
         (Assume 8 (Bool true))
         (Assume 9 (BinOp and (BinOp <= (Int 0) (Var $t1)) (BinOp <= (Var $t1) (Int 100))))
         (Assign n$15 (Var $t1))]
        [])
      (Check 2
        (BinOp and
          (BinOp <=
            (Int -9007199254740992)
            (BinOp + (Field elaborate.opaque.Inventory$.gold (Var inv$6)) (Var n$15)))
          (BinOp <=
            (BinOp + (Field elaborate.opaque.Inventory$.gold (Var inv$6)) (Var n$15))
            (Int 9007199254740992))))
      (Assign result$11 (BinOp + (Field elaborate.opaque.Inventory$.gold (Var inv$6)) (Var n$15)))
      (Exit body)
      (Check 3 (Bool false))])])

(obligation 1 :kind index :node 95)
(obligation 2 :kind range :node 105)
(obligation 3 :kind missing_return :node 108)

(assumption 1 :kind boundary :node 69 :decl 108)
(assumption 2 :kind boundary :node 70 :decl 108)
(assumption 3 :kind boundary :node 71 :decl 108)
(assumption 4 :kind boundary :node 72 :decl 108)
(assumption 5 :kind boundary :node 73 :decl 108)
(assumption 6 :kind trusted :node 65 :decl 108)
(assumption 7 :kind trusted :node 96 :decl 41)
(assumption 8 :kind boundary :node 96 :decl 41)
(assumption 9 :kind trusted :node 96 :decl 41)
