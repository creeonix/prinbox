import Foundation

/// `prinbox install omniwm`: copies the bar widget, which travels inside the binary, into OmniWM's config
/// (docs/omniwm.md). The two widget files are ours and always replaced; `init.luau` and `shell.luau` are the
/// user's, so the first is only created when missing and what is left to do in them is printed.
struct OmniWMInstaller {
    struct Failure: Error {
        let message: String
    }

    static let loadLine = #"require("./prinbox")"#

    let config: URL

    /// The report for stdout: a line per file, then the steps left to the user.
    func install() throws -> String {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: config.path, isDirectory: &isDirectory), isDirectory.boolValue
        else { throw Failure(message: "no OmniWM config at \(config.path); start OmniWM once first") }
        var report = [
            try write(Data(PackageResources.prinbox_luau), to: "prinbox.luau"),
            try write(Data(PackageResources.init_luau), to: "shell/widgets/prinbox/init.luau"),
        ]
        var steps: [String] = []
        let initFile = config.appendingPathComponent("init.luau")
        if !FileManager.default.fileExists(atPath: initFile.path) {
            let text = "-- Feeds the prinbox bar widget (prinbox install omniwm).\n\(Self.loadLine)\n"
            report.append(try write(Data(text.utf8), to: "init.luau"))
        } else if !code(in: initFile).contains("./prinbox") {
            steps.append("add this line to \(initFile.path):\n  \(Self.loadLine)")
        }
        if !code(in: config.appendingPathComponent("shell/shell.luau")).contains("\"prinbox\"") {
            steps.append("add prinbox to the bar: OmniWM's Settings > Styles & Widgets > Bar > Add Widget…")
        }
        if !steps.isEmpty { report.append("\nLeft to do:") }
        return (report + steps.map { "- \($0)" }).joined(separator: "\n") + "\n"
    }

    private func write(_ data: Data, to path: String) throws -> String {
        let shown = config.appendingPathComponent(path)
        let file = target(of: shown)
        let old = try? Data(contentsOf: file)
        if old == data { return "unchanged \(shown.path)" }
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
        } catch {
            throw Failure(message: "could not write \(shown.path): \(error.localizedDescription)")
        }
        return "\(old == nil ? "created" : "updated") \(shown.path)"
    }

    /// Where a link points: a config kept in a dotfiles repository is linked into place, and an atomic write would
    /// replace the link. `resolvingSymlinksInPath` leaves a link alone when its target does not exist yet.
    private func target(of file: URL) -> URL {
        var file = file
        for _ in 0..<16 {
            guard let link = try? FileManager.default.destinationOfSymbolicLink(atPath: file.path) else { break }
            file = URL(fileURLWithPath: link, relativeTo: file.deletingLastPathComponent()).absoluteURL
        }
        return file
    }

    /// The file without its comments; empty when it cannot be read.
    private func code(in file: URL) -> String {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return "" }
        return text.replacingOccurrences(
            of: #"--\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*"#, with: "", options: .regularExpression)
    }
}
