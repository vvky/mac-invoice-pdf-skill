# mac-invoice-pdf-skill

[English](./README.en.md)

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-555555?style=for-the-badge" />
  <img src="https://img.shields.io/badge/License-Apache%202.0-97CA00?style=for-the-badge" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?style=for-the-badge" />
</p>

基于 macOS 原生能力的发票处理 Skill，可作为脚本直接在 Mac 环境下运行。无第三方依赖，无外部 OCR 引擎。

支持：

- 用发票号码重命名文件
- 导出发票号码和金额到 CSV

## 原理和运行机制

> 使用 `PDFKit` 打开每个 PDF，优先读取 PDF 自带的文字层，将每一页渲染为图片。使用 Apple `Vision` 进行 OCR 文本识别。通过正则表达式提取发票号码和金额。

- `rename_invoices.swift` 从输入目录读取 PDF，在输出目录生成按发票号码命名的新 PDF 文件
- `export_invoice_csv.swift` 从输入目录读取 PDF，在输出目录生成 `invoice_amounts.csv`
- 使用 Apple `Vision` 做 OCR
- 使用 `PDFKit` 处理 PDF
- 使用 `Swift` 语言编写

## 项目结构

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

## 作为脚本直接使用

通过命令行参数显式指定输入目录和输出目录：

以发票号码重命名 PDF 文件：

```bash
swift skill/scripts/rename_invoices.swift --input ./input --output ./output
```

导出发票号码和金额为 CSV：

```bash
swift skill/scripts/export_invoice_csv.swift --input ./input --output ./output
```

## 作为 Codex Skill 使用

skill 入口文件如下，它符合 Codex skill 的基本结构：

`skill/SKILL.md`

- YAML frontmatter
- `scripts/` 目录下的可执行资源

## 说明

- 该 Skill 面向标准版式的中文发票 PDF
- OCR 准确率取决于 PDF 清晰度
- 仅支持 macOS
