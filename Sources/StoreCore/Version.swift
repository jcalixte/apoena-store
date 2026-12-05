import Foundation

/// A release version as the tap and GitHub tags spell it: `v1.2.0`, `1.2`, `1.3.1_1` (a formula
/// revision) or `1.2.0,45` (a cask build suffix). Only the dotted numbers are compared.
public struct Version: Comparable, Hashable, CustomStringConvertible, Sendable {
    public let components: [Int]
    public let description: String

    public init?(_ text: String) {
        var core = text.trimmingCharacters(in: .whitespaces)
        if core.first == "v" || core.first == "V" { core.removeFirst() }
        if let cut = core.firstIndex(where: { $0 == "_" || $0 == "," || $0 == "-" || $0 == "+" }) {
            core = String(core[..<cut])
        }
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        var numbers: [Int] = []
        for part in parts {
            guard let number = Int(part), number >= 0 else { return nil }
            numbers.append(number)
        }
        guard !numbers.isEmpty else { return nil }
        while numbers.count < 3 { numbers.append(0) }
        components = numbers
        description = core
    }

    public static func < (lhs: Version, rhs: Version) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }

    public static func == (lhs: Version, rhs: Version) -> Bool {
        !(lhs < rhs) && !(rhs < lhs)
    }

    public func hash(into hasher: inout Hasher) {
        var trimmed = components
        while trimmed.last == 0 { trimmed.removeLast() }
        hasher.combine(trimmed)
    }
}
