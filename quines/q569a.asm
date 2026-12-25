postpone ?
calminstruction e t*
local b,i
compute i,0
a:
check i<lengthof t
jno x
compute b,(t shr(i*8))and 0FFh
compute i,i+1
check b<>33
jyes p
emit 1,10
jump a
p:
check b<>34
jyes r
emit 1,39
emit lengthof t,t
compute b,39
r:
emit 1,b
jump a
x:
end calminstruction
e 'postpone ?!calminstruction e t*!local b,i!compute i,0!a:!check i<lengthof t!jno x!compute b,(t shr(i*8))and 0FFh!compute i,i+1!check b<>33!jyes p!emit 1,10!jump a!p:!check b<>34!jyes r!emit 1,39!emit lengthof t,t!compute b,39!r:!emit 1,b!jump a!x:!end calminstruction!e "!end postpone'
end postpone