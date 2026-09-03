# Backup format (specification — not yet implemented)

Written now so the schema is designed before the database is, since a backup
format retrofitted onto an existing schema tends to be lossy.

## Container

`pramod_kirana_backup_YYYY_MM_DD_HHmm.zip`

```
manifest.json      schema + app version, timestamp, row counts, checksum
database.sqlite    the Drift database, copied after a WAL checkpoint
preferences.json   SharedPreferences dump
images/            product images referenced by relative path
```

## manifest.json

```json
{
  "backupFormatVersion": 1,
  "databaseSchemaVersion": 1,
  "appVersion": "0.1.0",
  "createdAt": "2026-09-03T10:15:00+05:30",
  "shopName": "Pramod Kirana Store",
  "rowCounts": { "products": 214, "bills": 3820, "khata_entries": 512 },
  "databaseSha256": "..."
}
```

## Restore rules

1. Validate the manifest before touching anything. A missing or unreadable
   manifest aborts with no changes made.
2. Verify the SHA-256 of `database.sqlite`. A corrupt backup must fail loudly
   rather than half-restore.
3. Refuse a `backupFormatVersion` newer than the app understands, with a
   message telling the user to update the app.
4. A `databaseSchemaVersion` older than current is fine — restore it, then run
   the normal Drift migrations forward.
5. Copy the current database aside before replacing it, so a failed restore
   can roll back.
6. Always confirm with the user first. Restore replaces data.

## Creating the backup safely

Close or checkpoint the database before copying the file. Copying a SQLite
database mid-write, with an uncheckpointed `-wal` file left behind, produces a
backup that opens fine and is missing the most recent transactions — the worst
possible failure, because it looks like it worked.
