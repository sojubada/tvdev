import Foundation

struct CheckResult: Identifiable {
    let id: String
    let title: String
    let ok: Bool
    let detail: String
}

/// 실기기에 설치했을 때 바로 확인할 값: OS·기종, 쓸 수 있는 폴더, 메모리 여유, 네트워크.
enum Checks {
    static func machine() -> String {
        if let sim = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return sim + " (시뮬레이터)" }
        var u = utsname()
        uname(&u)
        return withUnsafePointer(to: &u.machine) { p in
            p.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) }
        }
    }

    static func writable(_ url: URL) -> (Bool, String) {
        let f = url.appendingPathComponent("tvlab-\(UUID().uuidString.prefix(6)).tmp")
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try Data("ok".utf8).write(to: f)
            try FileManager.default.removeItem(at: f)
            return (true, "쓰기 가능")
        } catch let e as NSError {
            return (false, "거부 \(e.domain) \(e.code)")
        }
    }

    static func storage() -> [CheckResult] {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return ["Library/Caches/Diag", "Library/Application Support", "Documents", "tmp"].map {
            let (ok, d) = writable(home.appendingPathComponent($0))
            return CheckResult(id: "dir-\($0)", title: $0, ok: ok, detail: d)
        }
    }

    static func system(availableMB: Int) -> [CheckResult] {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let free = (try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        return [
            CheckResult(id: "os", title: "tvOS", ok: true, detail: "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"),
            CheckResult(id: "machine", title: "기종", ok: true, detail: machine()),
            CheckResult(id: "ram", title: "물리 메모리", ok: true, detail: "\(ProcessInfo.processInfo.physicalMemory / 1_048_576)MB"),
            CheckResult(id: "mem", title: "앱이 더 쓸 수 있는 메모리", ok: true, detail: availableMB > 0 ? "\(availableMB)MB" : "시뮬레이터에서는 측정 안 됨"),
            CheckResult(id: "disk", title: "남은 저장 공간", ok: free > 500_000_000, detail: "\(free / 1_048_576)MB"),
        ]
    }
}
