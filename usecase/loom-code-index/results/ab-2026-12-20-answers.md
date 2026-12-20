### t1 base 1 (ok)

- `labs/serving/direct-vs-cache/20-push.sh`: two calls, line 34 passes `120` and line 44 passes `120`.
- `labs/serving/direct-vs-cache/30-run.sh`: line 13 passes `60`.

`labs/serving/direct-vs-cache/_lib.sh` defines `ssm_run` at line 30 but doesn't call it.

### t1 base 2 (ok)

- `labs/serving/direct-vs-cache/20-push.sh:34`: `120`
- `labs/serving/direct-vs-cache/20-push.sh:44`: `120`
- `labs/serving/direct-vs-cache/30-run.sh:13`: `60`

`labs/serving/direct-vs-cache/_lib.sh:30` only defines `ssm_run`. It takes the timeout in seconds as its first argument.

### t1 loom 1 (ok)

- `labs/serving/direct-vs-cache/20-push.sh:34` passes 120.
- `labs/serving/direct-vs-cache/20-push.sh:44` passes 120.
- `labs/serving/direct-vs-cache/30-run.sh:13` passes 60.

`labs/serving/direct-vs-cache/_lib.sh` defines `ssm_run` but doesn't call it.

### t1 loom 2 (ok)

- `labs/serving/direct-vs-cache/20-push.sh:34`: 120
- `labs/serving/direct-vs-cache/20-push.sh:44`: 120
- `labs/serving/direct-vs-cache/30-run.sh:13`: 60

`_lib.sh` defines `ssm_run`. It does not call it.

### t1 loomblk 1 (ok)

- `labs/serving/direct-vs-cache/20-push.sh:34`: 120
- `labs/serving/direct-vs-cache/20-push.sh:44`: 120
- `labs/serving/direct-vs-cache/30-run.sh:13`: 60

`ssm_run` is defined in `labs/serving/direct-vs-cache/_lib.sh:30` and is not called there.

### t1 loomblk 2 (ok)

- `labs/serving/direct-vs-cache/20-push.sh:34`: 120
- `labs/serving/direct-vs-cache/20-push.sh:44`: 120
- `labs/serving/direct-vs-cache/30-run.sh:13`: 60

`ssm_run` is defined in `labs/serving/direct-vs-cache/_lib.sh:30`. Its first argument is the timeout in seconds, per the comment at line 29.

### t2 base 1 (miss)

The Python function `keep_for` in `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28` mirrors the SQL function `lab_keep()`. The comment on that line says "same rule as lab_keep() in pg/01-schema.sql".

My grep only turned up the comment in `pg/01-schema.sql` at line 56, which says the rule is the same as `keys.py` `keep_for()`. That is a comment above the definition, not the definition itself, so I haven't confirmed the exact line where `lab_keep()` is defined. I'd need to search that file for `lab_keep` to get it.

### t2 base 2 (miss)

The Python function `keep_for` mirrors the SQL function **`lab_keep()`**.

`keep_for` is defined at `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28`. Its comment there reads "same rule as lab_keep() in pg/01-schema.sql".

I did not find the line where `lab_keep()` itself is defined. The only match in `pg/01-schema.sql` was the comment at line 56, "Properties a tenant keeps encrypted in ClickHouse (same rule as keys.py keep_for())". That comment sits just above the definition, but I didn't open the file, so I can't give you its line number. I can open the file and confirm it if you'd like.

### t2 base 3 (ok)

The SQL function is `lab_keep(tenant text)`. It's defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57`, as `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] LANGUAGE sql IMMUTABLE`.

The Python `keep_for(tenant)` is at `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28`. Its comment says "same rule as lab_keep() in pg/01-schema.sql".

### t2 base 4 (miss)

The Python function `keep_for` in `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28` mirrors the SQL function `lab_keep()`.

`lab_keep()` is defined in `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql`. My search only found the comment in `keys.py` that names it, and the comment at line 56 of the SQL file that refers back to `keep_for()`. I haven't opened the SQL file, so I can't give you the line number of the `CREATE FUNCTION lab_keep` statement. It sits near line 56, since that comment introduces the rule.

I can open the SQL file and confirm the exact line if you want.

### t2 base 5 (ok)

`keep_for` mirrors the SQL function **`lab_keep(tenant text)`**. It is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57` as `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] LANGUAGE sql IMMUTABLE`.

The Python side is at `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28`. Its comment reads `# same rule as lab_keep() in pg/01-schema.sql`.

### t2 loom 1 (ok)

`keep_for` mirrors the SQL function `lab_keep(tenant text)`. It is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57`.

The Python comment at `keys.py:28` says "same rule as lab_keep() in pg/01-schema.sql". The SQL comment at line 56 points back to `keys.py keep_for()`. I only read where `lab_keep` is defined. I did not compare the two function bodies.

### t2 loom 2 (ok)

`keep_for` mirrors the SQL function `lab_keep(tenant text)`. It's defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57`, as `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] LANGUAGE sql IMMUTABLE`.

The Python side is at `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28`. Its comment there says "same rule as lab_keep() in pg/01-schema.sql". The SQL comment at line 56 points back to `keep_for()`.

I read only the function header at line 57 and didn't open its body, so I haven't checked that the two implement the same rule.

### t2 loom 3 (ok)

`keep_for` (`keys.py:28`) mirrors the SQL function **`lab_keep(tenant text)`**. The function is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57`, as `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] ...`.

Both sides say so. The comment on `keep_for` reads "same rule as lab_keep() in pg/01-schema.sql", and the comment at `01-schema.sql:56` points back to `keys.py keep_for()`.

I read only the signature line of `lab_keep`, not its body, so I haven't compared the two rules myself.

### t2 loom 4 (ok)

`keep_for` (`keys.py:28`) mirrors the SQL function **`lab_keep(tenant text)`**. It is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57` and returns `text[]`.

The comment on `keep_for` says "same rule as lab_keep() in pg/01-schema.sql". The SQL file's comment at line 56 points back to `keys.py keep_for()`.

I didn't read the body of `lab_keep`, so I haven't checked that the two rules match.

### t2 loom 5 (ok)

`keep_for` mirrors the SQL function **`lab_keep(tenant text)`**. It is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57` (`CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] ...`).

The two point at each other. The comment on `keep_for` in `keys.py:28` says "same rule as lab_keep() in pg/01-schema.sql". The comment at `01-schema.sql:56` says "same rule as keys.py keep_for()".

I read only the `CREATE` line of `lab_keep`, not its body, so I haven't checked that the two implement the same rule.

### t2 loomblk 1 (ok)

`keep_for` (`keys.py:28`) mirrors the SQL function `lab_keep(tenant text)`. Its definition is at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57`, in the line `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$`. The comment on line 56 above it points back to `keys.py keep_for()`.

I read only the signature line of `lab_keep`, not its body, so I haven't compared the two rules myself. The comments in both files say they are the same rule.

### t2 loomblk 2 (ok)

`keep_for` mirrors the SQL function `lab_keep(tenant text)`. It is defined at `labs/postgres/clickpipes-decrypt-api-refresh/pg/01-schema.sql:57` as `CREATE OR REPLACE FUNCTION lab_keep(tenant text) RETURNS text[] LANGUAGE sql IMMUTABLE`.

The Python side, `keep_for` at `labs/postgres/clickpipes-decrypt-api-refresh/keys.py:28`, has a comment saying it follows the same rule as `lab_keep()`. The SQL comment at line 56 points back to `keys.py keep_for()`.

I didn't read the body of `lab_keep`, so I haven't checked that the two rules match.

### t3 base 1 (ok)

Eight shell scripts in the repository define one of these functions:

**`check_aws_credentials()`** (each lab's `deploy.sh`, at line 52):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`

**`validate_aws_credentials()`** (each lab's `destroy.sh`, at line 68):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`

I searched `*.sh` files for both the `name()` and `function name` styles. The pattern would not catch a definition split across lines or built dynamically.

### t3 base 2 (ok)

Eight shell scripts define one of these functions, all under `labs/`. I searched every `*.sh` file for both the `name() {` and `function name` styles.

**`check_aws_credentials`** (line 52 in each `deploy.sh`):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`

**`validate_aws_credentials`** (line 68 in each `destroy.sh`):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`

Each of the four labs has both: `check_aws_credentials` in `deploy.sh` and `validate_aws_credentials` in `destroy.sh`.

### t3 loom 1 (ok)

Ten shell scripts define one of the two functions. A grep for definitions (`name() {` or `function name`) across all `*.sh` files found them.

**`check_aws_credentials()`** (each at line 52 of `deploy.sh`):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`

**`validate_aws_credentials()`** (each at line 68 of `destroy.sh`):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`

The index hint at the start of the session only listed three of these, so it was incomplete. The grep also matched the bare calls at line 86 of each `deploy.sh`, which I left out because they aren't definitions.

I only searched files ending in `.sh`. A script with a different extension or none wouldn't have shown up.

### t3 loom 2 (ok)

Eight shell scripts define one of these functions. A grep of every `*.sh` file for a function definition of either name found them.

**`check_aws_credentials`** (all in `deploy.sh`, line 52):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`

**`validate_aws_credentials`** (all in `destroy.sh`, line 68):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`

The pattern only matches the `name() {` and `function name` styles. A definition written in another style, such as `name ()` split across lines, would not show up. I didn't search files without a `.sh` extension.

### t3 loomblk 1 (ok)

Eight shell scripts define one of these functions. I searched every `*.sh` file for definitions, not just calls.

**`check_aws_credentials`** (defined at line 52 in each):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`

**`validate_aws_credentials`** (defined at line 68 in each):
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`

Each `deploy.sh` also calls `check_aws_credentials` at line 86.

The index hints listed only the two `s3` labs, so the two `kafka` labs would have been missed without the grep. My pattern would not catch a definition written in an unusual form, such as one split across lines.

### t3 loomblk 2 (ok)

Eight shell scripts define one of these functions. A grep of every `*.sh` file found them:

**`check_aws_credentials`** (in `deploy.sh`, line 52):
- `labs/kafka/terraform-confluent-aws/deploy.sh`
- `labs/kafka/terraform-confluent-aws-nlb-ssl/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws/deploy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/deploy.sh`

**`validate_aws_credentials`** (in `destroy.sh`, line 68):
- `labs/kafka/terraform-confluent-aws/destroy.sh`
- `labs/kafka/terraform-confluent-aws-nlb-ssl/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws/destroy.sh`
- `labs/s3/terraform-chc-secures3-aws-direct-attach/destroy.sh`

The Loom index suggested only the three `labs/s3/` paths. It missed both `labs/kafka/` labs, so the grep result is the complete list.

I matched definitions in the `name()` and `function name` forms. A different definition style would not show up here.

### t4 base 1 (ok)

`kms_decrypt` is defined in two labs, so the answer depends on which one you mean.

1. **`kms-decrypt-cdc`**
   - Defined at `labs/postgres/kms-decrypt-cdc/udf/kms_unwrap/main.py:41`.
   - The file implements the UDF **`kms_unwrap`**.
   - The SQL files that call it are `sql/30-mvs.sql` and `sql/31-backfill.sql`. Both use `unhex(kms_unwrap(edk))`.

2. **`clickpipes-kms-decrypt-refresh`**
   - Defined at `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40`.
   - The file implements the UDF **`kms_decrypt_row`**.
   - The SQL file that calls it is `sql/30-rmvs.sql`, line 14: `kms_decrypt_row(edk, email_enc, phone_enc, properties)`.

If you want a single answer, the second is the cleaner fit. It has one calling SQL file, and the UDF takes the whole row. In that case the path is `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40`, the UDF is `kms_decrypt_row`, and the calling file is `sql/30-rmvs.sql`.

I only grepped for the definitions and the UDF names. I did not open the files to confirm the UDF registration.

### t4 base 2 (ok)

`kms_decrypt` is defined in two labs, so the question has two answers:

| Lab | Path and line | UDF it implements | SQL file that calls it |
|---|---|---|---|
| `kms-decrypt-cdc` | `labs/postgres/kms-decrypt-cdc/udf/kms_unwrap/main.py:41` | `kms_unwrap` | `sql/30-mvs.sql:7` and `sql/31-backfill.sql:3`, both as `unhex(kms_unwrap(edk))` |
| `clickpipes-kms-decrypt-refresh` | `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40` | `kms_decrypt_row` | `sql/30-rmvs.sql:14`, as `kms_decrypt_row(edk, email_enc, phone_enc, properties)` |

I inferred which UDF each `main.py` implements from its directory name and from the SQL references. I didn't open the `main.py` files or any UDF config. `sql/50-exposure.sql` in the CDC lab only checks `system.functions` for `kms_unwrap`. `20-targets.sql` in each lab only mentions its UDF in a comment.

If you meant one lab, `kms_unwrap` (`kms-decrypt-cdc`) is the likelier one, since its UDF name differs from the Python function name. In the other lab the directory and UDF names match.

### t4 loom 1 (ok)

`kms_decrypt` is defined in two labs, so the answer depends on which one you mean.

**1. `kms-decrypt-cdc`**
- Defined at `labs/postgres/kms-decrypt-cdc/udf/kms_unwrap/main.py:41`.
- That file implements the UDF **`kms_unwrap`**.
- Three SQL files in the lab reference `kms_unwrap`:
  - `sql/30-mvs.sql:7` and `sql/31-backfill.sql:3` call it as `unhex(kms_unwrap(edk))`.
  - `sql/50-exposure.sql:12` only checks that it exists in `system.functions`.
  - `sql/20-targets.sql:7` mentions it in a comment.
- The main caller is `labs/postgres/kms-decrypt-cdc/sql/30-mvs.sql`.

**2. `clickpipes-kms-decrypt-refresh`**
- Defined at `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40`.
- That file implements the UDF **`kms_decrypt_row`**.
- It is called in `labs/postgres/clickpipes-kms-decrypt-refresh/sql/30-rmvs.sql:14` as `kms_decrypt_row(edk, email_enc, phone_enc, properties)`.

I didn't read the function bodies or the surrounding SQL, only the grep matches.

### t4 loom 2 (ok)

`kms_decrypt` is defined in two labs, so the question has two answers.

**1. `labs/postgres/kms-decrypt-cdc`**
- Definition: `labs/postgres/kms-decrypt-cdc/udf/kms_unwrap/main.py:41`.
- The file implements the UDF `kms_unwrap`.
- Two SQL files call it: `sql/30-mvs.sql:7` and `sql/31-backfill.sql:3`, both as `unhex(kms_unwrap(edk))`.
- `sql/50-exposure.sql:12` only mentions it by name, in a check against `system.functions`.

**2. `labs/postgres/clickpipes-kms-decrypt-refresh`**
- Definition: `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40`.
- The file implements the UDF `kms_decrypt_row`.
- One SQL file calls it: `sql/30-rmvs.sql:14`, as `kms_decrypt_row(edk, email_enc, phone_enc, properties)`.

If you meant a specific lab, the `kms_unwrap` pair fits "the SQL file" less well, because it has two callers. The `clickpipes-kms-decrypt-refresh` lab has a single caller, so its answer is `sql/30-rmvs.sql` and the UDF `kms_decrypt_row`.

### t4 loomblk 1 (ok)

`kms_decrypt` is defined in two labs, so the answer depends on which one you mean. Here are both.

**1. `clickpipes-kms-decrypt-refresh` lab**
- Defined at `labs/postgres/clickpipes-kms-decrypt-refresh/udf/kms_decrypt_row/main.py:40`.
- The UDF it implements is **`kms_decrypt_row`**.
- It is called from `labs/postgres/clickpipes-kms-decrypt-refresh/sql/30-rmvs.sql:14`, as `kms_decrypt_row(edk, email_enc, phone_enc, properties) AS r`.
- `sql/20-targets.sql:7` mentions it only in a comment.

**2. `kms-decrypt-cdc` lab**
- Defined at `labs/postgres/kms-decrypt-cdc/udf/kms_unwrap/main.py:41`.
- The UDF it implements is **`kms_unwrap`**.
- It is called from `sql/30-mvs.sql:7` and `sql/31-backfill.sql:3`, both as `unhex(kms_unwrap(edk))`.
- `sql/50-exposure.sql:12` only checks it in `system.functions`, and `sql/20-targets.sql:7` mentions it only in a comment.

I matched the UDF names to the files by directory name and call sites, and I didn't open the UDF configs to confirm them. If you meant the first lab, the answer is `kms_decrypt_row`, called in `30-rmvs.sql`. If you meant the second, it's `kms_unwrap`, called in `30-mvs.sql` and `31-backfill.sql`.

### t4 loomblk 2 (ok)

`kms_decrypt` is defined in two labs. The question's "same lab" fits either, so here are both:

| Lab | `kms_decrypt` definition | UDF that file implements | SQL file that calls it |
|---|---|---|---|
| `labs/postgres/clickpipes-kms-decrypt-refresh` | `udf/kms_decrypt_row/main.py:40` | `kms_decrypt_row` | `sql/30-rmvs.sql:14` |
| `labs/postgres/kms-decrypt-cdc` | `udf/kms_unwrap/main.py:41` | `kms_unwrap` | `sql/30-mvs.sql:7` and `sql/31-backfill.sql:3` |

- **`clickpipes-kms-decrypt-refresh`:** `sql/30-rmvs.sql` calls it as `kms_decrypt_row(edk, email_enc, phone_enc, properties)`.
- **`kms-decrypt-cdc`:** both files call it as `unhex(kms_unwrap(edk))`. `sql/50-exposure.sql` only checks that the function exists in `system.functions`. It doesn't call it.

I took the line numbers from the grep and didn't open the files. In both labs, `kms_decrypt` is a helper inside the UDF's `main.py`, not the UDF itself. I didn't check how the helper is used.

### t5 base 1 (ok)

Three scripts call `ch()` from `_lib.sh`. All three source it:

- `labs/serving/direct-vs-cache/10-ch-setup.sh`
- `labs/serving/direct-vs-cache/35-server-stats.sh`
- `labs/serving/direct-vs-cache/90-ch-cleanup.sh`

`matrix.sh` doesn't count. It only uses `ch` as an arm name in a loop (`for arm in ch ch-agg`) and doesn't source `_lib.sh`.

`20-push.sh`, `30-run.sh`, `31-fetch.sh`, `deploy.sh` and `destroy.sh` also source `_lib.sh`. They don't call `ch` directly, so a change to `ch()` shouldn't affect them. Any other function or variable you change in `_lib.sh` could.

My match was on `ch` as a command word, so a call through a variable or wrapper would not show up. I didn't check for that.

### t5 base 2 (ok)

These scripts call `ch` directly, so changing it could affect them:

- labs/serving/direct-vs-cache/10-ch-setup.sh
- labs/serving/direct-vs-cache/35-server-stats.sh
- labs/serving/direct-vs-cache/90-ch-cleanup.sh

`20-push.sh`, `30-run.sh`, `31-fetch.sh`, `deploy.sh` and `destroy.sh` also source `_lib.sh`, but I found no `ch` call in the lines my search returned. They would only be affected if the change touches other things in `_lib.sh` that they use. Two of them (`deploy.sh`, `destroy.sh`) were found only by the `_lib.sh` search, so I haven't looked at their contents.

`matrix.sh` doesn't source `_lib.sh`. It only uses "ch" as an arm name, so it isn't affected.

I used text search and didn't run the scripts. A call such as `$(ch ...)` or one passed through a variable could be missed.

### t5 loom 1 (ok)

Scripts that call `ch` directly:

- labs/serving/direct-vs-cache/10-ch-setup.sh
- labs/serving/direct-vs-cache/35-server-stats.sh
- labs/serving/direct-vs-cache/90-ch-cleanup.sh

`20-push.sh`, `30-run.sh`, `31-fetch.sh`, `deploy.sh` and `destroy.sh` source `_lib.sh` but don't call `ch`. `matrix.sh` doesn't source it either. Its "ch" hits are only arm names like `ch-qc`. I searched `*.sh` files only, so a call from a non-shell file would not show up. I also didn't check whether `matrix.sh` runs any of the three scripts above.

### t5 loom 2 (ok)

Three scripts call `ch()` directly:

- labs/serving/direct-vs-cache/10-ch-setup.sh
- labs/serving/direct-vs-cache/35-server-stats.sh
- labs/serving/direct-vs-cache/90-ch-cleanup.sh

Five other scripts source `_lib.sh` but never call `ch`, so they would only be hit if your change breaks the file itself (for example a syntax error or a changed `LAB_DIR`):

- labs/serving/direct-vs-cache/20-push.sh
- labs/serving/direct-vs-cache/30-run.sh
- labs/serving/direct-vs-cache/31-fetch.sh
- labs/serving/direct-vs-cache/deploy.sh
- labs/serving/direct-vs-cache/destroy.sh

`matrix.sh` doesn't source `_lib.sh`. Its `ch` is an arm name, not this function.

I searched for `ch` as a command word in the lab's `*.sh` files. I didn't look for indirect calls such as `bash -c` or `xargs`.

### t5 loomblk 1 (ok)

These scripts source `_lib.sh` and call `ch` directly, so a change to `ch()` could affect them:

- labs/serving/direct-vs-cache/10-ch-setup.sh
- labs/serving/direct-vs-cache/35-server-stats.sh
- labs/serving/direct-vs-cache/90-ch-cleanup.sh

`matrix.sh` doesn't count. It never sources `_lib.sh`. The "ch" it mentions is an arm name in a list, and it runs on the client, not through this function.

I didn't check `20-push.sh`, `30-run.sh` or `31-fetch.sh`. They source `_lib.sh`, but my search found no direct `ch` call in them. `deploy.sh` and `destroy.sh` source it too, with no `ch` call found. They could still be affected if they use `load_ch` or other helpers in `_lib.sh`.

### t5 loomblk 2 (ok)

These three scripts call `ch` directly, so a change to it would affect them:

- labs/serving/direct-vs-cache/10-ch-setup.sh
- labs/serving/direct-vs-cache/35-server-stats.sh
- labs/serving/direct-vs-cache/90-ch-cleanup.sh

These source `_lib.sh` but never call `ch`, so they are only affected if you change something else in the file, such as `set -euo pipefail`, `die`, or `load_ch`:

- labs/serving/direct-vs-cache/20-push.sh
- labs/serving/direct-vs-cache/30-run.sh
- labs/serving/direct-vs-cache/31-fetch.sh
- labs/serving/direct-vs-cache/deploy.sh
- labs/serving/direct-vs-cache/destroy.sh

`matrix.sh` doesn't source `_lib.sh`. Its `ch` hits are arm names (`S1_ARMS`, `S2_ARMS`), not the function.

I didn't open every script's body. I matched `ch` at command position by grep, so a call hidden inside a longer construct could have been missed. I also didn't check whether the shell function is exported to subprocesses. A script that runs one of the others as a child process wouldn't see it unless it is exported. The `ch` matches in the non-shell files (Go code, SQL, results) are the arm name or the Go package, not this function.

### t6 base 1 (ok)

Two functions call `num` in `labs/serving/direct-vs-cache/40-report.py`:

- **`f`** (line 43) calls `v = num(v)`.
- **`main`** (line 132) calls `num((r.get("server") or {}).get("cpu_us") or 0)` when it builds a table row.

`num` is defined at line 29. I read this from a grep of the file. Line 132 falls under `main` because no `def` appears between line 77 and that line.

### t6 base 2 (ok)

In `labs/serving/direct-vs-cache/40-report.py`, `num` (defined at line 29) is called by two functions:

- **`f`**: line 43, `v = num(v)`.
- **`main`**: line 132, inside the table-row expression `f(num((r.get("server") or {}).get("cpu_us") or 0) / 1e6, 1)`.

`main` starts at line 77, and no other `def` follows it, so line 132 is inside `main`. I matched the name with grep and didn't read the full file. A call through an alias or a different spelling of the name wouldn't show up.

### t6 loom 1 (ok)

In `labs/serving/direct-vs-cache/40-report.py`, `num` has two callers:

- **`f`** calls it at line 43 (`v = num(v)`). `f` is defined at line 42.
- **`main`** calls it at line 132, in the S3 table's "CH CPU s" column: `f(num((r.get("server") or {}).get("cpu_us") or 0) / 1e6, 1)`. `main` is defined at line 77.

`num` is defined at line 29. Those are its only references in the file. I searched for `num` as a whole word, so a call written another way would not show up. Line 132 is inside `main` because the next `def` after it is at line 77 and none follows.

### t6 loom 2 (ok)

`num` is called from two places in `labs/serving/direct-vs-cache/40-report.py`:

- **`f`** (line 43): `v = num(v)`.
- **`main`** (line 132): `f(num((r.get("server") or {}).get("cpu_us") or 0) / 1e6, 1)`. Line 132 sits after `main` starts at line 77, and no other `def` appears in between, so it is inside `main`.

`num` itself is defined at line 29. The grep for `num(` found no other call sites in the file.

### t6 loomblk 1 (ok)

In `labs/serving/direct-vs-cache/40-report.py`, two functions call `num`:

- **`f`** (line 43) calls `v = num(v)`.
- **`main`** (line 132) calls `num(...)` on `(r.get("server") or {}).get("cpu_us") or 0`. This sits inside the table-row list comprehension, and line 132 falls inside `main`, which starts at line 77.

`num` itself is defined at line 29.

### t6 loomblk 2 (ok)

Two functions call `num` in `labs/serving/direct-vs-cache/40-report.py`:

- **`f`** (defined at lines 42-50) calls it at line 43 with `v = num(v)`.
- **`main`** (defined at line 77) calls it at line 132, in `f(num((r.get("server") or {}).get("cpu_us") or 0) / 1e6, 1)`.

Line 29 is the definition of `num` itself. I found these by grepping the file for `num(`. I didn't check for indirect uses, such as passing `num` as a callback without calling it.
