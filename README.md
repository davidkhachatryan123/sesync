# Safe External Sync - sesync

Back up a folder to an external drive and prove the copy is good.

`sesync` mirrors a source folder to a backup folder with `rsync`, then checks every file against SHA-256 checksums taken from the source. Before each run it also re-checks the existing backup against its saved checksums, so silent corruption on the drive gets caught instead of going unnoticed.

- **Verified copies.** Every file is checksummed at the source and checked again at the backup.
- **Catches bit rot.** The previous backup is verified before anything changes. If it no longer matches, `sesync` stops.
- **Replaced and deleted files are kept.** They move to a timestamped Trash folder next to the backup instead of being erased.
- **Safe to interrupt.** Press Ctrl-C at any time and run the same command again.
- **Source is read-only.** `sesync` never modifies `SOURCE_DIR`.

## Quick start

```bash
bash install.sh                                              # install (see below)
sesync --dry-run ~/Documents /Volumes/Drive/Documents        # preview
sesync ~/Documents /Volumes/Drive/Documents                  # back up and verify
sesync --verify /Volumes/Drive/Documents                     # check the backup later
```

## Installation

Put `sesync` and `install.sh` in the same folder, then run the installer from that folder:

```bash
bash install.sh
```

By default this installs to `/usr/local/bin` and asks for administrator access only if it can't write there. To install somewhere else, for example a folder in your home directory that needs no `sudo`:

```bash
bash install.sh -d ~/.local/bin
```

The installer checks the script for syntax errors, installs it with mode 755, confirms it runs, and warns you if a required tool is missing or the install folder isn't in your `PATH`.

You can also skip installing and run the script in place:

```bash
chmod +x sesync
./sesync --help
```

## Requirements

- **macOS.** The script relies on macOS conventions: the `UTF-8-MAC` character set for filenames and a `/Volumes` mount check. Other systems generally don't provide that character set, so they aren't a supported target.
- `bash`, `rsync`, `shasum`, `iconv`, `find` and `awk`. `sesync` checks for these at startup.
- `rsync` must support `--iconv`. With rsync 3.1 or newer you get a single overall progress line; older versions show per-file progress.

## Usage

```
sesync [options] SOURCE_DIR BACKUP_DIR
sesync --verify [options] BACKUP_DIR
```

| Argument | Meaning |
| --- | --- |
| `SOURCE_DIR` | Folder to back up (never modified) |
| `BACKUP_DIR` | Folder that mirrors `SOURCE_DIR` (created if missing) |

| Option | Meaning |
| --- | --- |
| `-n`, `--dry-run` | Preview changes without writing anything |
| `-c`, `--verify` | Only verify the backup; copy and change nothing |
| `-v`, `--verbose` | List files as they are processed |
| `-q`, `--quiet` | Print only warnings and errors (wins over `--verbose`) |
| `--no-color` | Disable colors (the `NO_COLOR` environment variable also works) |
| `-h`, `--help` | Show help |
| `-V`, `--version` | Show the version |

`--verify` takes only `BACKUP_DIR` and can't be combined with `--dry-run`.

Live progress and colors appear only when output goes to an interactive terminal, so logs and pipes stay clean.

### Examples

```bash
sesync ~/Documents /Volumes/Drive/Documents
sesync --dry-run ~/Photos /Volumes/Drive/Photos
sesync --verify /Volumes/Drive/Documents
```

## What a backup does

Each run goes through four steps:

1. **Verify the existing backup** against the checksums saved by the last run. If anything differs, the run stops with exit status 3 before copying. On a first run there are no saved checksums, so this step is skipped.
2. **Checksum the source files** with SHA-256.
3. **Synchronize** the source into the backup with `rsync`. Files that are new or changed are copied, and files that no longer exist in the source are removed from the backup. Anything replaced or removed is moved to the Trash folder. AppleDouble (`._*`) files are then removed from the backup.
4. **Verify the copy** against the source checksums. If it passes, the new checksums are saved.

Example output:

```
sesync 1.0.0
  Source: /Users/me/Documents
  Backup: /Volumes/Drive/Documents

[1/4] Verifying existing backup
  ✓ 1204 files intact

[2/4] Checksumming source files
  ✓ 1210 files

[3/4] Synchronizing files
  ✓ Synchronized
  ✓ Removed AppleDouble files

[4/4] Verifying the copy
  ✓ 1210 files match the source

Backup complete in 2m 14s
  Checksums: /Volumes/Drive/Checksums/Documents.SHA256SUMS.txt
  Replaced or deleted files (3) kept in: /Volumes/Drive/Trash/Documents/2026-12-15_101500_4242
```

## Where things are stored

`sesync` creates two folders next to `BACKUP_DIR`.

```
/Volumes/Drive/
├── Documents/                          ← BACKUP_DIR (the mirror)
├── Checksums/
│   └── Documents.SHA256SUMS.txt        ← checksums of the last backup
└── Trash/
    └── Documents/
        └── 2026-12-15_101500_4242/     ← files replaced or deleted in one run
```

Because of this layout, `BACKUP_DIR` must be a folder on the drive, not the drive root.

- A new Trash folder is created only on runs where something is replaced or deleted. `sesync` never empties Trash, so delete old runs yourself when you want the space back.
- The checksum file is matched to the backup by folder name and location. If you rename or move the backup folder, move and rename its checksum file to match. Otherwise the next run will skip step 1, and `--verify` will report no saved checksums.
- The checksum file is in the standard `shasum` format, so you can also check a backup by hand:

  ```bash
  cd /Volumes/Drive/Documents
  shasum -a 256 -c ../Checksums/Documents.SHA256SUMS.txt
  ```

## Previewing with `--dry-run`

`--dry-run` shows what a backup would change and writes nothing:

```
Dry run: nothing will be written.
  new     notes/todo.txt
  update  report.docx
  delete  old/draft.txt

  1 new, 1 to update, 1 to delete
```

If the backup folder doesn't exist yet, it reports how many files would be copied.

## Verifying with `--verify`

`sesync --verify BACKUP_DIR` checks every file in the backup against the saved checksums. It also reports files in the backup that the checksums don't cover, such as files someone added by hand. Failures are listed (the first 20, with a count of the rest) and the command exits with status 3. It needs a saved checksum file, so run a backup first.

## Things to know

- **`BACKUP_DIR` is a mirror.** Files in it that aren't in the source are removed (moved to Trash). Use a dedicated folder for each source and don't back up two sources into the same one.
- **`._*` files are skipped.** Any file whose name starts with `._` is never copied or checksummed, and existing ones in the backup are deleted outright, not moved to Trash. This keeps macOS metadata files on drives such as exFAT from cluttering the backup.
- **What is preserved.** File contents and modification times are preserved. Permissions, ownership and extended attributes (such as Finder tags) are not.
- **Filenames.** Names are converted to the macOS Unicode form (`UTF-8-MAC`) so that accented and other composed characters match between the source, the backup and the checksum file.
- **Speed.** `rsync` compares files by checksum (`-c`), and each run verifies the backup twice. Expect every file to be read several times, so large folders take a while. That is the cost of verifying everything.
- **Overlapping folders.** `sesync` refuses to run if the source and backup are inside each other.
- **Mounted drives.** For backups under `/Volumes/NAME`, it checks that the volume is mounted first.

## Exit status

| Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Failure |
| `2` | Bad usage |
| `3` | Verification failed |
| `130` | Interrupted |

## Troubleshooting

**"the backup doesn't match its saved checksums"** (exit 3)
Something in the backup changed since the last run: a file was edited, damaged or deleted. The differing files are listed. To repair, copy good versions into the backup folder and run again. Or delete the checksum file named in the message to skip the check once. The next run then replaces differing files from the source and moves the old versions to Trash.

**"the copy doesn't match the source"** (exit 3)
Verification failed after copying, which can point to a failing drive or cable. Run the backup again. If it keeps happening, check the drive.

**"... is not mounted"**
Connect the drive, or fix the path.

**"BACKUP_DIR must be a folder on the drive, not the drive root"**
Use a subfolder, for example `/Volumes/Drive/Documents` rather than `/Volumes/Drive`.

**Interrupted or "rsync failed"**
Run the same command again. Checksums for unchanged files are kept, and the new set is saved only after the copy has been verified.