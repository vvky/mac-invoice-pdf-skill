---
name: mac-invoice-pdf-skill
description: Process invoice PDFs on macOS using native Apple frameworks only. Use this skill when the user wants to rename invoice PDFs by invoice number, extract invoice numbers or amounts, export invoice metadata to CSV, or verify that renamed invoice files match the source PDFs. Prefer the bundled Swift scripts in scripts/.
---

# Mac Invoice PDF Skill

Use this skill for invoice PDF OCR tasks on macOS.

## What This Skill Does

- Create renamed PDF copies as `<invoice_number>.pdf`
- Extract invoice number and amount from invoice PDFs
- Export `invoice_amounts.csv`
- Verify extracted values against filenames and PDF content

## Resources

- `scripts/rename_invoices.swift`
- `scripts/export_invoice_csv.swift`

## Workflow

1. Find the directory that contains the target invoice PDFs.
2. Determine the input directory and output directory.
3. If the user wants renamed invoice PDFs, run `swift <skill-dir>/scripts/rename_invoices.swift --input <input-dir> --output <output-dir>`.
4. If the user wants a CSV export, run `swift <skill-dir>/scripts/export_invoice_csv.swift --input <input-dir> --output <output-dir>`.
5. If the repository also has `/input`, prefer processing PDFs there when the user wants the packaged layout.
6. If the repository also has `/output`, place generated files there when that matches the requested layout.
7. If verification is requested, re-read the PDFs and compare:
   - extracted invoice number vs filename
   - extracted amount vs CSV
8. If extraction fails, inspect OCR text and update the regex rules in the existing Swift scripts directly.

## Constraints

- Use only Apple-native frameworks already used by the scripts: `Foundation`, `PDFKit`, `Vision`, `AppKit`
- Do not add third-party dependencies
- Do not create fallback implementations
- Do not rewrite the scripts from scratch unless the current logic is clearly incorrect

## Expected Result

Report:

- how many PDFs were processed
- whether invoice-number verification passed
- whether amount extraction succeeded
- which files were created or updated
