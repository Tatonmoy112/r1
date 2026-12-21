# doc-qa — documentation QA and generators

This is tooling for `docs/` only, not product code. Run it from this folder:

```
npm ci
npm run qa      # all checks; must be green before a wave PR
npm run gen     # regenerate the registers, traceability matrix, BR index and data dictionary
```

| Script | What it checks or produces |
|---|---|
| `qa:docs` (`docqa.mjs`) | Relative links; FR catalog vs specs; BR/EC/Q/R/ADR definitions; untracked [Open]/[Assumption] tags; stale tags for answered questions; answer-log completeness |
| `qa:mermaid` (`check-mermaid.mjs`) | Every mermaid block parses (mermaid 11 under jsdom) |
| `qa:sql` (`validate-sql.mjs`) | Loads `13-detailed-design/data-model/sql/*.sql` into **PGlite** (real PostgreSQL in WASM, v19; the design targets PG 18, so no v19-only features), then runs `tests/*.sql` |
| `qa:api` | Redocly lint of the OpenAPI 3.1 contract (`redocly.yaml`) |
| `qa:events` (`validate-schemas.mjs`) | Compiles every event/command JSON Schema (2020-12) and validates its `examples` |
| `qa:asyncapi` (`validate-asyncapi.mjs`) | Parses and validates every AsyncAPI document |
| `gen` | `gen-registers.mjs` (open-questions, risk-register from `register-source.md` + `answers.mjs`) · `docqa.mjs --gen` (traceability matrix, BR index) · `gen-data-dictionary.mjs` |

`register-source.md` is the source of the open-questions and risk registers. Add new Q/R rows there, and answers to `answers.mjs`, then run `npm run gen`.
