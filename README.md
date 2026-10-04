# Automated Detection of DBMS Logic Bugs through Semantic Window Functions

> **Project status:** Research proposal / implementation in progress
> **Framework:** SQLancer (planned)
> **Target DBMSs:** SQLite, DuckDB, and PostgreSQL (planned)

## Overview

This project investigates metamorphic testing for detecting silent logic bugs in
SQL window functions. Existing database-testing oracles such as NoREC, TLP, and
CODDTest primarily address conventional relational expressions and
aggregations. Window functions add partitions, peer groups, frames, and offsets,
which make seemingly simple query rewrites unsafe without explicit semantic
preconditions.

The goal is to define and evaluate sound metamorphic invariants that compare a
window query with an equivalent query in which window results have been
evaluated and folded into constants or row-level mappings.

## Research Questions

1. **Soundness:** How can metamorphic invariants be defined for partition-constant,
   moving-frame, and offset-based window semantics without false positives?
2. **Determinism:** How can test generation preserve deterministic results when
   window `ORDER BY` keys contain ties?
3. **Optimizer exploration:** Can folding window results into constants or
   partition mappings trigger different optimizer paths and expose logic bugs?

## Proposed Approach

For a database state `s`, let `Q` be a query containing a window expression `W`.
The test harness evaluates `W` and constructs a transformed query `Q'` that uses
an equivalent constant or mapping. The metamorphic oracle checks:

```text
E_s(Q) = E_s(Q')
```

A mismatch may indicate a defect in window execution, scalar evaluation, or
query optimization. Query generation and transformation must enforce the
preconditions below so that the comparison remains sound.

### Invariant Classes

- **Global constants:** For expressions such as `AGG(c) OVER ()`, evaluate the
  aggregate over the full input and replace the window expression with its
  resulting literal.
- **Partition constants:** For expressions such as
  `AGG(c) OVER (PARTITION BY p)`, evaluate one result per partition and replace
  the expression with a partition-to-result mapping (for example, a `CASE`
  expression).
- **Ordered and framed functions:** For moving frames, ranking functions, and
  navigation functions (`ROW_NUMBER`, `RANK`, `LEAD`, `LAG`), derive row-level
  mappings only when row identity and ordering semantics are preserved.

### Soundness and Determinism

- Preserve the window's partition, ordering, and frame semantics in auxiliary
  evaluations.
- Ensure row-level mappings use a unique row identifier.
- Check whether ordering columns form a unique column combination. Where
  appropriate, append a primary key to the ordering to break ties.
- Specify and test behavior for `NULL` values, empty frames, and partition
  boundaries.

## Implementation Plan

1. **Formalize invariants and establish the test harness.**
2. **Implement AST transformations for global and partitioned aggregates.**
3. **Add framed, ranking, and offset-based functions, with uniqueness checks.**
4. **Run differential fuzzing across supported database engines.**
5. **Reduce discrepancies and prepare verified bug reports and an evaluation.**

The planned harness extends SQLancer with a window-aware AST visitor, auxiliary
query execution, expression substitution, and differential result comparison.

## Evaluation Plan

- **Engines:** SQLite, DuckDB, and PostgreSQL.
- **Initial validation:** A focused query set covering `NULL`s, empty frames,
  partitions, ties, and frame boundaries.
- **Measurements:** Detected discrepancies, optimizer-path diversity, and
  relevant execution-code coverage where instrumentation is available.
- **Failure analysis:** Minimize failing queries with SQLancer's reducer and
  verify each discrepancy before reporting it.

## Milestones

| Dates | Milestone |
| --- | --- |
| Oct 5–18 | Formalize soundness rules and establish the harness |
| Oct 19–Nov 1 | Implement global and partition-level folding |
| Nov 2–15 | Add frames, offsets, ranking, and unique-order checks |
| Nov 16–29 | Conduct multi-engine fuzzing and coverage analysis |
| Nov 30–Dec 8 | Reduce and verify bugs; complete evaluation and report |

## Requirements and Resources

- Java 17 or later and Apache Maven
- SQLancer development environment
- SQLite, DuckDB, and PostgreSQL
- Optional coverage tools: gcov/lcov for C++ engines and JaCoCo for Java
- SQLancer query-reduction support and Git

## References

- Zhang, C., & Rigger, M. (2025). *Constant Optimization Driven Database
  System Testing*. PACMMOD, 3(1), Article 24.
  https://doi.org/10.1145/3709674
- Leis, V., Kundhikanjana, K., Kemper, A., & Neumann, T. (2015). *Efficient
  Processing of Window Functions in Analytical SQL Queries*. PVLDB, 8(10),
  1058–1069. https://doi.org/10.14778/2794367.2794375
- Bača, R. (2024). *Window Function Expression: Let the Self-Join Enter*.
  PVLDB, 17(9), 2162–2174. https://doi.org/10.14778/3665844.3665848
- Ba, J., & Rigger, M. (2024). *Keep It Simple: Testing Databases via
  Differential Query Plans*. PACMMOD, 2(3), Article 147.
  https://doi.org/10.1145/3654991
- Bellamkonda, S., et al. (2014). *Adaptive and Big Data Scale Analytic
  Functions in Oracle*. ICDE, 1156–1167.
  https://doi.org/10.1109/ICDE.2014.6816732
- Rigger, M., & Su, Z. (2020). *Finding Bugs in Database Systems via Query
  Partitioning*. OOPSLA, 4, Article 211.
  https://doi.org/10.1145/3428279
- Gu, H., Wang, J., & Zhou, X. (2019). *Optimizing Analytical Window Queries
  via Relational Decorrelation and Subquery Unnesting*. TODS, 44(3), Article 11.
