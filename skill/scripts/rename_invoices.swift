import AppKit
import Foundation
import PDFKit
import Vision

struct Arguments {
    let inputDirectory: URL
    let outputDirectory: URL
    let debugTargets: Set<String>
}

struct OCRInvoiceRenamer {
    let inputDirectory: URL
    let outputDirectory: URL
    let debugTargets: Set<String>

    func run() throws {
        let fileManager = FileManager.default
        let pdfURLs = try fileManager.contentsOfDirectory(
            at: inputDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        .filter { $0.pathExtension.lowercased() == "pdf" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !pdfURLs.isEmpty else {
            print("输入目录没有 PDF")
            return
        }

        try fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        for pdfURL in pdfURLs {
            do {
                let invoiceNumber = try extractInvoiceNumber(from: pdfURL)
                let targetURL = outputDirectory.appendingPathComponent("\(invoiceNumber).pdf")
                if targetURL == pdfURL {
                    print("保留: \(pdfURL.lastPathComponent)")
                    continue
                }
                guard !fileManager.fileExists(atPath: targetURL.path) else {
                    print("跳过: \(pdfURL.lastPathComponent) -> \(targetURL.lastPathComponent) 已存在")
                    continue
                }
                try fileManager.copyItem(at: pdfURL, to: targetURL)
                print("生成: \(pdfURL.lastPathComponent) -> \(targetURL.lastPathComponent)")
            } catch {
                print("失败: \(pdfURL.lastPathComponent) | \(error.localizedDescription)")
            }
        }
    }

    private func extractInvoiceNumber(from pdfURL: URL) throws -> String {
        guard let document = PDFDocument(url: pdfURL) else {
            throw NSError(domain: "OCRInvoiceRenamer", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "无法打开 PDF"
            ])
        }

        var textCandidates: [String] = []
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            if let pageText = page.string, !pageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                textCandidates.append(pageText)
            }
            if let image = render(page: page) {
                let recognized = try recognizeText(from: image)
                if !recognized.isEmpty {
                    textCandidates.append(recognized)
                }
            }
        }

        let mergedText = textCandidates.joined(separator: "\n")
        if debugTargets.contains(pdfURL.lastPathComponent) {
            print("----- DEBUG OCR: \(pdfURL.lastPathComponent) -----")
            print(mergedText)
            print("----- END DEBUG -----")
        }

        if let value = firstMatch(in: mergedText, patterns: invoicePatterns) {
            return value
        }

        let normalizedText = mergedText.replacingOccurrences(of: " ", with: "")
        if let value = firstMatch(in: normalizedText, patterns: normalizedInvoicePatterns) {
            return value
        }

        throw NSError(domain: "OCRInvoiceRenamer", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "未识别到发票号码"
        ])
    }

    private func render(page: PDFPage) -> CGImage? {
        let pageRect = page.bounds(for: .mediaBox)
        let scale: CGFloat = 3
        let width = Int(pageRect.width * scale)
        let height = Int(pageRect.height * scale)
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

    private func recognizeText(from image: CGImage) throws -> String {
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

    private func firstMatch(in text: String, patterns: [String]) -> String? {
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

    private var invoicePatterns: [String] {
        [
            #"发票号码[:：]?\s*([0-9]{8,20})"#,
            #"票据号码[:：]?\s*([0-9]{8,20})"#,
            #"No\.?\s*[:：]?\s*([0-9]{8,20})"#
        ]
    }

    private var normalizedInvoicePatterns: [String] {
        [
            #"发票号码[:：]?([0-9]{8,20})"#,
            #"票据号码[:：]?([0-9]{8,20})"#,
            #"(?m)^([0-9]{20})$"#,
            #"([0-9]{20})"#
        ]
    }
}

func parseArguments() -> Arguments {
    let fileManager = FileManager.default
    let currentDirectory = URL(fileURLWithPath: fileManager.currentDirectoryPath)
    var inputDirectory = currentDirectory
    var outputDirectory = currentDirectory
    var debugTargets: [String] = []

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
        case "--debug":
            index += 1
            guard index < CommandLine.arguments.count else {
                fputs("缺少 --debug 参数值\n", stderr)
                exit(1)
            }
            debugTargets.append(CommandLine.arguments[index])
        default:
            fputs("未知参数: \(argument)\n", stderr)
            exit(1)
        }
        index += 1
    }

    return Arguments(
        inputDirectory: inputDirectory,
        outputDirectory: outputDirectory,
        debugTargets: Set(debugTargets)
    )
}

let arguments = parseArguments()
do {
    try OCRInvoiceRenamer(
        inputDirectory: arguments.inputDirectory,
        outputDirectory: arguments.outputDirectory,
        debugTargets: arguments.debugTargets
    ).run()
} catch {
    fputs("执行失败: \(error.localizedDescription)\n", stderr)
    exit(1)
}
