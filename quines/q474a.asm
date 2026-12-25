n:
calminstruction q d&
compute i,0
match t r,d
a:
arrange s,=n.i
publish s,t
compute i,i+1
match l ! r,r
jno z
transform l,n
match t s?,l
stringify l
emit lengthof l,l
emit 1,10
jump a
z:
arrange d,r d
stringify d
emit lengthof d,d
end calminstruction
q !n:!calminstruction q d&!compute i,0!match t r,d!a:!arrange s,=n.i!publish s,t!?3 i,i+1!?4 l ?0 r,r!jno z!transform l,n!?4 t s?,l!stringify l!emit lengthof l,l!?14 1,10!jump a!z:!?6 d,r d!?13 d!?14 lengthof d,d!end ?2!q