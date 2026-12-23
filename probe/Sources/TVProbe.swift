import XCTest

/// scenarios/*.json 을 읽어 리모컨 동작을 순서대로 실행하고 결과를 scenario.json 으로 남긴다.
struct Step: Decodable {
    var name: String?
    var press: String?          // up down left right select menu playPause home
    var times: Int?
    var hold: Double?
    var wait: Double?
    var waitFor: String?        // 식별자 또는 글자
    var gone: String?
    var focus: String?          // 포커스가 있어야 할 식별자 또는 글자. "*" 는 아무 곳이나
    var shot: String?
    var background: Double?     // 홈으로 나갔다가 n초 뒤 복귀
    var relaunch: Bool?
    var random: Int?            // 무작위 버튼 n회
    var seed: UInt64?
    var state: String?          // running | exited
    var timeout: Double?
}

struct Row: Encodable { let index: Int; let verdict: String; let name: String; let detail: String }

struct LCG: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s ^ (s >> 31) }
}

final class TVProbe: XCTestCase {
    private let env = ProcessInfo.processInfo.environment
    private var rows: [Row] = []
    private var out: URL { URL(fileURLWithPath: env["TVDEV_OUT"] ?? NSTemporaryDirectory()) }
    private lazy var app = XCUIApplication(bundleIdentifier: env["TVDEV_BUNDLE_ID"] ?? "")

    override func setUp() { continueAfterFailure = true }

    func testScenario() throws {
        let path = try XCTUnwrap(env["TVDEV_SCENARIO"], "TVDEV_SCENARIO 없음")
        let steps = try JSONDecoder().decode([Step].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        app.launchArguments = (env["TVDEV_ARGS"] ?? "").split(separator: "\n").map(String.init)
        app.launch()
        for (i, s) in steps.enumerated() {
            let t0 = Date()
            let (ok, detail) = run(s)
            let secs = String(format: "%.1f초", Date().timeIntervalSince(t0))
            rows.append(Row(index: i + 1, verdict: ok ? "PASS" : "FAIL", name: s.name ?? "단계",
                            detail: detail.isEmpty ? secs : "\(detail), \(secs)"))
            save()   // 도중에 죽어도 여기까지는 남는다
            if !ok { snap(String(format: "%02d-FAIL", i + 1)) }
        }
        let failed = rows.filter { $0.verdict == "FAIL" }
        XCTAssertTrue(failed.isEmpty, "실패 \(failed.count)건: \(failed.map(\.name).joined(separator: ", "))")
    }

    private func run(_ s: Step) -> (Bool, String) {
        let limit = s.timeout ?? 10
        var notes: [String] = []
        if s.relaunch == true { app.terminate(); app.launch() }
        if let b = s.press {
            guard let k = Self.button(b) else { return (false, "모르는 버튼 \(b)") }
            for _ in 0..<(s.times ?? 1) {
                if let h = s.hold { XCUIRemote.shared.press(k, forDuration: h) } else { XCUIRemote.shared.press(k) }
                usleep(350_000)
            }
            notes.append("\(b)×\(s.times ?? 1)")
        }
        if let n = s.random {
            var g = LCG(s: s.seed ?? 20261223)
            let pool = ["up", "down", "left", "right", "select", "playPause"]
            for i in 0..<n {
                let b = pool.randomElement(using: &g)!
                XCUIRemote.shared.press(Self.button(b)!)
                usleep(150_000)
                if app.state != .runningForeground { return (false, "\(i + 1)번째 \(b) 뒤 앱이 전면에서 사라짐") }
            }
            notes.append("무작위 \(n)회")
        }
        if let d = s.background {
            XCUIRemote.shared.press(.home)
            guard app.wait(for: .runningBackground, timeout: limit) || app.wait(for: .runningBackgroundSuspended, timeout: limit)
            else { return (false, "홈으로 나가지 않음: \(Self.label(app.state))") }
            Thread.sleep(forTimeInterval: d)
            app.activate()
            guard app.wait(for: .runningForeground, timeout: limit) else { return (false, "복귀 실패: \(Self.label(app.state))") }
            notes.append("\(Int(d))초 뒤 복귀")
        }
        if let w = s.wait { Thread.sleep(forTimeInterval: w) }
        if let q = s.waitFor {
            guard find(q).waitForExistence(timeout: limit) else { return (false, "'\(q)' 가 \(Int(limit))초 안에 나타나지 않음") }
            notes.append("'\(q)' 표시")
        }
        if let q = s.gone {
            let end = Date().addingTimeInterval(limit)
            while find(q).exists { if Date() > end { return (false, "'\(q)' 가 계속 남아 있음") }; usleep(300_000) }
            notes.append("'\(q)' 사라짐")
        }
        if let q = s.focus {
            let end = Date().addingTimeInterval(limit)
            var now = ""
            while true {
                now = focused()
                if q == "*" ? !now.isEmpty : now.contains(q) { break }
                if Date() > end { return (false, "포커스 기대 '\(q)', 실제 '\(now.isEmpty ? "없음" : now)'") }
                usleep(300_000)
            }
            notes.append("포커스 \(now)")
        }
        if let n = s.shot { snap(n) }
        if s.state == "exited" {
            // app.state 를 되풀이해 읽기만 하면 옛 값이 남는다. wait(for:) 로 갱신시킨다.
            let end = Date().addingTimeInterval(limit)
            while !(app.wait(for: .runningBackground, timeout: 1) || app.wait(for: .runningBackgroundSuspended, timeout: 1)
                    || app.wait(for: .notRunning, timeout: 1)) {
                if Date() > end { return (false, "앱이 계속 전면에 있음") }
            }
            notes.append(Self.label(app.state))
        } else if app.state != .runningForeground {
            return (false, "앱이 전면에 없음: \(Self.label(app.state))")
        }
        return (true, notes.joined(separator: ", "))
    }

    private func find(_ q: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR label CONTAINS %@", q, q)).firstMatch
    }

    private func focused() -> String {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
        guard e.exists else { return "" }
        // 표의 줄은 자기 글자가 비어 있다. 안에 든 글자를 대신 읽는다.
        let label = e.label.isEmpty ? e.staticTexts.allElementsBoundByIndex.prefix(2).map(\.label).joined(separator: " ") : e.label
        return "\(e.identifier)[\(label)]"
    }

    private func snap(_ name: String) {
        let s = XCUIScreen.main.screenshot()
        try? s.pngRepresentation.write(to: out.appendingPathComponent("\(name).png"))
    }

    private func save() {
        if let d = try? JSONEncoder().encode(rows) { try? d.write(to: out.appendingPathComponent("scenario.json")) }
    }

    private static func button(_ s: String) -> XCUIRemote.Button? {
        switch s {
        case "up": return .up
        case "down": return .down
        case "left": return .left
        case "right": return .right
        case "select": return .select
        case "menu": return .menu
        case "playPause": return .playPause
        case "home": return .home
        default: return nil
        }
    }

    private static func label(_ s: XCUIApplication.State) -> String {
        switch s {
        case .runningForeground: return "전면"
        case .runningBackground, .runningBackgroundSuspended: return "배경"
        case .notRunning: return "종료됨"
        default: return "알 수 없음"
        }
    }
}
