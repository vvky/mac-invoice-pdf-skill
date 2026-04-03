# mac-invoice-pdf-skill

[中文](./README.md)

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-555555?style=for-the-badge" />
  <img src="https://img.shields.io/badge/License-Apache%202.0-97CA00?style=for-the-badge" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=for-the-badge" />
</p>

Native macOS OCR tools for invoice PDFs.

Create renamed invoice PDF copies by invoice number, export invoice number and amount to CSV, and reuse the same logic as a Codex skill.

No third-party dependencies. No external OCR engine.

## Highlights

- Native Apple OCR via `Vision`
- PDF parsing and rendering via `PDFKit`
- Standalone Swift scripts
- Codex-compatible skill package

## Requirements

- macOS
- Swift
- Apple frameworks:
  - `PDFKit`
  - `Vision`
  - `AppKit`

## Layout

```text
README.md
README.en.md
input/
└── .gitkeep
output/
└── .gitkeep
skill/
├── SKILL.md
└── scripts/
    ├── rename_invoices.swift
    └── export_invoice_csv.swift
```

## Use As Scripts

Pass input and output directories explicitly:

```bash
swift skill/scripts/rename_invoices.swift --input ./input --output ./output
swift skill/scripts/export_invoice_csv.swift --input ./input --output ./output
```

Behavior:

- `rename_invoices.swift` reads PDFs from the input directory and writes renamed PDF copies to the output directory
- `export_invoice_csv.swift` reads PDFs from the input directory and writes `invoice_amounts.csv` to the output directory

## Use As A Codex Skill

The skill entrypoint is:

`skill/SKILL.md`

It is structured as a Codex skill with:

- YAML frontmatter
- bundled executable scripts under `scripts/`

## Output

- Renamed PDF copies
- `invoice_amounts.csv`

## How It Works

1. Open each PDF with `PDFKit`
2. Read embedded page text when available
3. Render each PDF page into an image
4. Run OCR with Apple's `Vision`
5. Extract invoice numbers and amounts with regular expressions

## Notes

- Designed for Chinese invoice PDFs
- Best suited for standard invoice layouts
- OCR accuracy depends on PDF quality
- macOS only
- Input and output directories are controlled by command-line arguments
