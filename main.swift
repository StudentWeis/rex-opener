import AppKit
import Foundation
import UniformTypeIdentifiers

struct OpenerConfig: Codable {
    var rexBundleID: String?
    var command: [String]
    var env: [String: String]?
    var logEnabled: Bool?
}

let appSupportDir: URL = {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    return base.appendingPathComponent("rex-opener", isDirectory: true)
}()
let logFile = appSupportDir.appendingPathComponent("rex-opener.log")
let handlersFile = appSupportDir.appendingPathComponent("original-handlers.json")
let configFile: URL = {
    let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"]
    let base = xdg.map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
    return base.appendingPathComponent("rex-opener/config.json")
}()

func ensureAppSupportDir() {
    try? FileManager.default.createDirectory(at: appSupportDir, withIntermediateDirectories: true)
}

func loadConfig() -> OpenerConfig? {
    guard let data = try? Data(contentsOf: configFile) else { return nil }
    return try? JSONDecoder().decode(OpenerConfig.self, from: data)
}

func log(_ message: String, enabled: Bool = true) {
    guard enabled else { return }
    ensureAppSupportDir()
    let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(message)\n"
    guard let data = line.data(using: .utf8) else { return }
    if FileManager.default.fileExists(atPath: logFile.path) {
        if let handle = try? FileHandle(forWritingTo: logFile) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        }
    } else {
        try? data.write(to: logFile)
    }
}

func loadOriginalHandlers() -> [String: String] {
    guard let data = try? Data(contentsOf: handlersFile),
          let dict = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
        return [:]
    }
    return dict
}

func saveOriginalHandlers(_ dict: [String: String]) throws {
    ensureAppSupportDir()
    let data = try JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: handlersFile)
}

func runCommand(_ command: [String], extraEnv: [String: String] = [:]) -> (Int32, Data, Data) {
    guard let executable = command.first else {
        return (-1, Data(), "Empty command".data(using: .utf8) ?? Data())
    }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: executable)
    proc.arguments = Array(command.dropFirst())
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    for (k, v) in extraEnv { env[k] = v }
    proc.environment = env
    let outPipe = Pipe()
    let errPipe = Pipe()
    proc.standardOutput = outPipe
    proc.standardError = errPipe
    do {
        try proc.run()
        proc.waitUntilExit()
    } catch {
        return (-1, Data(), "\(error)".data(using: .utf8) ?? Data())
    }
    return (proc.terminationStatus, outPipe.fileHandleForReading.readDataToEndOfFile(), errPipe.fileHandleForReading.readDataToEndOfFile())
}

func registerExtensions(_ exts: [String]) async {
    let appURL = Bundle.main.bundleURL
    var saved = loadOriginalHandlers()
    for ext in exts {
        let cleanExt = ext.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard let utType = UTType(filenameExtension: cleanExt) else {
            print("Unknown extension: \(cleanExt)")
            continue
        }
        if saved[utType.identifier] == nil,
           let currentApp = NSWorkspace.shared.urlForApplication(toOpen: utType),
           currentApp.standardizedFileURL != appURL.standardizedFileURL {
            saved[utType.identifier] = currentApp.path
        }
        do {
            try await NSWorkspace.shared.setDefaultApplication(at: appURL, toOpen: utType)
            print("Registered .\(cleanExt) (\(utType.identifier)) -> \(appURL.lastPathComponent) (saved original: \(saved[utType.identifier] ?? "none"))")
        } catch {
            print("Failed to register .\(cleanExt): \(error)")
        }
    }
    try? saveOriginalHandlers(saved)
}

func unregisterAll() async {
    let saved = loadOriginalHandlers()
    if saved.isEmpty {
        print("No saved original handlers in \(handlersFile.path)")
        return
    }
    for (identifier, appPath) in saved {
        guard let utType = UTType(identifier) else { continue }
        let appURL = URL(fileURLWithPath: appPath)
        do {
            try await NSWorkspace.shared.setDefaultApplication(at: appURL, toOpen: utType)
            print("Restored \(identifier) -> \(appPath)")
        } catch {
            print("Failed to restore \(identifier): \(error)")
        }
    }
}

func findFallbackApp(for url: URL) -> URL? {
    let saved = loadOriginalHandlers()
    if let resourceValues = try? url.resourceValues(forKeys: [.contentTypeKey]),
       let utType = resourceValues.contentType,
       let path = saved[utType.identifier] {
        return URL(fileURLWithPath: path)
    }
    if let utType = UTType(filenameExtension: url.pathExtension),
       let path = saved[utType.identifier] {
        return URL(fileURLWithPath: path)
    }
    let selfURL = Bundle.main.bundleURL.standardizedFileURL
    return NSWorkspace.shared.urlsForApplications(toOpen: url).first {
        $0.standardizedFileURL != selfURL
    }
}

func targetString(from url: URL) -> String {
    let path = url.path
    if let fragment = url.fragment {
        let pattern = #"^L?(\d+)(?:C(\d+))?$"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: fragment, range: NSRange(fragment.startIndex..., in: fragment)) {
            let line = String(fragment[Range(match.range(at: 1), in: fragment)!])
            if let colRange = Range(match.range(at: 2), in: fragment) {
                return "\(path):\(line):\(fragment[colRange])"
            }
            return "\(path):\(line)"
        }
    }
    return path
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        let config = loadConfig()
        let rexBundleID = config?.rexBundleID ?? "com.superlogical.rex"
        let logging = config?.logEnabled ?? true
        let frontApp = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        log("open urls=\(urls.map { $0.absoluteString }) frontmost=\(frontApp)", enabled: logging)

        guard frontApp == rexBundleID, let cmd = config?.command, !cmd.isEmpty else {
            if frontApp == rexBundleID && config == nil {
                log("missing config at \(configFile.path); falling back", enabled: logging)
            }
            for url in urls {
                if let fallback = findFallbackApp(for: url) {
                    log("forwarding \(url.path) -> \(fallback.path)", enabled: logging)
                    NSWorkspace.shared.open([url], withApplicationAt: fallback, configuration: NSWorkspace.OpenConfiguration())
                } else {
                    log("no fallback app found for \(url.path)", enabled: logging)
                }
            }
            NSApp.terminate(nil)
            return
        }

        let t0 = CFAbsoluteTimeGetCurrent()
        for url in urls {
            let target = targetString(from: url)
            let (status, out, err) = runCommand(cmd + [target], extraEnv: config?.env ?? [:])
            let elapsed = String(format: "%.3f", CFAbsoluteTimeGetCurrent() - t0)
            let outStr = String(data: out, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let errStr = String(data: err, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            log("cmd target=\(target) elapsed=\(elapsed)s exit=\(status) out=\(outStr) err=\(errStr)", enabled: logging)
        }
        NSApp.terminate(nil)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            NSApp.terminate(nil)
        }
    }
}

let args = CommandLine.arguments
if args.count >= 2 && args[1] == "--register" {
    let exts = Array(args.dropFirst(2))
    let sem = DispatchSemaphore(value: 0)
    Task {
        await registerExtensions(exts.isEmpty ? ["md"] : exts)
        sem.signal()
    }
    sem.wait()
    exit(0)
} else if args.count >= 2 && args[1] == "--unregister" {
    let sem = DispatchSemaphore(value: 0)
    Task {
        await unregisterAll()
        sem.signal()
    }
    sem.wait()
    exit(0)
} else if args.count >= 2 && (args[1] == "--help" || args[1] == "-h") {
    print("""
    Usage: RexOpener [options]
      --register <ext...>   Set RexOpener as default app for extensions (saves originals)
      --unregister          Restore all saved original default apps
    Config: \(configFile.path)
    """)
    exit(0)
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
