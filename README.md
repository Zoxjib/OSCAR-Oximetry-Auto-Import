# OSCAR Oximetry Auto-Import

Linux and Windows launchers that recursively scan an oximetry folder, submit supported recordings to OSCAR 2, then open OSCAR normally (or leave an already-open instance running). Files are submitted individually, so nested folders and split recordings—such as two `.vld` files from an interrupted O2Ring night—are included. The scripts do not move or rename source files.

**Requires OSCAR 2.1.1 or newer.** CSV file import through the Oximetry Wizard requires OSCAR 2.2.0 or newer.

## File types

| File extension | Command-line loader | Intended source
|---|---|---|
| `.bin`, `.vld` | `Viatom` | Wellue/Viatom O2Ring and related devices
| `.spo`, `.spor`, `.spo2` (including `.SpO2`) | `CMS50` by default | Contec CMS50 files saved by SpO2Review / Smart Device Assistant
| `.dat` | `MD300W1` | ChoiceMMed MD300W1 MedView files
| `.csv` | Not submitted by these scripts | Import manually with OSCAR's Oximetry Wizard

Extensions are matched case-insensitively. The CMS50 loader can be changed to `CMS50F37` in either script if that is the loader required for a particular Contec file/device. The `.spo2` extension can be used by more than one device workflow; only leave it routed to CMS50 for Contec files.

### CSV limitation

OSCAR 2.2.0 supports generic oximetry CSV files through **Data → Oximetry Wizard → CSV**, but the current documented `--import` loader list has no `CSV` loader. The scripts therefore log and skip `.csv` files instead of trying an undocumented command. OSCAR accepts one reading per row with date/time, SpO2 and pulse, for example:

```csv
Time,SpO2,Pulse
2026-11-02 02:24:16,96,59
2026-11-02 02:24:20,,
2026-11-02 02:24:24,95,61
```

Wellue O2 Insight Pro CSV exports can be imported through that graphical CSV wizard.

## Linux

1. Copy the script to `~/.local/bin` and make it executable:

   ```bash
   mkdir -p ~/.local/bin
   cp oscar-oximetry-import.sh ~/.local/bin/
   chmod +x ~/.local/bin/oscar-oximetry-import.sh
   ```

2. Edit the **USER CONFIGURATION** section at the top of the script:

   ```bash
   OSCAR_BIN=""                         # Empty finds OSCAR20 in PATH
   OXIMETRY_DIR="$HOME/Oximetry"       # Folder containing source recordings
   OSCAR_PROFILE=""                    # Optional exact profile name
   CMS50_LOADER="CMS50"                # Or CMS50F37 if required
   ```

   For a normal installation, `OSCAR20` should be in `PATH`. For a custom installation, set `OSCAR_BIN` to its command path (for example `/usr/bin/OSCAR20`).

3. Test with OSCAR closed:

   ```bash
   ~/.local/bin/oscar-oximetry-import.sh
   ```

4. To launch from KDE, create a desktop shortcut whose `Exec=` points to the full script path, or copy your installed OSCAR `.desktop` entry into `~/.local/share/applications/` and change its `Exec=` line. Do not edit the package-managed file in `/usr/share/applications/` directly. Pin the new entry to the taskbar if desired.

Log: `~/.local/state/oscar-oximetry-import/launcher.log`

## Windows

1. Copy `oscar-oximetry-import.ps1` to a folder, for example `%USERPROFILE%\Scripts\OSCAR-Oximetry`.

2. Edit the **USER CONFIGURATION** section at the top:

   ```powershell
   $OscarExe = Join-Path $env:ProgramFiles 'OSCAR20\OSCAR.exe'
   $OximetryFolder = Join-Path $HOME 'Oximetry'
   $ProfileName = ''
   $Cms50Loader = 'CMS50'
   ```

   Change `$OscarExe` if OSCAR is installed elsewhere or you use the portable version.

3. Test in PowerShell (adjust the script path):

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$HOME\Scripts\OSCAR-Oximetry\oscar-oximetry-import.ps1"
   ```

4. Create a Windows desktop shortcut with this as its **Target** (adjust the path):

   ```text
   powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%USERPROFILE%\Scripts\OSCAR-Oximetry\oscar-oximetry-import.ps1"
   ```

Log: `%LOCALAPPDATA%\OSCAR-Oximetry-Import\launcher.log`

## Profiles and behavior

- Leave the profile setting blank when OSCAR can select the intended profile automatically. If you have multiple profiles, set the exact profile name or enable automatic loading of the last-used profile in OSCAR.
- The scripts submit every matching file on each launch; they do not keep their own import-history database. Duplicate handling is left to OSCAR's loaders. Keep source files in a folder separate from OSCAR's profile data.
- Ensure files have finished copying/synchronizing before starting the launcher.
- OSCAR stops a multi-file batch at the first failed import. Check the launcher log and OSCAR's own logs if the batch returns a non-zero exit code.
- OSCAR's command-line reference warns that `CMS50`, `CMS50F37` and `MD300W1` may show dialogs on unexpected data. Test those loaders while present at the computer.

## References

- [OSCAR 2 command-line import reference](https://www.sleepfiles.com/OSCAR/ReferenceGuide/command-line.html)
- [OSCAR 2 oximetry formats and CSV reference](https://www.sleepfiles.com/OSCAR/ReferenceGuide/oximetry.html)
- [Apnea Board: Bulk import of SpO2/pulse data from folder?](https://www.apneaboard.com/forums/Thread-Suggestion-Bulk-import-of-SpO2-pulse-data-from-folder)
