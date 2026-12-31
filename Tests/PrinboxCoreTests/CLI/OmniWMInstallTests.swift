import Foundation
import Testing

@testable import PrinboxCore

/// `prinbox install omniwm` against a config directory of its own.
@Suite struct OmniWMInstallTests {
    let config = FileManager.default.temporaryDirectory.appendingPathComponent("omniwm-\(UUID().uuidString)")
    var feed: URL { config.appendingPathComponent("prinbox.luau") }
    var widget: URL { config.appendingPathComponent("shell/widgets/prinbox/init.luau") }
    var initFile: URL { config.appendingPathComponent("init.luau") }

    func makeConfig(_ files: [String: String] = [:]) throws {
        try FileManager.default.createDirectory(
            at: config.appendingPathComponent("shell"), withIntermediateDirectories: true)
        for (name, text) in files {
            try text.write(to: config.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
    }

    func install(into config: URL?) async throws -> (CLIRunTests.Output, Int32) {
        try await CLIRunTests().run(
            "install omniwm",
            context: makeContext(fetcher: ScriptedFetcher { _ in throw FetchError.offline }, omniwmConfig: config))
    }

    func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func source(_ name: String) throws -> String {
        try text(
            URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Sources/PrinboxCore/OmniWM/\(name)"))
    }

    @Test func aFirstRunWritesTheWidgetAndLoadsIt() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig()
        let (output, code) = try await install(into: config)
        #expect(code == 0)
        #expect(output.standardError == "")
        #expect(try text(feed) == source("prinbox.luau"), "stale copy: run make embed")
        #expect(try text(widget) == source("widget/init.luau"), "stale copy: run make embed")
        #expect(try text(initFile).hasSuffix("require(\"./prinbox\")\n"))
        #expect(output.standardOutput.contains("created \(feed.path)\n"))
        #expect(output.standardOutput.contains("created \(widget.path)\n"))
        #expect(output.standardOutput.contains("created \(initFile.path)\n"))
        #expect(output.standardOutput.contains("Add Widget"))
    }

    @Test func aLaterRunUpdatesOnlyWhatChanged() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig(["shell/shell.luau": "return { trailing = { \"prinbox\", \"clock\" } }\n"])
        _ = try await install(into: config)
        try "-- an older version\n".write(to: widget, atomically: true, encoding: .utf8)
        let (output, code) = try await install(into: config)
        #expect(code == 0)
        #expect(output.standardOutput == "unchanged \(feed.path)\nupdated \(widget.path)\n")
        #expect(try text(widget) == source("widget/init.luau"))
    }

    @Test func anExistingInitFileIsNeverEdited() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        let mine = "omniwm.log(\"mine\")\n-- require(\"./prinbox\")\n"
        try makeConfig(["init.luau": mine])
        let (output, code) = try await install(into: config)
        #expect(code == 0)
        #expect(try text(initFile) == mine)
        #expect(output.standardOutput.contains("add this line to \(initFile.path):\n  require(\"./prinbox\")\n"))
        try (mine + "local inbox = require('./prinbox')\n").write(to: initFile, atomically: true, encoding: .utf8)
        #expect(try await !install(into: config).0.standardOutput.contains("add this line"))
    }

    @Test func aLinkedFileIsWrittenThroughTheLink() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig(["dotfile.luau": "-- old\n"])
        try FileManager.default.createSymbolicLink(
            at: feed, withDestinationURL: config.appendingPathComponent("dotfile.luau"))
        _ = try await install(into: config)
        #expect(try text(config.appendingPathComponent("dotfile.luau")) == source("prinbox.luau"))
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: feed.path).hasSuffix("dotfile.luau"))
    }

    @Test func aLinkWhoseTargetIsMissingIsWrittenThroughToo() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig()
        let dotfiles = config.appendingPathComponent("dotfiles")
        for (link, target) in [(feed, "dotfiles/feed.luau"), (initFile, "dotfiles/init.luau")] {
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: target)
        }
        let (_, code) = try await install(into: config)
        #expect(code == 0)
        #expect(try text(dotfiles.appendingPathComponent("feed.luau")) == source("prinbox.luau"))
        #expect(try text(dotfiles.appendingPathComponent("init.luau")).hasSuffix("require(\"./prinbox\")\n"))
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: feed.path) == "dotfiles/feed.luau")
    }

    @Test func aBlockCommentDoesNotCountAsLoadedOrPlaced() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig([
            "init.luau": "--[[ off for now\nrequire(\"./prinbox\")\n]]\nomniwm.log(\"mine\")\n",
            "shell/shell.luau": "return {\n--[==[\ntrailing = { \"prinbox\" },\n]] ]==]\n}\n",
        ])
        let (output, _) = try await install(into: config)
        #expect(output.standardOutput.contains("add this line"))
        #expect(output.standardOutput.contains("Add Widget"))
    }

    @Test func withoutOmniWMNothingIsWritten() async throws {
        let (output, code) = try await install(into: config)
        #expect(code == 1)
        #expect(output.standardOutput == "")
        #expect(output.standardError == "prinbox: no OmniWM config at \(config.path); start OmniWM once first\n")
        #expect(!FileManager.default.fileExists(atPath: config.path))
        let (none, noneCode) = try await install(into: nil)
        #expect(noneCode == 1)
        #expect(none.standardError == "prinbox: OmniWM runs on macOS only\n")
    }

    @Test func aFileThatCannotBeWrittenIsAnError() async throws {
        defer { try? FileManager.default.removeItem(at: config) }
        try makeConfig(["shell/widgets": "a file where the directory belongs"])
        let (output, code) = try await install(into: config)
        #expect(code == 1)
        #expect(output.standardError.hasPrefix("prinbox: could not write \(widget.path): "))
    }
}
