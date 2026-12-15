# Porting helpers (not needed to build)

These scripts were used while porting TUPC to GCC 14. They are kept to document how the 3 636 `-Wwrite-strings` sites were turned into a few hundred declaration changes. `translator/build.sh` does not use them.

| script | purpose |
|---|---|
| `iter.sh <name>` | clean + parallel rebuild of the extracted tree, summary of diagnostics → `logs/<name>.log` |
| `classify_ws.py LOG DIR` | group `-Wwrite-strings` warnings by receiving function / table / variable |
| `constify_params.py LOG DIR [--apply]` | const-qualify the `char *` parameters that receive literals (and follow `invalid conversion` errors through call chains) |
| `constify_fields.py DIR TYPE…` | const-qualify `char *` members of read-only string-table structs |
| `loop.sh START N` | alternate `constify_params.py` and `iter.sh` N times |

Every change the scripts made was reviewed by hand. Where a parameter is an output buffer, the change was reverted (see `docs/TUPC-PORTING.md`).
