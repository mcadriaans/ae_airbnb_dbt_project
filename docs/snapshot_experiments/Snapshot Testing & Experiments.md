# 04. Snapshot Testing & Experiments

## 1. Purpose of This Exercise

The purpose of this exercise is to understand and test how **dbt snapshots capture changes in source data and preserve historical records using Slowly Changing Dimension Type 2 (SCD Type 2)**.

In the Airbnb analytics pipeline, source records can change over time. For example, a booking may initially have a status of `CONFIRMED` and later change to `CANCELLED`.

If we simply overwrite the original record, we lose the ability to see what its previous status was.

dbt snapshots solve this problem by preserving historical versions of records. They allow us to track:

- When a record was first captured.
- When a source record changed.
- When an earlier version stopped being valid.
- When a record was physically deleted from the source.

This exercise uses a separate test environment so that snapshot behaviour can be explored without affecting the main Airbnb pipeline or its production data.

### What we want to demonstrate

Three scenarios are tested:

1. **Initial snapshot:** Capture the original source records.
2. **Record update:** Change an existing booking and verify that dbt creates a new historical version.
3. **Hard delete:** Physically delete a source record and investigate how dbt records the deletion using `hard_deletes='new_record'`.

---

## 2. Isolated Testing Environment

Rather than experimenting with the actual Airbnb source tables, two separate schemas were created inside the existing `AIRBNB` database.

```sql
CREATE SCHEMA IF NOT EXISTS AIRBNB.DBT_TEST;

CREATE SCHEMA IF NOT EXISTS AIRBNB.DBT_TEST_SNAPSHOTS;

SHOW SCHEMAS IN DATABASE AIRBNB;
```

### Purpose of the schemas

| Schema | Purpose |
|---|---|
| `DBT_TEST` | Holds temporary source data used in the experiments. |
| `DBT_TEST_SNAPSHOTS` | Holds the results of the experimental dbt snapshots. |

This separation provides a controlled testing environment.

The test source data and snapshot history are kept separate from the main Airbnb pipeline schemas.

**Important:** These are two schemas within the existing `AIRBNB` database, not separate databases.

---

## 3. Temporary Snapshot File – How to Run the Experiment

The experimental snapshot SQL file is deliberately stored outside the active dbt snapshot directory when it is not being tested.

Its permanent documentation copy is located here:

```text
airbnb_project/
└── docs/
    └── test_bookings_snapshot.sql
```

However, dbt only discovers snapshot SQL files in the directories configured under `snapshot-paths` in `dbt_project.yml`.

In this project, the configured snapshot directory is:

```text
airbnb_project/
└── airbnb_dbt/
    └── snapshots/
```

Therefore, **the test snapshot file must temporarily be copied into the active snapshots folder before running the experiment.**

### Before running the test

1. Locate `test_bookings_snapshot.sql` in `airbnb_project/docs/`.
2. Copy the file into `airbnb_project/airbnb_dbt/snapshots/`.
3. Check that the file is present in the active snapshots directory.
4. Run the experiment using the specific snapshot selector.

```powershell
dbt snapshot --select test_bookings_snapshot
```

This selector instructs dbt to run only the experimental snapshot rather than all snapshots in the project.

### Why do we copy the file?

The file is kept in `docs/` as a reference and record of the experiment.

Copying it into `snapshots/` temporarily makes it discoverable and executable by dbt.

This allows us to experiment with snapshot configurations without permanently mixing test snapshots with the approved production snapshots.

### After testing – Important cleanup

Once all experiments have been completed:

1. Delete `test_bookings_snapshot.sql` from:

   ```text
   airbnb_project/airbnb_dbt/snapshots/
   ```

2. Keep the original copy in:

   ```text
   airbnb_project/docs/test_bookings_snapshot.sql
   ```

3. Confirm that the active snapshots folder contains only the intended project snapshots.

**Do not delete the documentation copy.** Only remove the temporary copy from the active dbt snapshots directory.

This prevents an experimental snapshot from accidentally being included in future project-wide snapshot runs.

---

# 4. Snapshot Testing & Experiments – Worksheets

## 4.1 Create Snapshot Test Source Table

### Objective

Create a small source table containing two sample bookings that can be used to test snapshot behaviour.

The table is created in `AIRBNB.DBT_TEST`.

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST;

CREATE TABLE IF NOT EXISTS TEST_BOOKINGS (
    BOOKING_ID VARCHAR(20) NOT NULL,
    BOOKING_STATUS VARCHAR(30),
    SOURCE_UPDATED_AT TIMESTAMP_NTZ
);
```

### Understanding the table

| Column | Purpose |
|---|---|
| `BOOKING_ID` | Unique identifier for each test booking. |
| `BOOKING_STATUS` | Stores the booking's current status. |
| `SOURCE_UPDATED_AT` | Records when the source record was last updated. |

The most important column for this experiment is `SOURCE_UPDATED_AT`.

We use a timestamp-based snapshot strategy, which means dbt checks this column to determine whether a source record has changed since it was last captured.

### Verify the table structure

```sql
DESC TABLE AIRBNB.DBT_TEST.TEST_BOOKINGS;
```

### Insert two test records

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST;

INSERT INTO TEST_BOOKINGS
    (BOOKING_ID, BOOKING_STATUS, SOURCE_UPDATED_AT)
VALUES
    ('TEST001', 'CONFIRMED', '2026-12-01 09:00:00'),
    ('TEST002', 'CANCELLED', '2026-12-01 09:05:00');
```

### Verify the source records

```sql
SELECT *
FROM AIRBNB.DBT_TEST.TEST_BOOKINGS
ORDER BY BOOKING_ID;
```

### Initial test data

| BOOKING_ID | BOOKING_STATUS | SOURCE_UPDATED_AT |
|---|---|---|
| TEST001 | CONFIRMED | 2026-12-01 09:00:00 |
| TEST002 | CANCELLED | 2026-12-01 09:05:00 |

These two records are used throughout the three experiments.

---

## 4.2 Inspect Initial Snapshot Results

### Objective

Run the experimental dbt snapshot for the first time and verify that dbt captures both source records.

The snapshot configuration uses:

- `unique_key='BOOKING_ID'`
- `strategy='timestamp'`
- `updated_at='SOURCE_UPDATED_AT'`
- `hard_deletes='new_record'`
- Target schema: `DBT_TEST_SNAPSHOTS`

The snapshot reads from the logical dbt source `airbnb_test`, which points to the physical Snowflake table `AIRBNB.DBT_TEST.TEST_BOOKINGS`.

### Run the snapshot

From the dbt project directory in the VS Code PowerShell terminal:

```powershell
dbt snapshot --select test_bookings_snapshot
```

### Inspect the initial snapshot results

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST_SNAPSHOTS;

SELECT *
FROM TEST_BOOKINGS_SNAPSHOT
ORDER BY BOOKING_ID, DBT_VALID_FROM;
```

### What we are looking for

Both source records should appear in the snapshot table.

| Snapshot column | Meaning |
|---|---|
| `DBT_SCD_ID` | Unique identifier for a particular historical version. |
| `DBT_UPDATED_AT` | Timestamp used by dbt to track the source update. |
| `DBT_VALID_FROM` | When this version became valid. |
| `DBT_VALID_TO` | When this version stopped being valid. |
| `DBT_IS_DELETED` | Indicates whether this is a deletion record. |

At initial capture:

- Both records should have `DBT_VALID_FROM` populated.
- Both records should have `DBT_VALID_TO = NULL`.
- Both records should have `DBT_IS_DELETED = FALSE`.

A `NULL` value in `DBT_VALID_TO` indicates that the version is currently valid.

**Result:** The initial snapshot successfully captured both test bookings.

---

## 4.3 Update Source Record for Snapshot Change Testing

### Objective

Test whether dbt detects a change to an existing source record and preserves the previous version in the snapshot history.

For this experiment, we update `TEST001`:

- Original status: `CONFIRMED`
- New status: `CANCELLED`
- Original timestamp: `2026-12-01 09:00:00`
- New timestamp: `2026-12-02 10:00:00`

### Update the source record

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST;

UPDATE TEST_BOOKINGS
SET
    BOOKING_STATUS = 'CANCELLED',
    SOURCE_UPDATED_AT = '2026-12-02 10:00:00'
WHERE BOOKING_ID = 'TEST001';
```

### Verify the source data

```sql
SELECT *
FROM TEST_BOOKINGS
ORDER BY BOOKING_ID;
```

The updated record should now contain the new booking status and timestamp.

### Rerun the snapshot

In the VS Code PowerShell terminal:

```powershell
dbt snapshot --select test_bookings_snapshot
```

### Inspect snapshot history

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST_SNAPSHOTS;

SELECT *
FROM TEST_BOOKINGS_SNAPSHOT
ORDER BY BOOKING_ID, DBT_VALID_FROM;
```

### Expected behaviour

For `TEST001`, dbt should now have two historical versions:

| BOOKING_STATUS | DBT_VALID_FROM | DBT_VALID_TO |
|---|---|---|
| CONFIRMED | 2026-12-01 09:00 | 2026-12-02 10:00 |
| CANCELLED | 2026-12-02 10:00 | NULL |

The original record is not overwritten or removed.

Instead:

1. The original version is closed by setting its `DBT_VALID_TO`.
2. A new version is inserted with the updated booking status.
3. The new version becomes the current version.

`TEST002` remains unchanged and should still have only one version.

**Result:** This experiment demonstrated how dbt snapshots preserve historical versions when source records change. This is SCD Type 2 behaviour.

---

## 4.4 Hard Delete Testing with dbt Snapshots

### Objective

Test how dbt handles a source record that has been physically deleted.

Unlike the previous experiment, where we updated a record, this experiment removes `TEST002` from the source table entirely.

The snapshot configuration includes:

```sql
hard_deletes='new_record'
```

This setting instructs dbt to create a new deletion record when it detects that a previously snapshotted record no longer exists in the source.

### Delete TEST002 from the source

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST;

DELETE FROM TEST_BOOKINGS
WHERE BOOKING_ID = 'TEST002';
```

### Verify the deletion

```sql
SELECT *
FROM TEST_BOOKINGS;
```

`TEST002` should no longer appear in the source table.

### Rerun the snapshot

In the VS Code PowerShell terminal:

```powershell
dbt snapshot --select test_bookings_snapshot
```

### Inspect snapshot history

```sql
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST_SNAPSHOTS;

SELECT
    BOOKING_ID,
    BOOKING_STATUS,
    SOURCE_UPDATED_AT,
    DBT_VALID_FROM,
    DBT_VALID_TO,
    DBT_IS_DELETED
FROM TEST_BOOKINGS_SNAPSHOT
ORDER BY BOOKING_ID, DBT_VALID_FROM;
```
We want to see whether dbt creates a new historical record for `TEST002` to indicate that it was deleted.

With `hard_deletes='new_record'`, the expected behaviour is:

- The original snapshot record is retained.
- Its validity period is closed.
- A new deletion record is created.
- The deletion record has `DBT_IS_DELETED = TRUE`.

This allows the snapshot history to distinguish between a record that is currently active and one that has been physically removed from the source.
### Inspect source table 

```sql
-- TEST002 should no longer appear in the source table 
USE DATABASE AIRBNB;
USE SCHEMA DBT_TEST;

SELECT *
FROM TEST_BOOKINGS
WHERE BOOKING_ID = 'TEST002';
```



---

# 5. Overall Exercise – What We Learned

This exercise demonstrates the three important stages of dbt snapshot behaviour.

| Experiment | What happened | What it demonstrates |
|---|---|---|
| Initial snapshot | Two source records were captured. | Initial historical capture. |
| Record update | TEST001 received a new historical version. | Change detection and SCD Type 2 history. |
| Hard delete | TEST002 was physically removed from the source. | How dbt records source deletions using a deletion marker. |

### Why this matters for the Airbnb project

The Airbnb project uses snapshots to preserve historical information about source records.

This is particularly useful because source data can change over time.

For example:

- A booking can change from confirmed to cancelled.
- A host's information can be updated.
- A listing's attributes can change.
- A record can disappear from the source.

Without historical tracking, these changes could be lost when source data is updated or removed.

Snapshots allow downstream models to use historical information rather than relying only on the latest source state.

This supports more meaningful historical analysis and gives the analytics pipeline a record of how data has changed over time.

### Final cleanup checklist

After completing all snapshot experiments:


- Keep the original `test_bookings_snapshot.sql` in `airbnb_project/docs/`.
- Delete the temporary `test_bookings_snapshot.sql` from `airbnb_project/airbnb_dbt/snapshots/`.
- Confirm that only intended production snapshots remain in the active snapshots folder.
- Confirm that the experimental snapshot is no longer selected by a project-wide snapshot run.
- Keep the test schemas and results as experimental evidence, or clean them up separately if they are no longer needed.

**Important:** Removing the test SQL file from the active snapshots folder does not automatically delete the Snowflake test schemas or snapshot table. Those are separate cleanup decisions.

---

## 6. Key Takeaway

We created an isolated testing environment, captured an initial state, changed a source record, and physically deleted another record.

By inspecting the snapshot history after each operation, we could see how dbt tracks the lifecycle of source records.

This provides a practical foundation for understanding and maintaining the historical snapshot models used in the main Airbnb analytics pipeline.