# VeraData changelog

## 0.13.1 · 2026-12-27

- Refresh the VeraData app icons for macOS and the iPhone companion with a blue record card and an amber checkmark.

## 0.13.0 · 2026-12-05

- Keep VeraData above other windows with **View › Always on Top**; the setting is remembered across launches.
- Organize custom records into named, searchable categories, including in the iPhone companion. Existing records without a category stay under Other records.
- Set, confirm, and enter vault passwords in a redesigned dialog with wide, labeled secure fields and live validation.
- Download and verify stable releases directly through **Update App…**, then install and relaunch with the previous app kept for recovery.
- Copy the installed version and open the project on GitHub from the Help menu.
- Add privacy-safe cloud setup, publication checks, and compiled portable Swift model tests for Linux development.

Update older VeraData installations manually to this release to enable the in-app installer for future updates. Older Mac and iPhone versions that predate categories cannot read records containing category metadata; update the receiving app before transferring categorized records.

## 0.12.2 · 2026-12-03

- Show the last successful verification time and let users clear verification from the field comparison dialog.
- Keep Copy and Verify buttons aligned, with Format on their left.
- Show copy and other operation confirmations in a fixed area at the bottom of the detail pane, so fields stay in place.

## 0.12.1 · 2026-11-27

- Display the name **核录** in Simplified Chinese on Mac and iPhone. The English display name is **VeraData**.
- Suggest `Database.veradata` when saving a new vault.

## 0.12.0 · 2026-11-27

- Use `.veradata` for both unencrypted and password-protected vaults. Finder displays the VeraData icon for these files. To open an existing `.veradatavault` file, rename its extension to `.veradata`.
- Verify fields while editing or from the record view by pasting source text or comparing a selection. VeraData saves the verification status with the record.
- Build the Mac app and bundled CLI with the macOS 27.2 SDK while keeping macOS 14 as the minimum version.

## 0.11.0 · 2026-11-26

- Use **Save Vault As…** to create an unencrypted or password-protected working vault with records, evidence, presets, settings, and revision history.
- Save a separate readable copy with **Back Up Records as JSON…**.
- Open newer stable versions on GitHub from **Update App…** in the macOS sidebar or VeraData menu.
- Move a built Mac app to Applications with `scripts/install-app.sh` and keep the previous build.

## 0.10.0 · 2026-11-26

- Create, open, lock, and back up separate encrypted .veradata working files containing records, presets, and evidence.
- View selected evidence PDFs and images on iPhone, with a select-all option for evidence under the checked records.
- Display and copy text lists with bullets, with plain text still available in the Format menu.
- Reuse same-record address fields in Mailing lines with placeholders for the recipient, street address, and unit.
- Add the **Work** address type and clarify how to enter international mailing lines.
- Attach a local PDF or image, mark a region, and check several record fields against it in one review.

## 0.9.0 · 2026-11-26

- Preview and apply a versioned change set across records and export presets in one recoverable transaction.
- Inspect, restore, and prune local revision history through the CLI. The desktop app also supports revision preview and restoration.
- Edit individual preset selections from the CLI. Whole-field selections follow current values, and selective list choices keep their fingerprint checks.
- The desktop app reloads external changes when its editing and review sheets are closed.
