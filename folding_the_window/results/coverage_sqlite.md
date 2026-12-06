# Coverage of the code that differs between Q and Q' (SQLite)

SQLite 3.54.0 trunk d4330c79a477bab7 (2026-10-04T19:51:51 UTC), built with `gcc -O0 --coverage`; measured by `coverage\coverage.ps1`.
Numbers are executed source lines of the SQLite amalgamation.

| Oracle | Setup | Q adds | Q' adds | Only Q | Only Q' | Only Q, in window.c | Only Q', in window.c |
|---|---|---|---|---|---|---|---|
| FOLD | 33,495 | 220 | 14 | 214 | 8 | 0 | 0 |
| EQUIV | 31,421 | 922 | 998 | 92 | 168 | 66 | 99 |
| PEER | 31,190 | 592 | 683 | 4 | 91 | 0 | 0 |
| FENCE | 32,251 | 1,622 | 1,710 | 138 | 230 | 4 | 0 |
| SELFJOIN | 32,524 | 347 | 424 | 321 | 398 | 225 | 0 |

## Where the differing lines are (source file and number of lines)

| Oracle | Lines only Q reaches | Lines only Q' reaches |
|---|---|---|
| FOLD | select.c 131, build.c 35, expr.c 26, parse.c 20, where.c 2 | where.c 5, expr.c 1, vdbeaux.c 1, util.c 1 |
| EQUIV | window.c 66, parse.c 9, func.c 7, tokenize.c 5, btree.c 4, vdbeaux.c 1 | window.c 99, parse.c 23, tokenize.c 8, btree.c 7, resolve.c 7, func.c 5 |
| PEER | printf.c 4 | select.c 42, where.c 25, parse.c 10, expr.c 8, vdbesort.c 2, build.c 2 |
| FENCE | select.c 88, expr.c 22, parse.c 10, vdbemem.c 10, window.c 4, build.c 3 | build.c 82, btree.c 49, select.c 43, where.c 19, wherecode.c 9, parse.c 7 |
| SELFJOIN | window.c 225, parse.c 22, func.c 18, btree.c 14, vdbeaux.c 13, vdbemem.c 11 | where.c 209, vdbe.c 45, expr.c 37, wherecode.c 32, whereexpr.c 30, select.c 20 |
