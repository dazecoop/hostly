import AppKit
import LocalAuthentication
import Observation

/// /etc/hosts: what's on disk, what's in the editor, and whether it may change.
/// Reading needs nothing. Writing goes through the Touch ID helper when it's
/// set up (see Helper), or the system's administrator prompt when it isn't.
@MainActor @Observable
final class HostsStore {
    static let shared = HostsStore()
    nonisolated static let path = "/private/etc/hosts"

    enum Phase: Equatable {
        case idle, unlocking, saving, saved
    }

    var text = ""
    private(set) var onDisk = ""
    private(set) var isUnlocked = false
    private(set) var phase: Phase = .idle
    private(set) var helperInstalled = Helper.isInstalled
    var error: String?

    /// `--demo`: sample content for screenshots; nothing is ever written.
    let isDemo = CommandLine.arguments.contains("--demo")

    var isDirty: Bool { text != onDisk }
    var isBusy: Bool { phase == .unlocking || phase == .saving }

    /// Lines that map an address to names (not blank, not comments).
    var entryCount: Int {
        text.split(whereSeparator: \.isNewline).filter {
            let line = $0.trimmingCharacters(in: .whitespaces)
            return !line.isEmpty && !line.hasPrefix("#")
        }.count
    }

    private init() {
        if isDemo {
            onDisk = Demo.hosts
            text = Demo.hosts
            if CommandLine.arguments.contains("--demo-unlocked") {
                isUnlocked = true
                text = Demo.hosts.replacingOccurrences(
                    of: "api.myapp.test\n", with: "api.myapp.test\n127.0.0.1       staging.myapp.test\n")
            }
        } else {
            load()
        }
    }

    func load() {
        do {
            let contents = try String(contentsOfFile: Self.path, encoding: .utf8)
            onDisk = contents
            text = contents
        } catch {
            self.error = "Couldn't read \(Self.path): \(error.localizedDescription)"
        }
    }

    /// Picks up changes made elsewhere, unless there are edits here to keep.
    func reloadIfClean() {
        guard !isDemo, !isDirty, !isBusy,
              let contents = try? String(contentsOfFile: Self.path, encoding: .utf8),
              contents != onDisk else { return }
        onDisk = contents
        text = contents
    }

    func revert() { text = onDisk }

    func toggleLock() {
        if isUnlocked { isUnlocked = false } else { Task { await unlock() } }
    }

    func unlock() async {
        guard !isUnlocked, !isBusy else { return }
        if isDemo { isUnlocked = true; return }
        phase = .unlocking
        defer { if phase == .unlocking { phase = .idle } }
        do {
            if helperInstalled {
                try await TouchID.confirm("unlock the hosts file")
            } else {
                switch askAboutHelper() {
                case .setUp:
                    try await Helper.install()
                    helperInstalled = Helper.isInstalled
                    guard helperInstalled else { throw Admin.Failure.message("The Touch ID helper didn't install.") }
                case .password:
                    try await Admin.run("/usr/bin/true", prompt: "Hostly wants to make changes to the hosts file.")
                case .cancel:
                    return
                }
            }
            isUnlocked = true
        } catch Admin.Failure.cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    func save() async {
        guard isDirty, !isBusy else { return }
        if !isUnlocked { await unlock() }
        guard isUnlocked else { return }

        phase = .saving
        let started = Date()
        let snapshot = text
        var contents = snapshot
        if !contents.isEmpty, !contents.hasSuffix("\n") { contents += "\n" }

        do {
            if isDemo {
                onDisk = contents
            } else {
                backUp(onDisk)
                if helperInstalled {
                    try await Helper.write(contents)
                } else {
                    try await Admin.write(contents)
                }
                let written = try String(contentsOfFile: Self.path, encoding: .utf8)
                guard written == contents else { throw Admin.Failure.message("The hosts file didn't save as written.") }
                onDisk = written
            }
            if text == snapshot { text = onDisk }   // keep edits made while saving

            // Let "Saving…" read, however fast the write was.
            let elapsed = Date().timeIntervalSince(started)
            if elapsed < 0.6 { try? await Task.sleep(for: .seconds(0.6 - elapsed)) }
            phase = .saved
            try? await Task.sleep(for: .seconds(2))
            if phase == .saved { phase = .idle }
        } catch Admin.Failure.cancelled {
            phase = .idle
        } catch {
            phase = .idle
            self.error = error.localizedDescription
        }
    }

    func removeHelper() async {
        let alert = NSAlert()
        alert.messageText = "Remove the Touch ID helper?"
        alert.informativeText = "Hostly will go back to asking for your password to save. macOS asks for it once more to remove the helper."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try await Helper.remove()
        } catch Admin.Failure.cancelled {
        } catch {
            self.error = error.localizedDescription
        }
        helperInstalled = Helper.isInstalled
        isUnlocked = false
    }

    private enum HelperChoice { case setUp, password, cancel }

    private func askAboutHelper() -> HelperChoice {
        let alert = NSAlert()
        alert.messageText = "Use Touch ID for the hosts file?"
        alert.informativeText = """
        macOS only offers a password for files like /etc/hosts. Hostly can install a tiny helper \
        that does exactly one thing: replace /etc/hosts. After that, Touch ID unlocks editing.

        macOS asks for your password once to install it. Remove it any time from the Hostly menu.
        """
        alert.addButton(withTitle: "Set Up Touch ID")
        alert.addButton(withTitle: "Use Password")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .setUp
        case .alertSecondButtonReturn: return .password
        default: return .cancel
        }
    }

    /// The last version before each save, in Application Support.
    private func backUp(_ contents: String) {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let folder = support.appendingPathComponent("Hostly", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? contents.write(to: folder.appendingPathComponent("hosts.backup"), atomically: true, encoding: .utf8)
    }
}

enum TouchID {
    /// Touch ID, or the Mac's password when Touch ID can't be used (lid closed).
    static func confirm(_ reason: String) async throws {
        let context = LAContext()
        var problem: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
            throw Admin.Failure.message(problem?.localizedDescription ?? "Touch ID isn't available.")
        }
        do {
            try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch let error as LAError where [.userCancel, .appCancel, .systemCancel].contains(error.code) {
            throw Admin.Failure.cancelled
        }
    }
}

/// A root-owned script that replaces /etc/hosts with whatever arrives on its
/// standard input, plus a sudoers rule letting this user run it, and nothing
/// else, without a password. Hostly asks Touch ID before using it.
enum Helper {
    static let path = "/Library/PrivilegedHelperTools/local.hostly.write"
    static let sudoersPath = "/private/etc/sudoers.d/hostly"

    static let script = """
    #!/bin/sh
    # Installed by Hostly. Replaces /etc/hosts with what arrives on stdin.
    set -eu
    umask 022
    staged=/private/etc/hosts.hostly
    /usr/bin/head -c 1048577 > "$staged"
    if [ "$(/usr/bin/stat -f %z "$staged")" -gt 1048576 ]; then
      /bin/rm -f "$staged"; echo "Hosts file too large." >&2; exit 3
    fi
    /usr/sbin/chown root:wheel "$staged"
    /bin/chmod 644 "$staged"
    /bin/mv -f "$staged" /private/etc/hosts
    /usr/bin/dscacheutil -flushcache
    /usr/bin/killall -HUP mDNSResponder 2>/dev/null || true

    """

    static var sudoers: String {
        "\(NSUserName()) ALL=(root) NOPASSWD: \(path)\n"
    }

    /// The helper is there and sudo lets this user run it without a password.
    static var isInstalled: Bool {
        guard FileManager.default.fileExists(atPath: path) else { return false }
        return (try? run(["/usr/bin/sudo", "-n", "-l", path]))?.status == 0
    }

    static func install() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hostly-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let scriptFile = folder.appendingPathComponent("helper")
        let rulesFile = folder.appendingPathComponent("sudoers")
        try script.write(to: scriptFile, atomically: true, encoding: .utf8)
        try sudoers.write(to: rulesFile, atomically: true, encoding: .utf8)

        try await Admin.run("""
        /bin/mkdir -p /Library/PrivilegedHelperTools && \
        /usr/bin/install -o root -g wheel -m 755 \(Admin.quote(scriptFile.path)) \(path) && \
        /usr/sbin/visudo -c -q -f \(Admin.quote(rulesFile.path)) && \
        /usr/bin/install -o root -g wheel -m 440 \(Admin.quote(rulesFile.path)) \(sudoersPath)
        """, prompt: "Hostly wants to install its Touch ID helper.")
    }

    static func remove() async throws {
        try await Admin.run("/bin/rm -f \(sudoersPath) \(path)",
                            prompt: "Hostly wants to remove its Touch ID helper.")
    }

    static func write(_ contents: String) async throws {
        let result = try await Task.detached {
            try run(["/usr/bin/sudo", "-n", path], input: Data(contents.utf8))
        }.value
        guard result.status == 0 else {
            throw Admin.Failure.message(result.error.isEmpty ? "The helper couldn't save the hosts file." : result.error)
        }
    }

    private static func run(_ command: [String], input: Data? = nil) throws -> (status: Int32, error: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command[0])
        process.arguments = Array(command.dropFirst())
        let stdin = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderr
        try process.run()
        if let input { stdin.fileHandleForWriting.write(input) }
        try stdin.fileHandleForWriting.close()
        let errorData = stderr.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: errorData, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Runs a shell command as root through AppleScript's administrator prompt
/// (a password; macOS doesn't offer Touch ID there). Run in-process, so a
/// passed prompt holds for a few minutes.
enum Admin {
    enum Failure: LocalizedError {
        case cancelled
        case message(String)
        var errorDescription: String? {
            switch self {
            case .cancelled: "Cancelled."
            case .message(let text): text
            }
        }
    }

    /// NSAppleScript isn't thread-safe: one queue, one script at a time.
    private static let queue = DispatchQueue(label: "hostly.admin")

    static func run(_ command: String, prompt: String) async throws {
        let source = "do shell script \"\(escape(command))\" with prompt \"\(escape(prompt))\" with administrator privileges"
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            queue.async {
                var info: NSDictionary?
                NSAppleScript(source: source)?.executeAndReturnError(&info)
                guard let info else { return done.resume() }
                if info[NSAppleScript.errorNumber] as? Int == -128 { return done.resume(throwing: Failure.cancelled) }
                let message = info[NSAppleScript.errorMessage] as? String ?? "Couldn't get permission to change the hosts file."
                done.resume(throwing: Failure.message(message))
            }
        }
    }

    /// Without the helper: copy beside the real file, then rename over it.
    static func write(_ contents: String) async throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("hostly-\(UUID().uuidString).hosts")
        try contents.write(to: temp, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: temp) }
        let staged = HostsStore.path + ".hostly"
        try await run("""
        /bin/cp \(quote(temp.path)) \(staged) && \
        /usr/sbin/chown root:wheel \(staged) && \
        /bin/chmod 644 \(staged) && \
        /bin/mv -f \(staged) \(HostsStore.path) || exit 1; \
        /usr/bin/dscacheutil -flushcache; \
        /usr/bin/killall -HUP mDNSResponder 2>/dev/null; exit 0
        """, prompt: "Hostly wants to save the hosts file.")
    }

    /// Single-quotes a path for the shell.
    static func quote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Escapes text for an AppleScript string literal.
    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}

enum Demo {
    static let hosts = """
    ##
    # Host Database
    #
    # localhost is used to configure the loopback interface
    # when the system is booting.  Do not change this entry.
    ##
    127.0.0.1       localhost
    255.255.255.255 broadcasthost
    ::1             localhost

    # Local dev
    127.0.0.1       myapp.test
    127.0.0.1       api.myapp.test
    192.168.1.20    nas.local

    # Focus mode
    0.0.0.0         news.ycombinator.com

    """
}
