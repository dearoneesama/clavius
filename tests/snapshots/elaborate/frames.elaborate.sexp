(RecordDecl elaborate.frames.Q$ elaborate.frames.Q$mk
  [(VarDecl elaborate.frames.Q$.on bool) (VarDecl elaborate.frames.Q$.n int)])
(RecordDecl elaborate.frames.P$ elaborate.frames.P$mk
  [(VarDecl elaborate.frames.P$.x int) (VarDecl elaborate.frames.P$.q elaborate.frames.Q$)])
(SortDecl Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.len [(VarDecl x1 Seq$elaborate.frames.P$)] int)
(FunDecl Seq$elaborate.frames.P$.at
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 int)]
  elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.empty [] Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.push
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 elaborate.frames.P$)]
  Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.update
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 int) (VarDecl x3 elaborate.frames.P$)]
  Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.sub
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 int) (VarDecl x3 int)]
  Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.concat
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 Seq$elaborate.frames.P$)]
  Seq$elaborate.frames.P$)
(FunDecl Seq$elaborate.frames.P$.count
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 elaborate.frames.P$)]
  int)
(FunDecl Seq$elaborate.frames.P$.perm
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 Seq$elaborate.frames.P$)]
  bool)
(FunDecl Seq$elaborate.frames.P$.equal
  [(VarDecl x1 Seq$elaborate.frames.P$) (VarDecl x2 Seq$elaborate.frames.P$)]
  bool)
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.len [(Var s)])])]
    (BinOp <= (Int 0) (App Seq$elaborate.frames.P$.len [(Var s)]))))
(Axiom
  (BinOp == (App Seq$elaborate.frames.P$.len [(App Seq$elaborate.frames.P$.empty [])]) (Int 0)))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl v elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.len [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)])])
      (BinOp + (App Seq$elaborate.frames.P$.len [(Var s)]) (Int 1)))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl v elaborate.frames.P$) (VarDecl i int)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)]) (Var i)])])]
    (BinOp =>
      (BinOp <= (Var i) (BinOp + (App Seq$elaborate.frames.P$.len [(Var s)]) (Int 1)))
      (BinOp ==
        (App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)]) (Var i)])
        (Ite
          (BinOp == (Var i) (BinOp + (App Seq$elaborate.frames.P$.len [(Var s)]) (Int 1)))
          (Var v)
          (App Seq$elaborate.frames.P$.at [(Var s) (Var i)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl i int) (VarDecl v elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.len
        [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)])])
      (App Seq$elaborate.frames.P$.len [(Var s)]))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$)
     (VarDecl i int)
     (VarDecl v elaborate.frames.P$)
     (VarDecl j int)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)]) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$elaborate.frames.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)]) (Var j)])
        (Ite
          (BinOp == (Var j) (Var i))
          (Var v)
          (App Seq$elaborate.frames.P$.at [(Var s) (Var j)]))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl i int) (VarDecl j int)]
    [(Trigger [(App Seq$elaborate.frames.P$.sub [(Var s) (Var i) (Var j)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp and
          (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
          (BinOp <= (Var j) (App Seq$elaborate.frames.P$.len [(Var s)]))))
      (BinOp ==
        (App Seq$elaborate.frames.P$.len
          [(App Seq$elaborate.frames.P$.sub [(Var s) (Var i) (Var j)])])
        (BinOp + (BinOp - (Var j) (Var i)) (Int 1))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl i int) (VarDecl j int) (VarDecl k int)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])])]
    (BinOp =>
      (BinOp and
        (BinOp and
          (BinOp <= (Int 1) (Var i))
          (BinOp and
            (BinOp <= (Var i) (BinOp + (Var j) (Int 1)))
            (BinOp <= (Var j) (App Seq$elaborate.frames.P$.len [(Var s)]))))
        (BinOp and
          (BinOp <= (Int 1) (Var k))
          (BinOp <= (Var k) (BinOp + (BinOp - (Var j) (Var i)) (Int 1)))))
      (BinOp ==
        (App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.sub [(Var s) (Var i) (Var j)]) (Var k)])
        (App Seq$elaborate.frames.P$.at [(Var s) (BinOp - (BinOp + (Var i) (Var k)) (Int 1))])))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$) (VarDecl b Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.len [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)])])
      (BinOp +
        (App Seq$elaborate.frames.P$.len [(Var a)])
        (App Seq$elaborate.frames.P$.len [(Var b)])))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$) (VarDecl b Seq$elaborate.frames.P$) (VarDecl k int)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)]) (Var k)])])]
    (BinOp =>
      (BinOp <=
        (Var k)
        (BinOp +
          (App Seq$elaborate.frames.P$.len [(Var a)])
          (App Seq$elaborate.frames.P$.len [(Var b)])))
      (BinOp ==
        (App Seq$elaborate.frames.P$.at
          [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)]) (Var k)])
        (Ite
          (BinOp <= (Var k) (App Seq$elaborate.frames.P$.len [(Var a)]))
          (App Seq$elaborate.frames.P$.at [(Var a) (Var k)])
          (App Seq$elaborate.frames.P$.at
            [(Var b) (BinOp - (Var k) (App Seq$elaborate.frames.P$.len [(Var a)]))]))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$) (VarDecl b Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.equal [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.equal [(Var a) (Var b)])
      (BinOp and
        (BinOp ==
          (App Seq$elaborate.frames.P$.len [(Var a)])
          (App Seq$elaborate.frames.P$.len [(Var b)]))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$elaborate.frames.P$.at [(Var a) (Var k)])])
           (Trigger [(App Seq$elaborate.frames.P$.at [(Var b) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$elaborate.frames.P$.len [(Var a)])))
            (BinOp ==
              (App Seq$elaborate.frames.P$.at [(Var a) (Var k)])
              (App Seq$elaborate.frames.P$.at [(Var b) (Var k)]))))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$) (VarDecl b Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.equal [(Var a) (Var b)])])]
    (BinOp => (App Seq$elaborate.frames.P$.equal [(Var a) (Var b)]) (BinOp == (Var a) (Var b)))))
(Axiom
  (Forall
    [(VarDecl x elaborate.frames.P$)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.count [(App Seq$elaborate.frames.P$.empty []) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.count [(App Seq$elaborate.frames.P$.empty []) (Var x)])
      (Int 0))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$)
     (VarDecl v elaborate.frames.P$)
     (VarDecl x elaborate.frames.P$)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.count
          [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)]) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.count
        [(App Seq$elaborate.frames.P$.push [(Var s) (Var v)]) (Var x)])
      (BinOp +
        (App Seq$elaborate.frames.P$.count [(Var s) (Var x)])
        (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0))))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$)
     (VarDecl i int)
     (VarDecl v elaborate.frames.P$)
     (VarDecl x elaborate.frames.P$)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.count
          [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)]) (Var x)])])]
    (BinOp =>
      (BinOp and
        (BinOp <= (Int 1) (Var i))
        (BinOp <= (Var i) (App Seq$elaborate.frames.P$.len [(Var s)])))
      (BinOp ==
        (App Seq$elaborate.frames.P$.count
          [(App Seq$elaborate.frames.P$.update [(Var s) (Var i) (Var v)]) (Var x)])
        (BinOp +
          (BinOp -
            (App Seq$elaborate.frames.P$.count [(Var s) (Var x)])
            (Ite
              (BinOp == (App Seq$elaborate.frames.P$.at [(Var s) (Var i)]) (Var x))
              (Int 1)
              (Int 0)))
          (Ite (BinOp == (Var v) (Var x)) (Int 1) (Int 0)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$)
     (VarDecl b Seq$elaborate.frames.P$)
     (VarDecl x elaborate.frames.P$)]
    [(Trigger
       [(App Seq$elaborate.frames.P$.count
          [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)]) (Var x)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.count
        [(App Seq$elaborate.frames.P$.concat [(Var a) (Var b)]) (Var x)])
      (BinOp +
        (App Seq$elaborate.frames.P$.count [(Var a) (Var x)])
        (App Seq$elaborate.frames.P$.count [(Var b) (Var x)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl x elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.count [(Var s) (Var x)])])]
    (BinOp and
      (BinOp <= (Int 0) (App Seq$elaborate.frames.P$.count [(Var s) (Var x)]))
      (BinOp <=
        (App Seq$elaborate.frames.P$.count [(Var s) (Var x)])
        (App Seq$elaborate.frames.P$.len [(Var s)])))))
(Axiom
  (Forall
    [(VarDecl s Seq$elaborate.frames.P$) (VarDecl x elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.count [(Var s) (Var x)])])]
    (BinOp ==
      (BinOp <= (Int 1) (App Seq$elaborate.frames.P$.count [(Var s) (Var x)]))
      (Exists
        [(VarDecl i int)]
        [(Trigger [(App Seq$elaborate.frames.P$.at [(Var s) (Var i)])])]
        (BinOp and
          (BinOp and
            (BinOp <= (Int 1) (Var i))
            (BinOp <= (Var i) (App Seq$elaborate.frames.P$.len [(Var s)])))
          (BinOp == (App Seq$elaborate.frames.P$.at [(Var s) (Var i)]) (Var x)))))))
(Axiom
  (Forall
    [(VarDecl a Seq$elaborate.frames.P$) (VarDecl b Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$.perm [(Var a) (Var b)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$.perm [(Var a) (Var b)])
      (Forall
        [(VarDecl x elaborate.frames.P$)]
        [(Trigger [(App Seq$elaborate.frames.P$.count [(Var a) (Var x)])])
         (Trigger [(App Seq$elaborate.frames.P$.count [(Var b) (Var x)])])]
        (BinOp ==
          (App Seq$elaborate.frames.P$.count [(Var a) (Var x)])
          (App Seq$elaborate.frames.P$.count [(Var b) (Var x)]))))))
(FunDecl elaborate.frames.Q$wf [(VarDecl v elaborate.frames.Q$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.frames.Q$)]
    [(Trigger [(App elaborate.frames.Q$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.frames.Q$wf [(Var v)])
      (BinOp and
        (BinOp <= (Int -9007199254740992) (Field elaborate.frames.Q$.n (Var v)))
        (BinOp <= (Field elaborate.frames.Q$.n (Var v)) (Int 9007199254740992))))))
(FunDecl elaborate.frames.P$wf [(VarDecl v elaborate.frames.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v elaborate.frames.P$)]
    [(Trigger [(App elaborate.frames.P$wf [(Var v)])])]
    (BinOp ==
      (App elaborate.frames.P$wf [(Var v)])
      (BinOp and
        (BinOp and
          (BinOp <= (Int -9007199254740992) (Field elaborate.frames.P$.x (Var v)))
          (BinOp <= (Field elaborate.frames.P$.x (Var v)) (Int 9007199254740992)))
        (App elaborate.frames.Q$wf [(Field elaborate.frames.P$.q (Var v))])))))
(FunDecl Seq$elaborate.frames.P$wf [(VarDecl v Seq$elaborate.frames.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$wf [(Var v)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$wf [(Var v)])
      (BinOp and
        (BinOp <= (App Seq$elaborate.frames.P$.len [(Var v)]) (Int 9007199254740991))
        (Forall
          [(VarDecl k int)]
          [(Trigger [(App Seq$elaborate.frames.P$.at [(Var v) (Var k)])])]
          (BinOp =>
            (BinOp and
              (BinOp <= (Int 1) (Var k))
              (BinOp <= (Var k) (App Seq$elaborate.frames.P$.len [(Var v)])))
            (App elaborate.frames.P$wf [(App Seq$elaborate.frames.P$.at [(Var v) (Var k)])])))))))
(FunDecl Seq$elaborate.frames.P$gwf [(VarDecl v Seq$elaborate.frames.P$)] bool)
(Axiom
  (Forall
    [(VarDecl v Seq$elaborate.frames.P$)]
    [(Trigger [(App Seq$elaborate.frames.P$gwf [(Var v)])])]
    (BinOp ==
      (App Seq$elaborate.frames.P$gwf [(Var v)])
      (Forall
        [(VarDecl k int)]
        [(Trigger [(App Seq$elaborate.frames.P$.at [(Var v) (Var k)])])]
        (BinOp =>
          (BinOp and
            (BinOp <= (Int 1) (Var k))
            (BinOp <= (Var k) (App Seq$elaborate.frames.P$.len [(Var v)])))
          (App elaborate.frames.P$wf [(App Seq$elaborate.frames.P$.at [(Var v) (Var k)])]))))))

(Unit f$1 linear
  [(VarDecl ps$2 Seq$elaborate.frames.P$)
   (VarDecl $t1 Seq$elaborate.frames.P$)
   (VarDecl i$3 int)
   (VarDecl $t2 Seq$elaborate.frames.P$)
   (VarDecl i$4 int)
   (VarDecl $t3 Seq$elaborate.frames.P$)
   (VarDecl i$5 int)
   (VarDecl $t4 Seq$elaborate.frames.P$)]
  [(Assume 1 (App Seq$elaborate.frames.P$wf [(Var ps$2)]))
   (Assign $t1 (Var ps$2))
   (Block body
     [(Branch
        (BinOp <= (Int 1) (Int 2))
        [(Check 1
           (BinOp and
             (BinOp <= (Int -9007199254740992) (BinOp + (Int 2) (Int 1)))
             (BinOp <= (BinOp + (Int 2) (Int 1)) (Int 9007199254740992))))
         (Assign i$3 (Int 1))
         (Check 2
           (BinOp and (BinOp <= (Int 1) (Var i$3)) (BinOp <= (Var i$3) (BinOp + (Int 2) (Int 1)))))
         (Assign $t2 (Var ps$2))
         (Check 3
           (BinOp ==
             (App Seq$elaborate.frames.P$.len [(Var ps$2)])
             (App Seq$elaborate.frames.P$.len [(Var $t2)])))
         (Check 4
           (Forall
             [(VarDecl k$frame int)]
             [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
             (BinOp =>
               (BinOp and
                 (BinOp <= (Int 1) (Var k$frame))
                 (BinOp and
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t2)]))))
               (BinOp and
                 (BinOp ==
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))
                 (BinOp ==
                   (Field elaborate.frames.Q$.n
                     (Field elaborate.frames.P$.q
                       (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])))
                   (Field elaborate.frames.Q$.n
                     (Field elaborate.frames.P$.q
                       (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)]))))))))
         (Check 5
           (Forall
             [(VarDecl k$frame int)]
             [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
             (BinOp =>
               (BinOp and
                 (BinOp <= (Int 1) (Var k$frame))
                 (BinOp and
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (BinOp <= (Var i$3) (Var k$frame))))
               (BinOp ==
                 (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                 (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))))
         (Block loop$1
           [(Havoc i$3)
            (Assume 2
              (BinOp and
                (BinOp <= (Int 1) (Var i$3))
                (BinOp <= (Var i$3) (BinOp + (Int 2) (Int 1)))))
            (Havoc ps$2)
            (Assume 3 (App Seq$elaborate.frames.P$wf [(Var ps$2)]))
            (Assume 4
              (BinOp ==
                (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                (App Seq$elaborate.frames.P$.len [(Var $t2)])))
            (Assume 5
              (Forall
                [(VarDecl k$frame int)]
                [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                (BinOp =>
                  (BinOp and
                    (BinOp <= (Int 1) (Var k$frame))
                    (BinOp and
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t2)]))))
                  (BinOp and
                    (BinOp ==
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))
                    (BinOp ==
                      (Field elaborate.frames.Q$.n
                        (Field elaborate.frames.P$.q
                          (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])))
                      (Field elaborate.frames.Q$.n
                        (Field elaborate.frames.P$.q
                          (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)]))))))))
            (Assume 6
              (Forall
                [(VarDecl k$frame int)]
                [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                (BinOp =>
                  (BinOp and
                    (BinOp <= (Int 1) (Var k$frame))
                    (BinOp and
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                      (BinOp <= (Var i$3) (Var k$frame))))
                  (BinOp ==
                    (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                    (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))))
            (Branch
              (BinOp <= (Var i$3) (Int 2))
              [(Check 6
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$3))
                   (BinOp <= (Var i$3) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))))
               (Assign ps$2
                 (App Seq$elaborate.frames.P$.update
                   [(Var ps$2)
                    (Var i$3)
                    (With elaborate.frames.P$.q
                      (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var i$3)])
                      (With elaborate.frames.Q$.on
                        (Field elaborate.frames.P$.q
                          (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var i$3)]))
                        (Bool true)))]))
               (Assign i$3 (BinOp + (Var i$3) (Int 1)))
               (Check 7
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$3))
                   (BinOp <= (Var i$3) (BinOp + (Int 2) (Int 1)))))
               (Check 8
                 (BinOp ==
                   (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                   (App Seq$elaborate.frames.P$.len [(Var $t2)])))
               (Check 9
                 (Forall
                   [(VarDecl k$frame int)]
                   [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                   (BinOp =>
                     (BinOp and
                       (BinOp <= (Int 1) (Var k$frame))
                       (BinOp and
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t2)]))))
                     (BinOp and
                       (BinOp ==
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))
                       (BinOp ==
                         (Field elaborate.frames.Q$.n
                           (Field elaborate.frames.P$.q
                             (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])))
                         (Field elaborate.frames.Q$.n
                           (Field elaborate.frames.P$.q
                             (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)]))))))))
               (Check 10
                 (Forall
                   [(VarDecl k$frame int)]
                   [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                   (BinOp =>
                     (BinOp and
                       (BinOp <= (Int 1) (Var k$frame))
                       (BinOp and
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                         (BinOp <= (Var i$3) (Var k$frame))))
                     (BinOp ==
                       (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                       (App Seq$elaborate.frames.P$.at [(Var $t2) (Var k$frame)])))))
               (Assume 7 (Bool false))]
              [])])]
        [])
      (Branch
        (BinOp <= (Int 1) (Int 2))
        [(Check 11
           (BinOp and
             (BinOp <= (Int -9007199254740992) (BinOp + (Int 2) (Int 1)))
             (BinOp <= (BinOp + (Int 2) (Int 1)) (Int 9007199254740992))))
         (Assign i$4 (Int 1))
         (Check 12
           (BinOp and (BinOp <= (Int 1) (Var i$4)) (BinOp <= (Var i$4) (BinOp + (Int 2) (Int 1)))))
         (Assign $t3 (Var ps$2))
         (Check 13
           (BinOp and
             (BinOp >=
               (App Seq$elaborate.frames.P$.len [(Var ps$2)])
               (App Seq$elaborate.frames.P$.len [(Var $t3)]))
             (Forall
               [(VarDecl k$frame int)]
               [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
               (BinOp =>
                 (BinOp and
                   (BinOp <= (Int 1) (Var k$frame))
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)])))
                 (BinOp ==
                   (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                   (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)]))))))
         (Check 14
           (Forall
             [(VarDecl k$frame int)]
             [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
             (BinOp =>
               (BinOp and
                 (BinOp <= (Int 1) (Var k$frame))
                 (BinOp and
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)]))))
               (BinOp and
                 (BinOp ==
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))
                 (BinOp ==
                   (Field elaborate.frames.P$.q
                     (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                   (Field elaborate.frames.P$.q
                     (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))))))
         (Check 15
           (BinOp ==
             (BinOp *
               (Int 1)
               (BinOp -
                 (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                 (App Seq$elaborate.frames.P$.len [(Var $t3)])))
             (BinOp * (Int 1) (BinOp - (Var i$4) (Int 1)))))
         (Block loop$2
           [(Havoc i$4)
            (Assume 8
              (BinOp and
                (BinOp <= (Int 1) (Var i$4))
                (BinOp <= (Var i$4) (BinOp + (Int 2) (Int 1)))))
            (Havoc ps$2)
            (Assume 9 (App Seq$elaborate.frames.P$wf [(Var ps$2)]))
            (Assume 10
              (BinOp and
                (BinOp >=
                  (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                  (App Seq$elaborate.frames.P$.len [(Var $t3)]))
                (Forall
                  [(VarDecl k$frame int)]
                  [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                  (BinOp =>
                    (BinOp and
                      (BinOp <= (Int 1) (Var k$frame))
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)])))
                    (BinOp ==
                      (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                      (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)]))))))
            (Assume 11
              (Forall
                [(VarDecl k$frame int)]
                [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                (BinOp =>
                  (BinOp and
                    (BinOp <= (Int 1) (Var k$frame))
                    (BinOp and
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)]))))
                  (BinOp and
                    (BinOp ==
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))
                    (BinOp ==
                      (Field elaborate.frames.P$.q
                        (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                      (Field elaborate.frames.P$.q
                        (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))))))
            (Assume 12
              (BinOp ==
                (BinOp *
                  (Int 1)
                  (BinOp -
                    (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                    (App Seq$elaborate.frames.P$.len [(Var $t3)])))
                (BinOp * (Int 1) (BinOp - (Var i$4) (Int 1)))))
            (Branch
              (BinOp <= (Var i$4) (Int 2))
              [(Check 16
                 (BinOp and
                   (BinOp <=
                     (Int -9007199254740992)
                     (BinOp + (App Seq$elaborate.frames.P$.len [(Var ps$2)]) (Int 1)))
                   (BinOp <=
                     (BinOp + (App Seq$elaborate.frames.P$.len [(Var ps$2)]) (Int 1))
                     (Int 9007199254740992))))
               (Assume 13
                 (BinOp <=
                   (App Seq$elaborate.frames.P$.len
                     [(App Seq$elaborate.frames.P$.push
                        [(Var ps$2)
                         (App elaborate.frames.P$mk
                           [(Var i$4) (App elaborate.frames.Q$mk [(Bool false) (Int 0)])])])])
                   (Int 9007199254740991)))
               (Assign ps$2
                 (App Seq$elaborate.frames.P$.push
                   [(Var ps$2)
                    (App elaborate.frames.P$mk
                      [(Var i$4) (App elaborate.frames.Q$mk [(Bool false) (Int 0)])])]))
               (Assign i$4 (BinOp + (Var i$4) (Int 1)))
               (Check 17
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$4))
                   (BinOp <= (Var i$4) (BinOp + (Int 2) (Int 1)))))
               (Check 18
                 (BinOp and
                   (BinOp >=
                     (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                     (App Seq$elaborate.frames.P$.len [(Var $t3)]))
                   (Forall
                     [(VarDecl k$frame int)]
                     [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                     (BinOp =>
                       (BinOp and
                         (BinOp <= (Int 1) (Var k$frame))
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)])))
                       (BinOp ==
                         (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                         (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)]))))))
               (Check 19
                 (Forall
                   [(VarDecl k$frame int)]
                   [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                   (BinOp =>
                     (BinOp and
                       (BinOp <= (Int 1) (Var k$frame))
                       (BinOp and
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t3)]))))
                     (BinOp and
                       (BinOp ==
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))
                       (BinOp ==
                         (Field elaborate.frames.P$.q
                           (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                         (Field elaborate.frames.P$.q
                           (App Seq$elaborate.frames.P$.at [(Var $t3) (Var k$frame)])))))))
               (Check 20
                 (BinOp ==
                   (BinOp *
                     (Int 1)
                     (BinOp -
                       (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                       (App Seq$elaborate.frames.P$.len [(Var $t3)])))
                   (BinOp * (Int 1) (BinOp - (Var i$4) (Int 1)))))
               (Assume 14 (Bool false))]
              [])])]
        [])
      (Branch
        (BinOp <= (Int 1) (Int 2))
        [(Check 21
           (BinOp and
             (BinOp <= (Int -9007199254740992) (BinOp + (Int 2) (Int 1)))
             (BinOp <= (BinOp + (Int 2) (Int 1)) (Int 9007199254740992))))
         (Assign i$5 (Int 1))
         (Check 22
           (BinOp and (BinOp <= (Int 1) (Var i$5)) (BinOp <= (Var i$5) (BinOp + (Int 2) (Int 1)))))
         (Assign $t4 (Var ps$2))
         (Check 23
           (BinOp and
             (BinOp >=
               (App Seq$elaborate.frames.P$.len [(Var $t4)])
               (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
             (Forall
               [(VarDecl k$frame int)]
               [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
               (BinOp =>
                 (BinOp and
                   (BinOp <= (Int 1) (Var k$frame))
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)])))
                 (BinOp ==
                   (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                   (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)]))))))
         (Check 24
           (Forall
             [(VarDecl k$frame int)]
             [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
             (BinOp =>
               (BinOp and
                 (BinOp <= (Int 1) (Var k$frame))
                 (BinOp and
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t4)]))))
               (BinOp and
                 (BinOp ==
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                   (Field elaborate.frames.P$.x
                     (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))
                 (BinOp ==
                   (Field elaborate.frames.P$.q
                     (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                   (Field elaborate.frames.P$.q
                     (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))))))
         (Check 25
           (BinOp ==
             (BinOp *
               (Int 1)
               (BinOp -
                 (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                 (App Seq$elaborate.frames.P$.len [(Var $t4)])))
             (BinOp * (Int -1) (BinOp - (Var i$5) (Int 1)))))
         (Block loop$3
           [(Havoc i$5)
            (Assume 15
              (BinOp and
                (BinOp <= (Int 1) (Var i$5))
                (BinOp <= (Var i$5) (BinOp + (Int 2) (Int 1)))))
            (Havoc ps$2)
            (Assume 16 (App Seq$elaborate.frames.P$wf [(Var ps$2)]))
            (Assume 17
              (BinOp and
                (BinOp >=
                  (App Seq$elaborate.frames.P$.len [(Var $t4)])
                  (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                (Forall
                  [(VarDecl k$frame int)]
                  [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                  (BinOp =>
                    (BinOp and
                      (BinOp <= (Int 1) (Var k$frame))
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)])))
                    (BinOp ==
                      (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                      (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)]))))))
            (Assume 18
              (Forall
                [(VarDecl k$frame int)]
                [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                (BinOp =>
                  (BinOp and
                    (BinOp <= (Int 1) (Var k$frame))
                    (BinOp and
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                      (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t4)]))))
                  (BinOp and
                    (BinOp ==
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                      (Field elaborate.frames.P$.x
                        (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))
                    (BinOp ==
                      (Field elaborate.frames.P$.q
                        (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                      (Field elaborate.frames.P$.q
                        (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))))))
            (Assume 19
              (BinOp ==
                (BinOp *
                  (Int 1)
                  (BinOp -
                    (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                    (App Seq$elaborate.frames.P$.len [(Var $t4)])))
                (BinOp * (Int -1) (BinOp - (Var i$5) (Int 1)))))
            (Branch
              (BinOp <= (Var i$5) (Int 2))
              [(Check 26
                 (BinOp and
                   (BinOp <= (Int 1) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (BinOp <=
                     (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                     (App Seq$elaborate.frames.P$.len [(Var ps$2)]))))
               (Assign ps$2
                 (App Seq$elaborate.frames.P$.sub
                   [(Var ps$2)
                    (Int 1)
                    (BinOp - (App Seq$elaborate.frames.P$.len [(Var ps$2)]) (Int 1))]))
               (Assign i$5 (BinOp + (Var i$5) (Int 1)))
               (Check 27
                 (BinOp and
                   (BinOp <= (Int 1) (Var i$5))
                   (BinOp <= (Var i$5) (BinOp + (Int 2) (Int 1)))))
               (Check 28
                 (BinOp and
                   (BinOp >=
                     (App Seq$elaborate.frames.P$.len [(Var $t4)])
                     (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                   (Forall
                     [(VarDecl k$frame int)]
                     [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                     (BinOp =>
                       (BinOp and
                         (BinOp <= (Int 1) (Var k$frame))
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)])))
                       (BinOp ==
                         (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])
                         (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)]))))))
               (Check 29
                 (Forall
                   [(VarDecl k$frame int)]
                   [(Trigger [(App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)])])]
                   (BinOp =>
                     (BinOp and
                       (BinOp <= (Int 1) (Var k$frame))
                       (BinOp and
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var ps$2)]))
                         (BinOp <= (Var k$frame) (App Seq$elaborate.frames.P$.len [(Var $t4)]))))
                     (BinOp and
                       (BinOp ==
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                         (Field elaborate.frames.P$.x
                           (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))
                       (BinOp ==
                         (Field elaborate.frames.P$.q
                           (App Seq$elaborate.frames.P$.at [(Var ps$2) (Var k$frame)]))
                         (Field elaborate.frames.P$.q
                           (App Seq$elaborate.frames.P$.at [(Var $t4) (Var k$frame)])))))))
               (Check 30
                 (BinOp ==
                   (BinOp *
                     (Int 1)
                     (BinOp -
                       (App Seq$elaborate.frames.P$.len [(Var ps$2)])
                       (App Seq$elaborate.frames.P$.len [(Var $t4)])))
                   (BinOp * (Int -1) (BinOp - (Var i$5) (Int 1)))))
               (Assume 20 (Bool false))]
              [])])]
        [])])])

(obligation 1 :kind for_bound :node 30)
(obligation 2 :kind invariant_entry :node 30)
(obligation 3 :kind invariant_entry :node 30)
(obligation 4 :kind invariant_entry :node 30)
(obligation 5 :kind invariant_entry :node 30)
(obligation 6 :kind index :node 22)
(obligation 7 :kind invariant_preserved :node 30)
(obligation 8 :kind invariant_preserved :node 30)
(obligation 9 :kind invariant_preserved :node 30)
(obligation 10 :kind invariant_preserved :node 30)
(obligation 11 :kind for_bound :node 55)
(obligation 12 :kind invariant_entry :node 55)
(obligation 13 :kind invariant_entry :node 55)
(obligation 14 :kind invariant_entry :node 55)
(obligation 15 :kind invariant_entry :node 55)
(obligation 16 :kind range :node 38)
(obligation 17 :kind invariant_preserved :node 55)
(obligation 18 :kind invariant_preserved :node 55)
(obligation 19 :kind invariant_preserved :node 55)
(obligation 20 :kind invariant_preserved :node 55)
(obligation 21 :kind for_bound :node 66)
(obligation 22 :kind invariant_entry :node 66)
(obligation 23 :kind invariant_entry :node 66)
(obligation 24 :kind invariant_entry :node 66)
(obligation 25 :kind invariant_entry :node 66)
(obligation 26 :kind index :node 62)
(obligation 27 :kind invariant_preserved :node 66)
(obligation 28 :kind invariant_preserved :node 66)
(obligation 29 :kind invariant_preserved :node 66)
(obligation 30 :kind invariant_preserved :node 66)

(assumption 1 :kind boundary :node 16 :decl 68)
(assumption 2 :kind invariant :node 30)
(assumption 3 :kind type_fact :node 30)
(assumption 4 :kind invariant :node 30)
(assumption 5 :kind invariant :node 30)
(assumption 6 :kind invariant :node 30)
(assumption 7 :kind back_edge :node 30)
(assumption 8 :kind invariant :node 55)
(assumption 9 :kind type_fact :node 55)
(assumption 10 :kind invariant :node 55)
(assumption 11 :kind invariant :node 55)
(assumption 12 :kind invariant :node 55)
(assumption 13 :kind length_bound :node 39)
(assumption 14 :kind back_edge :node 55)
(assumption 15 :kind invariant :node 66)
(assumption 16 :kind type_fact :node 66)
(assumption 17 :kind invariant :node 66)
(assumption 18 :kind invariant :node 66)
(assumption 19 :kind invariant :node 66)
(assumption 20 :kind back_edge :node 66)
