# Airbnb data pipeline on Snowflake and dbt

New files land in a stage, Snowpipe loads them, a Snowpark check quarantines bad rows, and a Stream and Task merge the good ones into clean tables. dbt then builds Bronze, Silver and Gold tables with full change history. Analysts see Gold only, with host names masked.

The data is a sample of 5,000 bookings, 500 listings and 200 hosts.

```mermaid
flowchart LR
    F[CSV files] --> L[LANDING stage]
    L -->|Snowpipe| R[RAW<br/>every column as text]
    R -->|Streams| T[Task: LOAD_STAGING]
    T --> C{Snowpark<br/>CHECK_BATCH}
    C -->|bad rows + reason| Q[QUARANTINE]
    C -->|good rows, MERGE| S[STAGING]
    Q -.->|parent arrives later| T
    S --> D[dbt: Bronze → Silver → Gold]
    D --> A[Analysts<br/>host names masked]
    D --> V[Secure view and share]
```

## Results

Run on a Snowflake Enterprise trial (AWS, US East Ohio) on December 25, 2026.

| Check | Result |
|---|---|
| Snowpipe auto-load | 5,700 rows loaded with no manual step; the bookings file started loading about 3 seconds after it landed |
| Same files landed twice | 0 extra rows |
| 9 test rows, 5 of them bad | All 5 quarantined, each with the right reason; the other 4 became 3 merged rows (one was an older duplicate) |
| Listing that arrived before its host | Quarantined, then released and merged by itself when the host arrived |
| Failed runs | 3 failed Task runs (a bug in the Snowpark handler) lost no rows; the next run loaded all 5,700 |
| No new data | The Task skips the run, so the warehouse doesn't start |
| `dbt build` | 21 passed, 1 warning, 0 errors |
| Changed booking | Both versions kept in `dim_bookings` (confirmed, then cancelled); still one row in the fact table |
| Role checks | 12 of 12 forbidden actions refused across 3 roles |
| Masking | Analysts see `***MASKED***`, including after `dbt build --full-refresh` |
| Clustering, 60-million-row sample table | 1 of 51 micro-partitions read instead of 48 of 48, and 1.5 MB instead of 294 MB (99.5% less). Run time was about the same (0.5 s) at this size |

The one dbt warning is a source test that flags booking amounts under 200.

## How it works

**Loading.** RAW keeps every column as text, so a badly formatted value still lands and can be explained. `LOAD_STAGING` is one transaction: if any step fails, nothing changes, and the Streams keep their rows for the next run. Hosts load before listings, and listings before bookings.

**Checking.** `snowpark/check_batch.py` looks for missing keys, bad dates and numbers, negative amounts, and rows that point to a host or listing that doesn't exist. It has unit tests that run without Snowflake.

**Modeling.** dbt's incremental models re-read a 3-day window and merge on a unique key, so late rows aren't skipped or duplicated. Three snapshots keep change history (SCD Type 2). The fact table joins only to current rows.

**Access.**

| Role | Can do |
|---|---|
| `AIRBNB_LOADER` | Load RAW and STAGING, run the Task |
| `AIRBNB_TRANSFORMER` | Read STAGING, build Bronze, Silver and Gold with dbt |
| `AIRBNB_ANALYST` | Read Gold, with host names masked |

**Cost.** Two XSMALL warehouses that stop after 60 seconds, under a monitor that suspends them at 10 credits a month. The whole build and every check above used 0.88 credits on these two warehouses, plus 0.12 on the default one. Snowpipe is billed separately.

## Run it

You need a Snowflake Enterprise account, because masking policies aren't in Standard. In a Snowflake worksheet, run `snowflake/00_git_repo.sql`, then run the rest straight from this repo:

```sql
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/01_setup.sql;
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/02_snowpipe.sql;
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/03_check_batch.sql;
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/04_load_staging.sql;
ALTER TASK AIRBNB.OPS.LOAD_STAGING_TASK RESUME;
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/load_sample.sql USING (branch => 'main');
-- wait about 2 minutes
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/05_dbt_build.sql USING (branch => 'main');
EXECUTE IMMEDIATE FROM @AIRBNB.PUBLIC.REPO/branches/main/snowflake/06_secure_share.sql;
ALTER TASK AIRBNB.OPS.LOAD_STAGING_TASK SUSPEND;
```

- `snowflake/checks/` holds the bad-row, late-host and role checks.
- `snowflake/07_clustering_test.sql` is meant to be run statement by statement in a worksheet.
- `snowflake/99_teardown.sql` removes everything.
- To run dbt on your own computer, copy `aws_dbt_snowflake_project/ExampleProfiles.yml` to `~/.dbt/profiles.yml`. It uses key-pair sign-in and environment variables.

Unit tests: `pip install "snowflake-snowpark-python[localtest]" pytest && pytest tests`

## Known limitations

- **S3 isn't connected.** `infra/terraform` and `snowflake/s3_option` set up a private S3 bucket and a read-only role for Snowflake. The Terraform was applied, but Snowflake was refused: AWS's [managed policy for "Project" accounts](https://docs.aws.amazon.com/accounts/latest/reference/scps-and-rcps-for-projects.html) blocks every outside account from S3 and from assuming roles, and it can't be changed. It needs a standard AWS account. Until then, files land in a Snowflake stage.
- The share has no second account on it, so nobody outside this account has read from it.
- `dim_hosts` covers only hosts with at least one booking, because it's built from the joined bookings table (189 of the 200 sample hosts).
- A changed row needs a new `created_at` to reach dbt, because the source has no `updated_at`.
- dbt is started by hand, not by the Task.
- The Airbnb tables are too small for clustering to help, which is why that test uses Snowflake's sample data.
