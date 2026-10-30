# Coverage of the code that differs between Q and Q' (SQLite, measured on Linux)

3.54.0 trunk 252c0b7bf5a727d2 (2026-10-04T21:54:17 UTC), built with `gcc -O0 --coverage` (GCC 15.3.1); measured by `coverage/coverage.sh sqlite`.
Numbers are executed source lines of the SQLite amalgamation. Noise is the number of lines that differ between two runs of the
setup alone; differences below it mean nothing.

| Oracle | Setup | Q adds | Q' adds | Only Q | Only Q' | Only Q, in window code | Only Q', in window code | Noise |
|---|---|---|---|---|---|---|---|---|
| FOLD | 33,508 | 214 | 8 | 214 | 8 | 0 | 0 | 0 |
| EQUIV | 31,544 | 918 | 994 | 92 | 168 | 66 | 99 | 0 |
| PEER | 31,318 | 596 | 687 | 0 | 95 | 0 | 0 | 0 |
| FENCE | 32,276 | 1,629 | 1,717 | 138 | 226 | 4 | 0 | 4 |
| SELFJOIN | 32,580 | 347 | 427 | 321 | 401 | 225 | 0 | 4 |

Window code: window.c.

## Where the differing lines are (source file and number of lines)

| Oracle | Lines only Q reaches | Lines only Q' reaches | Noise lines |
|---|---|---|---|
| FOLD | select.c 131, build.c 35, expr.c 26, parse.c 20, where.c 2 | where.c 5, util.c 1, vdbeaux.c 1, expr.c 1 | - |
| EQUIV | window.c 66, parse.c 9, func.c 7, tokenize.c 5, btree.c 4, vdbeaux.c 1 | window.c 99, parse.c 23, tokenize.c 8, btree.c 7, resolve.c 7, func.c 5 | - |
| PEER | - | select.c 42, where.c 25, parse.c 10, expr.c 8, printf.c 4, build.c 2 | - |
| FENCE | select.c 88, expr.c 22, parse.c 10, vdbemem.c 10, window.c 4, build.c 3 | build.c 82, btree.c 49, select.c 43, where.c 19, wherecode.c 9, parse.c 7 | printf.c 4 |
| SELFJOIN | window.c 225, parse.c 22, func.c 18, btree.c 14, vdbeaux.c 13, vdbemem.c 11 | where.c 212, vdbe.c 45, expr.c 37, wherecode.c 32, whereexpr.c 30, select.c 20 | printf.c 4 |
