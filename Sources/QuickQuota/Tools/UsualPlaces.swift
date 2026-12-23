import Foundation

/// Where things are on most Macs.
enum UsualPlaces {
    /// The folders that the common installers put command line tools in.
    static func toolFolders(home: URL) -> [URL] {
        let nodes = home.appendingPathComponent(".nvm/versions/node")
        let versions = ((try? FileManager.default.contentsOfDirectory(atPath: nodes.path)) ?? [])
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        let inHome = [
            ".local/bin", ".claude/local", ".npm-global/bin", ".volta/bin", ".local/share/mise/shims", ".asdf/shims", ".bun/bin",
            "Library/pnpm", "Library/pnpm/bin",
        ]
        return ["/opt/homebrew/bin", "/usr/local/bin"].map { URL(fileURLWithPath: $0) }
            + inHome.map { home.appendingPathComponent($0) }
            + versions.map { nodes.appendingPathComponent("\($0)/bin") }
            + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"].map { URL(fileURLWithPath: $0) }
    }

    /// The shell the person sees in Terminal.
    static var loginShell: URL? {
        guard let user = getpwuid(getuid()), let shell = user.pointee.pw_shell else { return nil }
        return URL(fileURLWithPath: String(cString: shell))
    }
}
