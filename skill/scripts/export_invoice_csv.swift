import AppKit
import Foundation
import PDFKit
import Vision

struct Arguments {
    let inputDirectory: URL
    let outputDirectory: URL
}

struct InvoiceRecord {
    let invoiceNumber: String
    let amount: String
    let filename: String
}

func render(page: PDFPage) -> CGImage? {
    let rect = page.bounds(for: .mediaBox)
    let scale: CGFloat = 3
    let width = Int(rect.width * scale)
    let height = Int(rect.height * scale)
    guard width > 0, height > 0 else { return nil }
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        return nil
    }
    context.setFillColor(NSColor.white.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.saveGState()
    context.scaleBy(x: scale, y: scale)
    page.draw(with: .mediaBox, to: context)
    context.restoreGState()
    return context.makeImage()
}

func recognizeText(from image: CGImage) throws -> String {
    let request = VNRecognizeTextRequest()
    request.recognitionLanguages = ["zh-Hans", "en-US"]
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false

    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    try handler.perform([request])

    let lines = request.results?
        .compactMap { $0.topCandidates(1).first?.string }
        ?? []
    return lines.joined(separator: "\n")
}

func extractText(from pdfURL: URL) throws -> String {
    guard let document = PDFDocument(url: pdfURL) else {
        throw NSError(domain: "export_invoice_csv", code: 1, userInfo: [
            NSLocalizedDescriptionKey: "无法打开 PDF: \(pdfURL.lastPathComponent)"
        ])
    }

    var chunks: [String] = []
    for pageIndex in 0..<document.pageCount {
        guard let page = document.page(at: pageIndex) else { continue }
        if let pageText = page.string, !pageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            chunks.append(pageText)
        }
        if let image = render(page: page) {
            let recognized = try recognizeText(from: image)
            if !recognized.isEmpty {
                chunks.append(recognized)
            }
        }
    }
    return chunks.joined(separator: "\n")
}

func firstMatch(in text: String, patterns: [String]) -> String? {
    for pattern in patterns {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            continue
        }
        let range = NSRange(text.startIndex..., in: text)
        if let match = regex.firstMatch(in: text, options: [], range: range),
           match.numberOfRanges > 1,
           let resultRange = Range(match.range(at: 1), in: text) {
            return String(text[resultRange])
        }
    }
    return nil
}

func normalizeAmount(_ raw: String) -> String {
    if raw.contains(".") {
        return raw
    }
    guard let value = Int(raw), raw.count >= 3 else {
        return raw
    }
    let yuan = value / 100
    let cents = value % 100
    return String(format: "%d.%02d", yuan, cents)
}

func extractRecord(from pdfURL: URL) throws -> InvoiceRecord {
    let rawText = try extractText(from: pdfURL)
    let normalizedText = rawText.replacingOccurrences(of: " ", with: "")

    let invoicePatterns = [
        #"发票号码[:：]?\s*([0-9]{8,20})"#,
        #"票据号码[:：]?\s*([0-9]{8,20})"#,
        #"(?m)^([0-9]{20})$"#,
        #"([0-9]{20})"#
    ]
    let amountPatterns = [
        #"价税合计（小写）[:：]?[¥￥]?\s*([0-9]+\.[0-9]{2})"#,
        #"（小写）[¥￥]?\s*([0-9]+\.[0-9]{2})"#,
        #"价税合计（大写）.*?（小写）[¥￥]?\s*([0-9]+\.[0-9]{2})"#,
        #"价税合计（大写）.*?[¥￥]\s*([0-9]+\.[0-9]{2})"#
    ]
    let compactAmountPatterns = [
        #"价税合计（小写）[:：]?[¥￥]?([0-9]{3,})"#,
        #"（小写）[¥￥]?([0-9]{3,})"#,
        #"价税合计（大写）.*?（小写）[¥￥]?([0-9]{3,})"#,
        #"价税合计（大写）.*?[¥￥]([0-9]{3,})"#
    ]

    guard let invoiceNumber = firstMatch(in: normalizedText, patterns: invoicePatterns) else {
        throw NSError(domain: "export_invoice_csv", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "未识别到发票号码: \(pdfURL.lastPathComponent)"
        ])
    }

    let amount =
        firstMatch(in: rawText, patterns: amountPatterns) ??
        firstMatch(in: normalizedText, patterns: amountPatterns) ??
        firstMatch(in: normalizedText, patterns: compactAmountPatterns).map(normalizeAmount)

    guard let amount else {
        throw NSError(domain: "export_invoice_csv", code: 3, userInfo: [
            NSLocalizedDescriptionKey: "未识别到金额: \(pdfURL.lastPathComponent)"
        ])
    }

    return InvoiceRecord(invoiceNumber: invoiceNumber, amount: amount, filename: pdfURL.lastPathComponent)
}

func csvEscape(_ value: String) -> String {
    "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
}

let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
func parseArguments() -> Arguments {
    let fileManager = FileManager.default
    let currentDirectory = URL(fileURLWithPath: fileManager.currentDirectoryPath)
    var inputDirectory = currentDirectory
    var outputDirectory = currentDirectory

    var index = 1
    while index < CommandLine.arguments.count {
        let argument = CommandLine.arguments[index]
        switch argument {
        case "--input":
            index += 1
            guard index < CommandLine.arguments.count else {
                fputs("缺少 --input 参数值\n", stderr)
                exit(1)
            }
            inputDirectory = URL(fileURLWithPath: CommandLine.arguments[index], relativeTo: currentDirectory).standardizedFileURL
        case "--output":
            index += 1
            guard index < CommandLine.arguments.count else {
                fputs("缺少 --output 参数值\n", stderr)
                exit(1)
            }
            outputDirectory = URL(fileURLWithPath: CommandLine.arguments[index], relativeTo: currentDirectory).standardizedFileURL
        default:
            fputs("未知参数: \(argument)\n", stderr)
            exit(1)
        }
        index += 1
    }

    return Arguments(inputDirectory: inputDirectory, outputDirectory: outputDirectory)
}

let arguments = parseArguments()
let outputURL = arguments.outputDirectory.appendingPathComponent("invoice_amounts.csv")

let pdfURLs = try FileManager.default.contentsOfDirectory(
    at: arguments.inputDirectory,
    includingPropertiesForKeys: nil,
    options: [.skipsHiddenFiles]
)
.filter { $0.pathExtension.lowercased() == "pdf" }
.sorted { $0.lastPathComponent < $1.lastPathComponent }

var records: [InvoiceRecord] = []
for pdfURL in pdfURLs {
    records.append(try extractRecord(from: pdfURL))
}

let header = "invoice_number,amount,filename"
let rows = records.map { record in
    [
        csvEscape(record.invoiceNumber),
        csvEscape(record.amount),
        csvEscape(record.filename),
    ].joined(separator: ",")
}
let csv = ([header] + rows).joined(separator: "\n") + "\n"
try FileManager.default.createDirectory(at: arguments.outputDirectory, withIntermediateDirectories: true)
try csv.write(to: outputURL, atomically: true, encoding: .utf8)

print("已生成: \(outputURL.lastPathComponent)")
for record in records {
    print("\(record.invoiceNumber)\t\(record.amount)")
}
