virtual
A::db 'virtual!A::db "!load a:$ from 0!end virtual!repeat lengthof a!load b:1 from A:%-1!if b=34!db 39,a,39!else!db b!end if!end repeat!repeat $%!load b:1 from :%-1!if b=33!store 10:1 at :%-1!end if!end repeat!store a:lengthof a at :15'
load a:$ from 0
end virtual
repeat lengthof a
load b:1 from A:%-1
if b=34
db 39,a,39
else
db b
end if
end repeat
repeat $%
load b:1 from :%-1
if b=33
store 10:1 at :%-1
end if
end repeat
store a:lengthof a at :15