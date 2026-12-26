import Foundation
import AppKit

/// Errors surfaced by Keynote automation. Messages are actionable per the
/// keynote-mcp-server spec ("Failures surface as structured actionable
/// errors") — full mapping lives in `map(errorDict:)`.
enum KeynoteError: Error, LocalizedError, Equatable {
    case keynoteNotAvailable
    case permissionDenied
    case scriptError(number: Int, message: String)
    case slideOutOfRange(index: Int, count: Int)

    var errorDescription: String? {
        switch self {
        case .keynoteNotAvailable:
            return "Keynote is not installed or not scriptable on this machine. "
                + "Install Keynote from the Mac App Store (baseline: macOS 26 + current Keynote)."
        case .permissionDenied:
            return "Automation permission denied. Grant it in System Settings → "
                + "Privacy & Security → Automation → CheKeynoteMCP → Keynote, then retry."
        case .scriptError(let number, let message):
            return "AppleScript error \(number): \(message)"
        case .slideOutOfRange(let index, let count):
            return "slide_index \(index) 超出範圍（簡報共 \(count) 張）"
        }
    }
}

/// Single choke point for ALL Keynote automation (design D2 — Keynote
/// scripting is not concurrency-safe, so serialization is structural: every
/// tool handler awaits this actor). Scripts execute via in-process
/// NSAppleScript (design D1 — never a subprocess), and user content enters
/// script source only through `quoted(_:)` (design D3 — the single audited
/// quoting helper; the injection corpus in ScriptGenerationTests pins it).
actor KeynoteController {

    /// Keynote 15.3+ ("Apple 創作坊" / Creator Studio era, macOS 26 baseline)
    /// ships as bundle id `com.apple.Keynote`; the pre-15.3 iWork id is kept
    /// as a fallback. CFBundleName stays "Keynote", so script targeting by
    /// name (`tell application "Keynote"`) is unaffected by the rebrand.
    /// Internal (not private) so the `--setup` / `--check-tcc` flow
    /// (`SetupRunner`, `AutomationPermission`) can target the same ids.
    static let keynoteBundleIDs = ["com.apple.Keynote", "com.apple.iWork.Keynote"]

    // MARK: - Availability

    nonisolated func isKeynoteInstalled() -> Bool {
        Self.installedKeynoteBundleID() != nil
    }

    /// The bundle id of the installed Keynote (first match, current id
    /// preferred), or nil if Keynote is not installed. The automation-consent
    /// flow targets the *installed* id so the TCC dialog names the right app.
    nonisolated static func installedKeynoteBundleID() -> String? {
        keynoteBundleIDs.first {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
        }
    }

    // MARK: - Script execution (in-process, D1)

    /// Executes AppleScript source in-process and returns the result
    /// descriptor. Throws `KeynoteError` with actionable messages.
    @discardableResult
    func run(_ source: String) throws -> sending NSAppleEventDescriptor {
        guard isKeynoteInstalled() else { throw KeynoteError.keynoteNotAvailable }
        var errorDict: NSDictionary?
        let script = NSAppleScript(source: source)
        guard let result = script?.executeAndReturnError(&errorDict) else {
            throw Self.map(errorDict: errorDict)
        }
        return result
    }

    /// Exports one slide: skips the others, exports, and puts the saved
    /// skipped states back, also when the export fails. One actor method with
    /// no suspension point, so no other tool call can run in between and save
    /// (or change) the temporary states.
    func exportSingleSlide(_ keep: Int, documentName: String, exportScript: String) throws {
        let states = try run(KeynoteScripts.readSkippedStates(documentName: documentName))
        let count = states.numberOfItems
        let saved = count > 0 ? (1...count).map { states.atIndex($0)?.booleanValue ?? false } : []
        guard saved.indices.contains(keep - 1) else {
            throw KeynoteError.slideOutOfRange(index: keep, count: saved.count)
        }
        let restore = KeynoteScripts.restoreSkippedStates(documentName: documentName, states: saved)
        do {
            try run(KeynoteScripts.skipAllExcept(documentName: documentName, keepIndex: keep, slideCount: saved.count))
            try run(exportScript)
        } catch {
            _ = try? run(restore)
            throw error
        }
        try run(restore)
    }

    /// Maps an NSAppleScript error dictionary to a structured KeynoteError.
    /// -1743 (errAEEventNotPermitted, macOS 10.14+) and -10004
    /// (errAEPrivilegeError) are the TCC / privilege family; everything else
    /// carries Keynote's own number + message. -1719 is errAEIllegalIndex —
    /// what a slide number past the end of the deck gives — and only means a
    /// missing permission when the message says so.
    static func map(errorDict: NSDictionary?) -> KeynoteError {
        guard let errorDict else {
            return .scriptError(number: -1, message: "Script execution failed with no error detail")
        }
        let number = errorDict[NSAppleScript.errorNumber] as? Int ?? -1
        let message = errorDict[NSAppleScript.errorMessage] as? String ?? "Unknown AppleScript error"
        if number == -1743 || number == -10004
            || message.localizedCaseInsensitiveContains("not allowed")
            || message.localizedCaseInsensitiveContains("not authorized") {
            return .permissionDenied
        }
        return .scriptError(number: number, message: message)
    }

    // MARK: - Quoting (D3 — the single audited helper)

    /// AppleScript string-literal quoting: backslash first, then double
    /// quote; wraps in quotes. Newlines are legal inside AppleScript string
    /// literals and pass through untouched, as do emoji / CJK (NSAppleScript
    /// source is an NSString). This is the ONLY path by which user content
    /// enters script source.
    nonisolated static func quoted(_ value: String) -> String {
        var escaped = value.replacingOccurrences(of: "\\", with: "\\\\")
        escaped = escaped.replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    // MARK: - Batching (D4 — ~430ms per AppleEvent; group multi-slide work)

    /// Partitions items into fixed-size batches preserving order.
    /// Spec example: 45 items, size 20 → [20, 20, 5].
    nonisolated static func batches<T>(_ items: [T], size: Int = 20) -> [[T]] {
        precondition(size > 0, "batch size must be positive")
        guard !items.isEmpty else { return [] }
        return stride(from: 0, to: items.count, by: size).map {
            Array(items[$0..<min($0 + size, items.count)])
        }
    }
}
