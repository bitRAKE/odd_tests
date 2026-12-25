
## A Quine Introduction to fasmg

A **quine** is a program whose output is identical to its own source code. The program
must generate itself without reading its source from disk (though we bend that rule once).

In most languages, quines are a curiosity. In **fasmg**, they become a lens for learning
the assembler itself — each one reveals how fasmg processes text, generates output,
and resolves circular references. This guide presents them in order of conceptual
difficulty, building up your understanding step by step.

| file | method | key concepts |
|------|--------|--------------|
| `q000a.asm` | \<empty file\> | output model |
| `q013a.asm` | `file __file__` | file, builtins |
| `q281a.asm` | virtual template | virtual, load, repeat, db |
| `q457a.asm` | store patch | store, in-place patching |
| `q521a.asm` | CALM decoder | calminstruction, compute, emit |
| `q569a.asm` | postpone decoder | postpone, execution phases |
| `q138a.asm` | CALM interceptor | ?! interceptor, take, assemble |
| `q038a.asm` | eval a string | eval, quote styles |
| `q090a.asm` | shifted string | bswap, string arithmetic |
| `q138b.asm` | decode from output | restartout, load |
| `q075a.asm` | macro argument | macro, `&`, `` ` `` |
| `q038b.asm` | use before definition | forward reference, passes |
| `q474a.asm` | compressed tokens | transform, publish, match loop |
| `q211a.asm` | fasmg + Python | two languages, one file |
| `q211b.cmd` | fasmg + cmd | names, unnamed symbol, line endings |

#### File names

Files are named `q###{variant}.asm` (or `.cmd` for the one that is also a batch script). `###` is the size in bytes, padded to three digits, so
a directory listing sorts by size. `{variant}` is a letter: the first program of a given
size is `a`, and later ones take the next letter.

A small number doesn't make a quine a winner. What matters is the combination of techniques
it fits into that size. `q038a.asm` and `q038b.asm` are equally long but work differently,
and `q138a.asm` and `q138b.asm` have almost nothing in common. The table above follows the
reading order of this guide, not size.

---

### What is fasmg?

**fasmg** (flat assembler g) is a multi-pass macro assembler that ships with no built-in
CPU instruction set. It provides a macro language that lets you *define* instruction
encoders for any architecture. Think of it as a programmable binary file generator.

You don't need to know fasmg to follow this guide — the quines will teach you.

---

### q000a — The Empty File

`q000a.asm`:
```
```

An empty source produces an empty output. Technically a quine: output = source = nothing.

**What this teaches:** fasmg generates **no output** unless directives explicitly produce
bytes. No file header, no padding, no metadata. This is fundamental to everything that
follows — if you see bytes in the output, a directive put them there.

---

### q013a — `file __file__`

`q013a.asm`:
```asm
file __file__
```

The `file` directive copies an external file's raw bytes into the output. `__file__` is
a built-in that evaluates to the current source file's path. So this reads itself from
disk and writes the result — byte-for-byte identical.

**What this teaches:**
- **`file`** — include a file's raw bytes in the output.
- **`__file__`** — the assembler knows its own source filename (see also `__source__`).

**The catch:** Purists don't consider this a "true" quine because it reads its source from
disk rather than constructing it from internal data.

---

### The quine problem

From here on, every quine must reconstruct its own source without reading it from disk.
This creates a fundamental puzzle: the source must contain its own description, including
the part that *does* the describing. It's like writing a sentence that quotes itself,
including the quotation marks.

The classic solution splits the program into **data** (an encoded copy of the source) and
**code** (a decoder that reconstructs the source from the data). The data encodes the code,
and the code decodes the data. Together they reproduce the whole.

---

### q281a — The Virtual Template

`q281a.asm`:
```asm
virtual
A::db 'virtual!A::db "!load a:$ from 0!end virtual!repeat 140!load b:1 from A:%-1!if b=34!db 39,a,39!else if b=33!db 10!else!db b!end if!end repeat'
load a:$ from 0
end virtual
repeat 140
load b:1 from A:%-1
if b=34
db 39,a,39
else if b=33
db 10
else
db b
end if
end repeat
```

This is the classic data/code quine. The **data** is a template string. The **code** is a
decoder loop. The template encodes the entire program using two substitution markers:

- **`!`** (ASCII 33) → **newline** — string literals can't contain actual newlines.
- **`"`** (ASCII 34) → **the quoted template itself** — this is where self-reference happens.

#### Lines 1-4: Store the template in scratch space

```asm
virtual             ; open a scratch area — NOT written to the output file
A::db '...'         ; store the 140-byte template, label this area "A"
load a:$ from 0     ; load all bytes from address 0 to $ (= 140) into variable a
end virtual         ; close scratch — nothing in the output yet
```

**`virtual`**...`end virtual` creates an address space that doesn't contribute to the
output file. It's scratch paper. The **area label** `A::` (double colon) names this space
so it can be referenced later by `load`. The `$` symbol is the current address — inside
this virtual block, it equals 140 (the template length).

#### Lines 5-14: Decode the template into output

```asm
repeat 140                  ; loop 140 times, % counts 1 to 140
load b:1 from A:%-1         ; load 1 byte from area A at offset %-1
if b=34                     ; if the byte is " (ASCII 34):
db 39,a,39                  ;   output ' + entire template + '
else if b=33                ; if the byte is ! (ASCII 33):
db 10                       ;   output a newline
else                        ; otherwise:
db b                        ;   output the byte as-is
end if
end repeat
```

**`repeat`** loops with `%` as the iteration counter (1-based). **`load`** reads bytes
from a named area. **`db`** writes bytes to the output.

When the decoder hits `"`, it outputs `'` (39), the full 140-byte template, and `'` (39)
— reconstructing the `A::db '...'` line of the source. When it hits `!`, it outputs a
newline. Everything else passes through unchanged.

**What this teaches:**
| Concept | How it appears |
|---------|---------------|
| `virtual` / `end virtual` | Scratch space that doesn't affect output |
| Area labels (`A::`) | Name an address space for later reference |
| `load` | Read bytes back from a named area |
| `$` (current position) | Compute the template length |
| `repeat` / `%` | Loop with iteration counter |
| `db` | Write raw bytes to the output |
| `if` / `else if` / `end if` | Conditional assembly |

---

### q457a — The Store Patch

`q457a.asm`:
```asm
virtual
A::db 'virtual!A::db "!load a:$ from 0!end virtual!repeat lengthof a!load b:1 from
  A:%-1!if b=34!db 39,a,39!else!db b!end if!end repeat!repeat $%!load b:1 from :%-1
  !if b=33!store 10:1 at :%-1!end if!end repeat!store a:lengthof a at :15'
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
```
*(template line wrapped for readability — the actual file has it on one line)*

This quine builds on `q281a`'s template architecture but adds a twist: instead of
converting `!` → newline during the decode loop, it writes `!` to the output as-is, then
**patches** the output in place using `store`.

#### The two-phase decode

**Phase 1 (repeat lengthof a):** Iterate through the template byte by byte. Handle only
the `"` → self-quote substitution (`db 39,a,39`). Write all other bytes unchanged — including `!`,
which stays as `!` (ASCII 33) in the output. After this phase, the output is the
fully-decoded source text except that newlines are still `!`.

**Phase 2 (repeat $%):** Scan through the entire output using **output-offset** addressing
(`:%-1` — the colon prefix reads from the raw output file, not a named area). Every `!`
byte is overwritten in-place:

```asm
store 10:1 at :%-1    ; overwrite the byte at offset %-1 with newline (10)
```

**The restoration trick:** Phase 2 corrupts the template string inside the `A::db '...'`
line — its `!` characters get patched to newlines too. The final line fixes this:

```asm
store a:lengthof a at :15    ; overwrite output at offset 15 with the original template
```

The number `15` is the byte offset where the template string begins in the output
(`virtual\nA::db '` = 15 characters). Variable `a` still holds the original template with
`!` intact, so this single `store` restores the entire template region.

**What this teaches:**
| Concept | How it appears |
|---------|---------------|
| `store` | Modify already-generated output in place |
| Output-offset addressing (`:N`) | Read/write output by raw byte position |
| `$%` | Current output file size |
| Two-phase processing | Generate first, patch second |
| Variable areas | `store` makes an area mutable |

---

### q521a — The CALM String Decoder

`q521a.asm`:
```asm
calminstruction q t*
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
q 'calminstruction q t*!local b,i!...(template)...!q "'
```

This quine uses the same `!`/`"` encoding as `q281a` but replaces the `virtual`/`repeat`/
`db` decoder with a single **CALM instruction**. No virtual blocks, no area labels — just
CALM's own command set.

#### What is CALM?

**CALM** (Compiled Assembly-Like Macro) instructions are fasmg's low-level programming
system. Unlike macros (which do text substitution), CALM instructions operate *outside* the
normal assembly pipeline. They have their own commands for arithmetic, branching, and —
critically — **`emit`**, which writes bytes directly to the output without generating any
assembly text to process.

#### How the byte extraction works

fasmg represents strings as integers with the first character in the **least significant
byte**. `'Hi'` = `0x6948` (H=0x48 is the low byte). To extract byte `i`:

```
compute b, (t shr (i*8)) and 0FFh
```

Shift right by `i*8` bits, mask the lowest byte. Index 0 → first character.

#### The fall-through trick

The `"` handler emits `'`, the full template, then sets `b=39` and **falls through** into
the normal byte emitter at label `r:` — which emits the closing `'`. This avoids a
redundant `emit 1,39` + `jump`.

**What this teaches:**
| Concept | How it appears |
|---------|---------------|
| `calminstruction` | Define a CALM instruction |
| `compute` | Arithmetic, bitwise `shr`, `and` |
| `check` / `jyes` / `jno` | Conditional branching |
| `emit` | Write bytes to output (bypasses assembly pipeline) |
| `local` | CALM-local variables |
| String-as-integer | Strings are numbers — extractable with bit shifts |
| `lengthof` | Byte-length of a string value |

---

### q569a — The Postpone Decoder

`q569a.asm`:
```asm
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
e 'postpone ?!calminstruction e t*!...(template)...!e "!end postpone'
end postpone
```

Identical CALM decoder to `q521a`, but wrapped in **`postpone ?`**. The entire program —
definition and invocation — runs *after* all other source processing is complete.

**`postpone`** defers a block of code. The `?` variant defers further still — after all
regular `postpone` blocks. This quine demonstrates that output generation doesn't have to
happen during the main assembly pass. In a real program, `postpone ?` is used for
checksums, size fields, and other metadata that depends on the final output.

**What this teaches:**
| Concept | How it appears |
|---------|---------------|
| `postpone ?` | Deferred execution — runs last |
| Execution phases | Output generated during finalization, not main pass |

---

### q138a — The CALM Interceptor

`q138a.asm`:
```asm
a
macro a
calminstruction ?!n&
take,b
jno z
emit 1,10
assemble n
z:
stringify n
emit lengthof n,n
take b,n
end calminstruction
a
end macro
```

The most technically dense quine here. Instead of encoding the source as
data, it **intercepts every line** of the source, emits it as text, and then executes it
normally. The output is the source, and the source still runs.

#### The bootstrap: `a` before `macro a`

Line 1 says `a`. Macro `a` isn't defined until lines 2-14. On **pass 1**, `a` is
unrecognized — fasmg notes the error and starts **pass 2**. By then the macro exists,
and `a` expands to its body.

This is **multi-pass resolution**: use a symbol first, define it later.

#### The macro body

When `a` expands, it inserts:
1. The `calminstruction ?!n&` definition (the interceptor)
2. A second `a` call

But fasmg **blocks recursive macro expansion** — the inner `a` can't re-invoke the
macro. It becomes an unrecognized instruction... immediately caught by the `?!`
interceptor defined just above it.

#### The `?!` interceptor

```
calminstruction ?!n&
```

Three critical modifiers:
- **`?`** — catch-all name: called when a line doesn't match any known instruction.
- **`!`** — **unconditional**: intercepts *every* line, even recognized directives like
  `macro`, `end`, and `calminstruction` itself.
- **`n&`** — `n` captures the entire line text (`&` = greedy).

After the interceptor is defined, *every subsequent line* passes through it — including
`macro a`, `calminstruction ?!n&`, `take,b`, and `end macro`.

#### Inside the interceptor

```
take,b          ; pop from stack b — check if this is the first line
jno z           ; stack empty (first line)? jump to z
emit 1,10       ; not first: emit newline byte
assemble n      ; execute the line normally
z:
stringify n     ; convert line tokens to a string
emit lengthof n,n ; emit the string bytes
take b,n        ; push to stack (marks "not first" for next call)
```

**`take`** operates on a LIFO stack. `take ,b` pops from stack `b` — if empty, the flag
is "no" and `jno z` jumps past the newline/assemble step. On subsequent calls, `b` has a
value: emit a newline, then **`assemble n`** passes the line to the assembler for normal
execution (defining macros, ending blocks, etc.).

Every call then does: **`stringify`** converts the line's tokens to a string, **`emit`**
writes those bytes to the output, and `take b,n` pushes so the next call knows it's not
first.

The result: every line is emitted as text *and* executed normally. The output reproduces
the source exactly.

**What this teaches:**
| Concept | How it appears |
|---------|---------------|
| Multi-pass resolution | `a` used before `macro a` is defined |
| Macro recursion blocking | Inner `a` falls to `?!` instead of re-expanding |
| Unconditional `?!` | Intercepts every line, even built-in directives |
| `take` (LIFO stack) | First-vs-subsequent tracking via stack emptiness |
| `stringify` | Convert token text to string |
| `assemble` | Pass intercepted text back to the assembler |

---

## Part 2 — Strings that run

The quines above spend most of their bytes on a *decoder*. The next group gets rid of
it: the data **is** the code, so nothing has to be translated.

### q038a — Eval a String

`q038a.asm`:
```asm
A='db "A=",39,A,39,10,"EVAL A"'
EVAL A
```

The string runs itself, with no decoder at all. `A` holds one `db` statement, and
`eval` assembles that text. When it runs, `A` is still a variable, so the statement can
print the string that contains it:

| item | output |
|------|--------|
| `"A="` | `A=` |
| `39,A,39` | the whole string, inside `'` quotes |
| `10,"EVAL A"` | a newline and the last line |

Two details make it work. fasmg accepts both `'` and `"` as quotes, so the inner strings
need no escaping. And `39` supplies the outer quote by number, so `'` never appears
inside the string.

The string holds only the statement that prints, not the `EVAL` line. Evaluating the whole
source would run `EVAL` again from inside itself, without end.

**The space after `db` is required.** A quote character inside a name is part of the
name, so `db"A="...` is read as one long unknown instruction.

**What this teaches:** `eval`, the two quote styles, string variables.

---

### q090a — The Shifted String

`q090a.asm`:
```asm
A="[Y7>XT9>CXCJKCHGC>\mXc7jki`e^7XD?DH@YjnXg7LIF;]]AIJ>"
EVAL STRING A-(-1)BSWAP 52/$FF*23
```

The same idea as `q038a`, with the statement enciphered: every byte is 23 too high. Strings are
numbers in fasmg, so one subtraction decodes all 52 characters at once:

```
(-1) BSWAP 52       52 bytes of $FF
/$FF                52 bytes of $01
*23                 52 bytes of 23
A - that            subtract 23 from every character
STRING              turn the number back into text for EVAL
```

`BSWAP` binds tighter than `/` and `*`, and `STRING` binds loosest of all, so no more
parentheses are needed. No byte is smaller than its shift, so nothing borrows from the
neighbouring character. The decoded statement is:

```asm
DB 'A="',A,34,10,'EVAL STRING A-(-1)BSWAP 52/$FF*23'
```

The shift also hides the quote characters, so this statement can use both kinds freely.

**What this teaches:** strings as big integers, `bswap`, `string`, operator precedence.

---

### q138b — Decode from the Output

`q138b.asm`:
```asm
DB 'i\jkXikflk![Y79[Y7>9CXCJPCHGC>cfX[7XQ;7]ifd7G>CHGC>\mXc7jki`e^7XD?DH@YjnXg7;F;]]AIJ>'
LOAD A:$ FROM 0
EVAL STRING A-(-1)BSWAP $/$FF*23
```

The cipher from `q090a`, but the data starts out as *output*. `DB` writes it, `LOAD` reads it back, and
`$` supplies the length (84), so no count is hard-coded. The decoded text has two lines:

```asm
RESTARTOUT
DB "DB '",A,39,10,'LOAD A:$ FROM 0',10,'EVAL STRING A-(-1)BSWAP $/$FF*23'
```

`RESTARTOUT` discards the enciphered output, then `DB` writes the real source. The order
matters: `A` is a *copy* of the output, taken before it was discarded. A `LOAD` after
`RESTARTOUT` would find nothing to read. The `!` in the data is the newline: 10 + 23 = 33.

**What this teaches:** `restartout` used safely, `eval` with several lines.

---

### q075a — The Macro Argument

`q075a.asm`:
```asm
macro a x&
x`x
end macro
a db 'macro a x&',10,'x`x',10,'end macro',10,'a ',
```

Every other data-carrying quine here keeps its data in a string and must restore the quotes
around it (such as `39,A,39`). This one keeps its data as **unquoted source text**: the argument of
a macro. The body is just three characters, using that argument twice:

- **`x`** pastes the argument as code: `db 'macro a x&',10, ... ,'a ',`
- **`` `x ``** pastes the same argument as a quoted string.

The argument ends with a comma, so the two halves join into a single `db`. The first half
prints everything up to `a `, and the second prints the argument itself.

**The source must use `'`.** When fasmg converts text to a string it writes any quoted
string back with `'`. The same program written with `"` assembles, but its output differs
from its source.

**What this teaches:** `&` arguments, the `` ` `` operator, macros as text substitution,
how fasmg normalises quotes.

---

### q038b — Use Before Definition

`q038b.asm`:
```asm
EVAL A
A='db "EVAL A",10,"A=",39,A,39'
```

`q038a` upside down: it runs the string *before* defining it. In most languages that is an
error. fasmg assembles the source repeatedly until its predictions are consistent:

1. **Pass 1:** `A` is unknown at line 1. Line 2 then defines it.
2. **Pass 2:** line 1 uses the value from pass 1. Line 2 defines the same value, so the
   prediction was right and the output is final.

`q038a` takes 1 pass; this takes 2. It only works because `A` is defined exactly **once**.
Add a second `A=` line, even an identical one, and fasmg reports that `A` is undefined,
because a variable with several definitions can't be forward-referenced.

`q138a` also relies on a second pass, but for a *macro*. Here it is a *value*, and that
value is code.

**What this teaches:** forward references, constants versus variables, pass convergence.

---

## Part 3 — Compression

### q474a — A Compressed Quine

`q474a.asm`:
```asm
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
```

The last line is the program's own text, compressed. The first word of every line goes into
a table, and later uses can be a short reference such as `?14`. There is no separate
dictionary: the data *is* the dictionary.

#### One loop

Each trip around the loop stores one table entry and prints one line:

1. **Store.** `arrange` builds the name `n.0`, `n.1`, `n.2`, ... from the counter `i`, and
   `publish` saves the token `t` under it.
2. **Split.** `match l ! r,r` takes the next line, with `!` standing for a newline.
3. **Translate.** `transform l,n` replaces every name in the line that is defined in
   namespace `n`.
4. **Remember.** `match t s?,l` picks out the line's first token, ready to be stored.
5. **Print** the line.

So a word's number is simply its line number:

| line | 1 | 2 | 3 | 4 | 6 | 13 | 14 |
|---|---|---|---|---|---|---|---|
| first token | `n` | `calminstruction` | `compute` | `match` | `arrange` | `stringify` | `emit` |

Only first tokens are *stored*, but a reference can appear anywhere, because `transform`
works on the whole line. That is how `end ?2` becomes `end calminstruction`. Everything else
in the line, including its spacing, is left alone.

**Numbers as names.** A name can't normally start with a digit, because `14` alone is a
number. After a dot, or after `?`, it can. That is why a reference is written `?14`, and why
the plain number in `emit 1,10` is safe.

**The separator hides itself.** The line `match l ! r,r` contains a `!` that is *not* a
newline. The data therefore begins with an extra `!`, which `match t r,d` removes before the
loop, making it entry 0. The awkward `!` can then be written `?0`, and only turns into `!`
after the lines have been split.

**Why `n:` comes first.** `transform` only works if its namespace already exists when the
instruction is defined. The label creates it.

`define n n` is the more general way to do this. It gives `n` a symbolic value (its own
name), so `arrange` can insert it and `=n.i` can be written `n.i`. With only a label, `n.i`
is an error. That version is also a quine, at 488 bytes.

#### Does it pay?

| version | bytes |
|---|---|
| this quine | 474 |
| same program, only the `!` reference kept | 511 |
| no table at all, lines separated by `!!` | 359 |

The compression works: 254 bytes of code are stored in 219. But the table-building code has to
be stored as well, and in a program this short it costs more than it saves. The next section
shows when that changes.

**What this teaches:** `match` as a tokenizer, `publish` with computed names, `transform`
with a namespace, names versus numbers.

---

### Copy, compress or intercept

A quine has to get its own text from somewhere. The ones in this guide that don't read their
own file use one of three ways:

| approach | example | where the text comes from |
|---|---|---|
| copy | `q038a`, `q281a` | a second copy, stored as data |
| compress | `q474a` | a second copy, made smaller |
| intercept | `q138a` | the source itself, caught as it is assembled |

`q474a` and `q138a` are nearly the same loop:

| step | `q138a` | `q474a` |
|---|---|---|
| get a line | the assembler hands it over (`?!`) | `match l ! r,r` cuts it from the data |
| print it | `stringify`, `emit` | `stringify`, `emit` |
| use it | `assemble n` runs it | `publish` stores its first token |
| carry state | `take b,n` | `i` and the names in `n` |

**Intercepting is the economical one.** Compression makes the second copy smaller; the
interceptor doesn't need one. A line added to its body costs only its own length, because
the new line is caught and printed like all the others.

**Compressing is the flexible one.** The interceptor does one job: it sees each line once, in
order, as it goes past, and must run it as well as print it. In `q474a` the program is a
*value*. It is all available before anything is printed, and none of it has to be run. The
same loop could reorder the lines, change them, read them twice, or unpack text that isn't
part of the program at all.

The more such a program does, the better the table pays. Adding lines of ordinary CALM code
to `q474a`, and to the version with no table, gave these sizes:

| extra lines | with table | no table |
|---|---|---|
| 0 | 474 | 359 |
| 14 | 752 | 725 |
| 20 | 872 | 883 |
| 44 | 1352 | 1515 |

The table is a fixed cost, while every repeated word saves a little more. Here it breaks even
at just under 20 extra lines. The exact point depends on how repetitive those lines are.

---

## Part 4 — Two languages, one file

### q211a — fasmg and Python

`q211a.asm`:
```asm
A='db "A=",39,A,39,";import os;os.write(1,(A[4:6]+repr(A)+A[17:101]+chr(10)+A[107:114]).encode());A=A[9]",10,"eval(A)"';import os;os.write(1,(A[4:6]+repr(A)+A[17:101]+chr(10)+A[107:114]).encode());A=A[9]
eval(A)
```

One file, two languages, and a quine in both: fasmg assembles it to itself, and Python 3
prints it.

```
python q211a.asm > q211a.out
fc /B q211a.asm q211a.out
```

**The hinge is `;`.** In fasmg it starts a comment; in Python it separates statements. Both
languages run `A='...'`, but only Python sees the rest of line 1. Both also accept
`eval(A)`, which they treat very differently:

| | fasmg | Python |
|---|---|---|
| line 1 | sets `A`, ignores the rest | sets `A`, prints the source, sets `A` to `'9'` |
| line 2 | assembles `A`, writing the source | evaluates `'9'`, harmlessly |

Python needs no template of its own. It cuts the pieces it needs out of fasmg's string by
slicing: `A[4:6]` is `A=`, `A[17:101]` is the Python code itself, `A[107:114]` is `eval(A)`,
and `A[9]` is the `9` from `39`. `repr(A)` restores the quotes. `os.write` is used instead
of `print` because `print` would add a newline.

**What this teaches:** comments, parentheses in `eval`, how much syntax two languages can share.

---

### q211b — fasmg and cmd

`q211b.cmd`:
```bat
@set.='db "@set.=",39,@set.,39,13,10,";@cmd/v/c echo @set.=!.!^&echo !.:~32,65!^&echo eval @set.&exit/b",13,10,"eval @set.",13,10'
;@cmd/v/c echo @set.=!.!^&echo !.:~32,65!^&echo eval @set.&exit/b
eval @set.
```

One file that is a quine both as fasmg source and as a Windows batch script:

```
fasmg q211b.cmd q211b.out
fc /B q211b.cmd q211b.out

cmd /c q211b.cmd > q211b.out
fc /B q211b.cmd q211b.out
```

The extension is `.cmd` because cmd insists on it. fasmg accepts any file name.

| line | fasmg | cmd |
|---|---|---|
| 1 | assigns the string to the symbol `@set.` | `set` stores the string in a variable named `.` |
| 2 | a comment | prints all three lines, then leaves the script |
| 3 | runs the string, writing the source | never reached |

**Line 1 is an assignment in both languages.** To cmd, `@` means "don't echo this line",
and `set` accepts `.` as well as a space after it. To fasmg, `@` is an ordinary name
character, so `@set.` is one identifier. The dot matters here too: a name ending in a dot
refers to the unnamed symbol inside the namespace of `@set`, which can hold a value like
any other.

**Line 2 is hidden by `;`.** fasmg starts a comment there, while cmd skips a leading `;` as
if it were a space.

fasmg's string already contains the text of line 2, so cmd needs no data of its own.
`!.!` is the whole string, and `!.:~32,65!` cuts line 2 out of it: 65 characters, starting at
32. `cmd/v` turns on this `!name!` form. Its values are inserted after the line has been
parsed, so the `&` characters inside the string are printed, not run.

**Line endings are part of the program.** cmd's `echo` ends each line with CR LF, so the
source uses CR LF and the fasmg string says `13,10`. If an editor or Git converts the file
to LF, it stops being a quine. The `.gitattributes` file here prevents Git from doing that.

**What this teaches:** which characters fasmg allows in names, the unnamed symbol of a
namespace, comments, line endings.

---

## Verification

Use the included test script to confirm each quine's output matches its source:

```
_test q000a.asm q013a.asm q038a.asm q038b.asm q075a.asm q090a.asm q138a.asm q138b.asm q211a.asm q211b.cmd q281a.asm q457a.asm q474a.asm q521a.asm q569a.asm
```

The script assembles each file with `fasmg` and uses `fc /B` (binary compare) to verify.
Make sure `fasmg` is in your PATH, or edit `_test.cmd` to point to your installation.

This checks the fasmg side only. For the Python and cmd output of `q211a` and `q211b`, use
the commands in their sections.

---

## Concept Map

Before Part 2:

```
                  q000a   q013a   q281a   q457a   q521a   q569a   q138a
                  empty   file    virt    store   CALM    post    ?!
                  ─────   ────    ────    ─────   ────    ────    ──
output model        *       *       *       *       *       *       *
file / __file__             *
virtual / ::                        *       *
db                                  *       *
load / repeat                       *       *
if / else if                        *       *
store                                       *
$%                                          *
calminstruction                                     *       *       *
compute / check                                     *       *
emit                                                *       *       *
postpone ?                                                  *
multi-pass                                                          *
macro / end macro                                                   *
recursive blocking                                                  *
?! interceptor                                                      *
take (stack)                                                        *
stringify                                                           *
assemble                                                            *
```

Part 2 onward:

```
                  q038a   q090a   q138b   q075a   q038b   q211a   q211b   q474a
eval                *       *       *               *       *       *
string variable     *       *       *               *       *       *
string arithmetic           *       *
load                                *
restartout                          *
macro / &                                   *
` (to string)                               *
multi-pass                                          *
calminstruction                                                             *
match / publish                                                             *
transform                                                                   *
```

---

#### References
 - [flatassembler board](https://board.flatassembler.net/topic.php?p=247024#247024)
 - [Self-Reproducing Programs](https://youtu.be/QGm-d5Ch5JM?si=-AMK1_4E4fRQYH6d)
 - [fasmg manual](https://flatassembler.net/docs.php?article=fasmg) — the official documentation
