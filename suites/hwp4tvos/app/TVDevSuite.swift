import UIKit

typealias TVTest = @MainActor (TVDriver) async throws -> Void

/// 시험표 번호 → 시험. 결과는 Library/Suite/results/번호.json 에 하나씩 쓴다(앱이 죽어도 남게).
@objc(TVDevSuite)
final class TVDevSuite: NSObject {
    @MainActor static var tests: [Int: TVTest] = [:]
    @MainActor static func add(_ n: Int, _ run: @escaping TVTest) { tests[n] = run }

    @objc static func start() {
        Task { @MainActor in
            sheet1(); sheet2(); sheet3(); sheet4(); perf1(); perf2(); perf3(); perf4()
            await run()
        }
    }

    @MainActor private static func run() async {
        let t = TVDriver(), fm = FileManager.default
        let out = t.suite.appendingPathComponent("results", isDirectory: true)
        try? fm.createDirectory(at: out, withIntermediateDirectories: true)
        let only = Set((UserDefaults.standard.string(forKey: "tvdev.only") ?? "").split(separator: ",").compactMap { Int($0) })
        await t.sleep(2500)
        for n in tests.keys.sorted() where only.isEmpty || only.contains(n) {
            let file = out.appendingPathComponent("\(n).json")
            if fm.fileExists(atPath: file.path) { continue }
            try? Data("\(n)".utf8).write(to: out.appendingPathComponent("current"), options: .atomic)
            DiagLog.info(.lifecycle, "tvdev test", detail: "n=\(n) begin=1")
            t.checks = []; t.hold = nil; t.perfs = []
            let started = Date()
            var stopped: String?
            await t.goHome()
            t.resetFeatures()
            t.profile(.control)
            UserDefaults.standard.set(true, forKey: "keyboard.setupOffered")
            do { try await tests[n]!(t) } catch { stopped = "\(error)" }
            t.shot("\(n)")
            let ok = stopped == nil && !t.checks.isEmpty && t.checks.allSatisfy(\.ok)
            let row: [String: Any] = ["n": n, "ok": ok, "hold": t.hold ?? "", "stopped": stopped ?? "",
                                      "checks": t.checks.map { ["ok": $0.ok, "text": $0.text] as [String: Any] },
                                      "perf": t.perfs, "ms": Int(Date().timeIntervalSince(started) * 1000), "where": t.whereAmI]
            if let d = try? JSONSerialization.data(withJSONObject: row, options: [.prettyPrinted, .sortedKeys]) {
                try? d.write(to: file, options: .atomic)
            }
            DiagLog.info(.lifecycle, "tvdev test", detail: "n=\(n) ok=\(ok ? 1 : 0)")
        }
        await t.goHome()
        try? Data("done".utf8).write(to: out.appendingPathComponent("done"))
    }
}
