import Foundation

/// The block structure of a release note. Inline Markdown (bold, links, code) stays in the text and
/// is rendered by `AttributedString(markdown:)`.
public enum MarkdownBlock: Hashable, Sendable {
    case heading(level: Int, text: String)
    case bullet(text: String)
    case paragraph(text: String)
}

/// Headings (`#` to `###`, deeper ones read as `###`), `-` / `*` bullets with indented
/// continuation lines, and paragraphs separated by blank lines. Everything else is paragraph text.
public func parse(markdown: String) -> [MarkdownBlock] {
    var blocks: [MarkdownBlock] = []
    var paragraph: [String] = []
    var bullet: [String]?

    func flush() {
        if let lines = bullet {
            blocks.append(.bullet(text: lines.joined(separator: " ")))
            bullet = nil
        }
        if !paragraph.isEmpty {
            blocks.append(.paragraph(text: paragraph.joined(separator: " ")))
            paragraph = []
        }
    }

    let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").split(
        separator: "\n", omittingEmptySubsequences: false)
    for raw in lines {
        let line = String(raw)
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            flush()
            continue
        }

        if let heading = headingMatch(trimmed) {
            flush()
            blocks.append(.heading(level: heading.level, text: heading.text))
            continue
        }

        if let item = bulletMatch(trimmed) {
            flush()
            bullet = [item]
            continue
        }

        let indented = line.first == " " || line.first == "\t"
        if bullet != nil, indented {
            bullet?.append(trimmed)
        } else if bullet != nil {
            flush()
            paragraph.append(trimmed)
        } else {
            paragraph.append(trimmed)
        }
    }
    flush()
    return blocks
}

private func headingMatch(_ line: String) -> (level: Int, text: String)? {
    let hashes = line.prefix { $0 == "#" }.count
    guard hashes > 0 else { return nil }
    let rest = line.dropFirst(hashes)
    guard rest.first == " " else { return nil }
    var text = rest.trimmingCharacters(in: .whitespaces)
    while text.hasSuffix("#") { text.removeLast() }
    return (min(hashes, 3), text.trimmingCharacters(in: .whitespaces))
}

private func bulletMatch(_ line: String) -> String? {
    guard let first = line.first, first == "-" || first == "*" || first == "+" else { return nil }
    let rest = line.dropFirst()
    guard rest.first == " " else { return nil }
    return rest.trimmingCharacters(in: .whitespaces)
}
