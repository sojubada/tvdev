import UIKit

/// 시험 앱에만 들어가는 운전자. 키는 KeyRouter.sink, 마우스는 X1MouseController 의 창구로 넣는다 —
/// 실기기에서 블루투스가 키·마우스를 넘겨주는 바로 그 자리라서, 그 뒤의 앱 코드는 모두 실제로 돈다.
struct TVError: Error, CustomStringConvertible {
    let description: String
    init(_ d: String) { description = d }
}

enum K {
    static func c(_ s: Character) -> Int { Int(s.asciiValue! - 97) + 4 }
    static let plain: [Character: Int] = {
        var m: [Character: Int] = [" ": 44]
        for (i, ch) in "abcdefghijklmnopqrstuvwxyz".enumerated() { m[ch] = 4 + i }
        for (i, ch) in "1234567890".enumerated() { m[ch] = 30 + i }
        for (ch, v) in [("-", 45), ("=", 46), ("[", 47), ("]", 48), (";", 51), ("'", 52), (",", 54), (".", 55), ("/", 56)] { m[Character(ch)] = v }
        return m
    }()
    static let shifted: [Character: Int] = {
        var m: [Character: Int] = ["?": 56]
        for (i, ch) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() { m[ch] = 4 + i }
        for (i, ch) in "!@#$%^&*()".enumerated() { m[ch] = 30 + i }
        return m
    }()
}

typealias Pos = RhwpTextPosition

/// 엔진이 준 JSON 을 그대로 본다(앱이 읽지 않는 키까지).
struct AnyJSON: Decodable {
    let value: Any
    private struct Key: CodingKey {
        var stringValue: String; var intValue: Int? { nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
    init(from decoder: Decoder) throws {
        if let c = try? decoder.container(keyedBy: Key.self) {
            var d: [String: Any] = [:]
            for k in c.allKeys { d[k.stringValue] = try c.decode(AnyJSON.self, forKey: k).value }
            value = d; return
        }
        if var a = try? decoder.unkeyedContainer() {
            var l: [Any] = []
            while !a.isAtEnd { l.append(try a.decode(AnyJSON.self).value) }
            value = l; return
        }
        let s = try decoder.singleValueContainer()
        if let b = try? s.decode(Bool.self) { value = b } else if let n = try? s.decode(Double.self) { value = n }
        else if let t = try? s.decode(String.self) { value = t } else { value = NSNull() }
    }
}

@MainActor
final class TVDriver {
    var checks: [(ok: Bool, text: String)] = []
    var perfs: [[String: Any]] = []         // 성능: 이름·ms·기준·메모리
    var pressMs = 0                         // 창에서 고른 뒤 화면이 따라오기까지
    var seen = false                        // 잠깐 보였다 사라지는 것을 지켜본 결과
    var hold: String?                       // 사람이나 다른 장비가 있어야 하는 까닭
    var caches: URL { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0] }
    var home: URL { URL(fileURLWithPath: NSHomeDirectory()) }
    var suite: URL { home.appendingPathComponent("Library/Suite", isDirectory: true) }

    // MARK: 판정

    @discardableResult func check(_ ok: Bool, _ text: String) -> Bool { checks.append((ok, text)); return ok }
    @discardableResult func equal<T: Equatable>(_ got: T?, _ want: T, _ what: String) -> Bool {
        check(got == want, got == want ? "\(what)=\(want)" : "\(what): 기대 \(want), 실제 \(got.map { "\($0)" } ?? "없음")")
    }
    func note(_ text: String) { checks.append((true, "· " + text)) }

    // MARK: 기다리기

    func sleep(_ ms: Int) async { try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000) }

    func wait(_ what: String, _ seconds: Double = 10, _ cond: () -> Bool) async throws {
        let end = Date().addingTimeInterval(seconds)
        while !cond() {
            if Date() > end { throw TVError("\(Int(seconds))초 안에 안 됨: \(what) — \(whereAmI)") }
            await sleep(30)
        }
    }

    func maybe(_ seconds: Double, _ cond: () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !cond() { if Date() > end { return false }; await sleep(30) }
        return true
    }

    nonisolated static func engine<T>(_ body: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { c in
            RhwpEngineThread.shared.perform(body) { c.resume(with: $0) }
        }
    }

    private var busy: Bool {
        if FocusDriver.shared.isTransitioning { return true }
        guard let v = viewer else { return false }
        if peek(v, "rerenderInFlight") as Bool? == true { return true }
        return session != nil && (peek(v, "shownPage") as UInt32?) == nil && !(canvasError(v))
    }

    private func canvasError(_ v: DocumentViewerViewController) -> Bool {
        guard let l: UILabel = peek(canvas, "errorLabel") else { return false }
        return !l.isHidden
    }

    /// 엔진 줄이 비고 화면이 다시 그려질 때까지.
    func settle() async {
        for _ in 0..<2 { _ = try? await Self.engine { 0 }; await sleep(15) }
        let end = Date().addingTimeInterval(15)
        while busy, Date() < end { await sleep(20) }
        _ = try? await Self.engine { 0 }
        await sleep(15)
    }

    // MARK: 앱 안 들여다보기

    func peek<T>(_ o: Any?, _ name: String) -> T? {
        guard let o else { return nil }
        return Mirror(reflecting: o).descendant(name) as? T
    }

    var top: UIViewController? { FocusDriver.shared.topController }
    var alert: UIAlertController? { top as? UIAlertController }
    var whereAmI: String { alert.map { "창 '\($0.title ?? "-")'" } ?? "\(top.map { "\(Swift.type(of: $0))" } ?? "-")" + (viewer == nil ? "" : " 상태줄: \(status)") }

    var viewer: DocumentViewerViewController? {
        var vc = FocusDriver.shared.keyWindow?.rootViewController
        var found: DocumentViewerViewController?
        while let cur = vc {
            if let d = cur as? DocumentViewerViewController, !d.isBeingDismissed { found = d }
            vc = cur.presentedViewController
        }
        return found
    }
    var session: RhwpSession? { peek(viewer, "session") }
    var editor: DocumentEditor? { peek(viewer, "editor") }
    var caretController: CaretSelectionController? { peek(viewer, "caretController") }
    var canvas: PageCanvasView! { peek(viewer, "canvas") }
    var ribbon: RibbonBarView! { peek(viewer, "ribbon") }
    var status: String { (peek(viewer, "statusLabel") as UILabel?)?.text ?? "" }
    var page: UInt32 { peek(viewer, "page") ?? 0 }
    var totalPages: UInt32 { peek(viewer, "totalPages") ?? 0 }
    var editing: Bool { caretController?.hasCaret ?? false }
    var selection: RhwpTextSelection? { caretController?.currentSelection }
    var caret: Pos? { selection?.focus }
    var hasSelection: Bool { selection.map { $0.anchor != $0.focus } ?? false }
    var selectionRects: [RhwpSelectionRect] { peek(viewer, "lastSelectionRects") ?? [] }
    var caretRect: RhwpCaretRect? { peek(viewer, "lastCaret") }
    var caretView: UIView? { peek(peek(viewer, "decorations") as DecorationOverlayView?, "caret") }
    var ribbonMode: Bool { peek(viewer, "ribbonMode") ?? false }

    // MARK: 문서 읽기(엔진)

    func ask<T: Decodable>(_ r: RhwpRequest, as: T.Type) async throws -> T {
        guard let s = session else { throw TVError("열린 문서가 없음 — \(whereAmI)") }
        return try await Self.engine { try s.request(r, as: T.self) }
    }
    func text() async throws -> String { try await ask(.hwp4PlainText, as: String.self) }
    func para(_ p: UInt32) async throws -> String { try await ask(.hwp4ParagraphText(position: at(p)), as: RhwpParagraphText.self).text }
    func text(at p: Pos) async throws -> String { try await ask(.hwp4ParagraphText(position: p), as: RhwpParagraphText.self).text }
    func paragraphs() async throws -> Int { Int(try await ask(.hwp4ParagraphText(position: at(0)), as: RhwpParagraphText.self).paragraphCount) }
    func cell(_ p: Pos) async throws -> RhwpCellInfo { try await ask(.hwp4CellInfo(position: p), as: RhwpCellInfo.self) }
    func stats() async throws -> RhwpDocStats { try await ask(.hwp4DocStats, as: RhwpDocStats.self) }
    func char(_ p: Pos) async throws -> RhwpCharProperties { try await ask(.hwp4CharPropertiesAt(position: p), as: RhwpCharProperties.self) }
    func paraProps(_ p: Pos) async throws -> [String: Any] {
        (try await ask(.hwp4ParaPropertiesAt(position: p), as: AnyJSON.self)).value as? [String: Any] ?? [:]
    }
    func num(_ p: Pos, _ key: String) async throws -> Double { (try await paraProps(p))[key] as? Double ?? -9999 }
    func selected() async throws -> String {
        guard let s = selection, s.anchor != s.focus else { return "" }
        return try await ask(.hwp4RangeText(anchor: s.anchor, focus: s.focus), as: String.self)
    }
    func rect(_ p: Pos) async throws -> RhwpCaretRect { try await ask(.caret(position: p), as: RhwpCaretRect.self) }
    func fields() async throws -> [RhwpFieldEntry] { try await ask(.hwp4FieldList, as: [RhwpFieldEntry].self).filter(\.isClickHere) }

    /// 파일을 따로 열어 본문 글을 읽는다(저장본 확인).
    func read(_ url: URL) async throws -> (text: String, pages: UInt32, stats: RhwpDocStats) {
        let data = try Data(contentsOf: url)
        return try await Self.engine {
            let s = try RhwpSession(data: data)
            defer { s.close() }
            return (try s.request(.hwp4PlainText, as: String.self), try s.request(.info, as: RhwpInfoResult.self).pageCount,
                    try s.request(.hwp4DocStats, as: RhwpDocStats.self))
        }
    }

    func at(_ p: UInt32, _ off: UInt32 = 0) -> Pos { Pos(section: 0, paragraph: p, scalarOffset: off) }
    /// 문단 p 에 붙은 첫 표의 칸 c.
    func at(_ p: UInt32, cell c: UInt32, _ off: UInt32 = 0, para: UInt32 = 0) -> Pos {
        Pos(section: 0, paragraph: p, scalarOffset: off, cellPath: [RhwpCellPathEntry(control: tableControl, cell: c, paragraph: para)])
    }
    /// 첫 문단에는 구역·단 정의가 앞에 있어 표의 순번이 0 이 아닐 수 있다 — openDoc 이 찾아 둔다.
    var tableControl: UInt32 = 0
    func findTable(in p: UInt32) async throws {
        for c in UInt32(0)...6 {
            tableControl = c
            if (try? await cell(at(p, cell: 0))) != nil { return }
        }
        tableControl = 0
        throw TVError("문단 \(p) 에서 표를 못 찾음")
    }

    // MARK: 키

    private static let modKeys: [(UIKeyModifierFlags, Int)] = [(.control, 224), (.shift, 225), (.alternate, 226), (.command, 227)]

    func down(_ code: Int, _ mods: UIKeyModifierFlags = []) { _ = KeyRouter.shared.sink?(.gcKeyboard, code, mods, true) }
    func up(_ code: Int, _ mods: UIKeyModifierFlags = []) { _ = KeyRouter.shared.sink?(.gcKeyboard, code, mods, false) }

    func tap(_ code: Int, _ mods: UIKeyModifierFlags = [], holdMs: Int = 0) async {
        var now: UIKeyModifierFlags = []
        let used = Self.modKeys.filter { mods.contains($0.0) }
        for (f, c) in used { now.insert(f); down(c, now) }
        down(code, now)
        if holdMs > 0 { await sleep(holdMs) }
        up(code, now)
        for (f, c) in used.reversed() { now.remove(f); up(c, now) }
    }

    /// 누르고 화면이 따라올 때까지 기다린다.
    func key(_ code: Int, _ mods: UIKeyModifierFlags = [], times: Int = 1) async {
        for _ in 0..<times { await tap(code, mods); await settle() }
    }
    func key(_ ch: Character, _ mods: UIKeyModifierFlags, times: Int = 1) async { await key(K.plain[ch]!, mods, times: times) }

    /// 글자를 이어 친다(사람이 빠르게 치는 간격 40ms).
    func type(_ s: String, gapMs: Int = 40) async {
        for ch in s {
            if let c = K.plain[ch] { await tap(c) } else if let c = K.shifted[ch] { await tap(c, .shift) }
            await sleep(gapMs)
        }
        await settle()
    }

    func korean(_ on: Bool) async throws {
        if editor?.koreanMode != on { await key(HIDKey.lang1) }
        if editor?.koreanMode != on { throw TVError("한/영 전환이 안 됨") }
    }

    // MARK: 마우스

    var pointer: CGPoint { peek(PointerController.shared, "position") ?? .zero }

    func move(to p: CGPoint) {
        let x1 = X1MouseController.shared
        x1.onMove?(.zero)
        let c = pointer
        x1.onMove?(CGPoint(x: p.x - c.x, y: p.y - c.y))
    }

    func clickWindow(_ p: CGPoint, right: Bool = false) async {
        move(to: p)
        await sleep(40)
        X1MouseController.shared.onButtons?(right ? .right : .left)
        await sleep(50)
        X1MouseController.shared.onButtons?([])
    }

    /// 글 자리 → 창 좌표. 화면 밖이면 휠을 굴려 보이게 한다.
    func window(_ p: Pos) async throws -> CGPoint {
        let r = try await rect(p)
        if r.page != page { throw TVError("누를 자리가 \(r.page)쪽에 있음(지금 \(page)쪽)") }
        for _ in 0..<40 {
            guard let v = canvas.viewRect(forCaret: r) else { throw TVError("쪽 그림이 없음") }
            let y = v.midY, h = canvas.bounds.height
            if y > 60, y < h - 30 { return canvas.convert(CGPoint(x: v.minX, y: y), to: nil) }
            move(to: canvas.convert(CGPoint(x: canvas.bounds.midX, y: canvas.bounds.midY), to: nil))
            X1MouseController.shared.onWheel?(y <= 60 ? 1 : -1)
            await sleep(30)
        }
        throw TVError("휠로 그 자리를 보이게 하지 못함")
    }

    func click(_ p: Pos) async throws { await clickWindow(try await window(p)); await settle() }
    func rightClick(_ p: Pos) async throws {
        await clickWindow(try await window(p), right: true)
        try await wait("오른쪽 클릭 메뉴") { self.alert != nil && !FocusDriver.shared.isTransitioning }
    }

    func drag(_ a: Pos, _ b: Pos) async throws {
        let to = try await window(b), from = try await window(a)
        move(to: from)
        await sleep(40)
        X1MouseController.shared.onButtons?(.left)
        await settle()
        for i in 1...8 {
            let f = CGFloat(i) / 8
            move(to: CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f))
            await sleep(35)
        }
        await settle(); await sleep(60)
        X1MouseController.shared.onButtons?([])
        await settle()
    }

    // MARK: 창(알림·목록)

    private func texts(_ v: UIView) -> [String] {
        var out: [String] = []
        if let l = v as? UILabel, let t = l.text { out.append(t) }
        for s in v.subviews { out += texts(s) }
        return out
    }

    func titles() -> [String] { alert?.actions.compactMap(\.title) ?? [] }

    func waitAlert(_ title: String, _ seconds: Double = 10) async throws {
        try await wait("창 '\(title)'", seconds) { (self.alert?.title ?? "").hasPrefix(title) && !FocusDriver.shared.isTransitioning }
        await sleep(80)
    }

    /// 열린 창에서 항목을 고른다 — 방향키로 그 항목까지 가서 Return.
    func choose(_ prefix: String, stay: Bool = false) async throws {
        guard let a = alert else { throw TVError("'\(prefix)' 을 고를 창이 없음 — \(whereAmI)") }
        guard let action = a.actions.first(where: { ($0.title ?? "").hasPrefix(prefix) }), let title = action.title else {
            throw TVError("창 '\(a.title ?? "")' 에 '\(prefix)' 없음: \(titles().joined(separator: ", "))")
        }
        guard action.isEnabled else { throw TVError("'\(title)' 이 꺼져 있음") }
        let d = FocusDriver.shared
        var reached = false
        for turn in 0..<90 {
            if let f = d.focusedView, texts(f).contains(title) { reached = true; break }
            // 보이는 항목이면 그쪽으로, 아니면 아래로(끝까지 갔으면 위로).
            if turn % 6 == 5, let v = d.focusableViews(in: a).first(where: { texts($0).contains(title) }) { d.requestFocus(on: v, in: a) }
            else { await tap(turn < 60 ? HIDKey.down : HIDKey.up) }
            await sleep(45)
        }
        guard reached else { throw TVError("'\(title)' 까지 포커스가 가지 않음") }
        let pressed = Date()
        await tap(HIDKey.returnKey)
        try await gone(a)
        await settle()
        pressMs = Int(Date().timeIntervalSince(pressed) * 1000)
        if !stay { await leaveRibbon() }
    }

    /// 창의 글 칸을 채운다. 시스템 입력 화면은 애플 것이라 값을 바로 넣는다.
    func fill(_ values: String...) throws {
        guard let f = alert?.textFields, f.count >= values.count else { throw TVError("글 칸이 모자람 — \(whereAmI)") }
        for (i, v) in values.enumerated() { f[i].text = v }
    }

    func dismissAlert() async {
        guard let a = alert else { return }
        await key(HIDKey.escape); try? await gone(a); await settle()
    }

    /// 창이 닫히는 움직임까지 끝나기를 기다린다. 앱은 그 뒤에야 고른 일을 한다.
    func gone(_ a: UIAlertController) async throws {
        try await wait("창 닫힘") { a.presentingViewController == nil && a.viewIfLoaded?.window == nil && !FocusDriver.shared.isTransitioning }
        await sleep(80)
    }

    // MARK: 리본

    func leaveRibbon() async { if alert == nil, ribbonMode { await key(HIDKey.escape) } }

    private var focused: UIView? { FocusDriver.shared.focusedView }

    /// F10 → 화살표로 탭까지 → Return. 그 탭의 기능키를 돌려준다.
    func ribbonButton(_ tab: String, _ item: String) async throws -> RibbonActionButton {
        guard let bar = ribbon else { throw TVError("리본이 없음") }
        let tabs: [RibbonTab: RibbonTabButton] = peek(bar, "tabButtons") ?? [:]
        guard let t = tabs.values.first(where: { $0.tab.title == tab }) else { throw TVError("리본 탭 '\(tab)' 없음") }
        if !ribbonMode { await key(HIDKey.f10); await sleep(120) }
        for _ in 0..<30 where focused !== t {
            if let f = focused as? RibbonTabButton {
                await tap(f.convert(f.bounds, to: nil).midX < t.convert(t.bounds, to: nil).midX ? HIDKey.right : HIDKey.left)
            } else { await tap(HIDKey.up) }
            await sleep(60)
        }
        guard focused === t else { throw TVError("리본 탭 '\(tab)' 까지 포커스가 가지 않음(지금 \(focused.map { "\(Swift.type(of: $0))" } ?? "-"))") }
        await tap(HIDKey.returnKey); await sleep(60); await settle()
        guard bar.selectedTab == t.tab, bar.isExpanded else { throw TVError("리본 '\(tab)' 탭이 펼쳐지지 않음") }
        let items: [RibbonActionButton] = peek(bar, "actionButtons") ?? []
        guard let b = items.first(where: { $0.item.title == item }) else { throw TVError("리본 '\(tab)' 에 '\(item)' 없음") }
        return b
    }

    /// 키보드로 리본 기능키를 누른다. 창이 뜨지 않으면 문서로 돌아온다.
    func press(_ tab: String, _ item: String) async throws {
        let b = try await ribbonButton(tab, item)
        guard b.isEnabled else { await leaveRibbon(); throw TVError("리본 '\(item)' 단추가 꺼져 있음") }
        func x(_ v: UIView) -> CGFloat { v.convert(v.bounds, to: nil).midX }
        await tap(HIDKey.down); await sleep(60)
        for _ in 0..<24 where focused !== b {
            guard let f = focused as? RibbonActionButton else { break }
            await tap(x(f) < x(b) ? HIDKey.right : HIDKey.left); await sleep(60)
        }
        if focused !== b {
            // 꺼진 단추가 사이에 있으면 → 가 탭 줄로 튄다. 그 단추 바로 위 탭까지 가서 내려온다.
            note("리본: → 를 눌러 가다가 '\((focused as? RibbonTabButton)?.tab.title ?? "?")' 탭으로 튀어, '\(item)' 은 탭 줄로 돌아서 감")
            let tabs = Array((peek(ribbon, "tabButtons") as [RibbonTab: RibbonTabButton]? ?? [:]).values)
            for t in tabs.sorted(by: { abs(x($0) - x(b)) < abs(x($1) - x(b)) }).prefix(4) where focused !== b {
                for _ in 0..<30 where focused !== t {
                    if let f = focused as? RibbonTabButton { await tap(x(f) < x(t) ? HIDKey.right : HIDKey.left) } else { await tap(HIDKey.up) }
                    await sleep(50)
                }
                await tap(HIDKey.down); await sleep(60)
                for _ in 0..<3 where focused !== b {
                    guard let f = focused as? RibbonActionButton else { break }
                    await tap(x(f) < x(b) ? HIDKey.right : HIDKey.left); await sleep(60)
                }
            }
        }
        guard focused === b else { throw TVError("리본 '\(item)' 까지 포커스가 가지 않음") }
        await tap(HIDKey.returnKey)
        await sleep(200); await settle()
        await leaveRibbon()
    }

    /// 마우스로 탭을 누르고 기능키를 누른다.
    func mousePress(_ tab: String, _ item: String, right: Bool = false) async throws {
        let tabs: [RibbonTab: RibbonTabButton] = peek(ribbon, "tabButtons") ?? [:]
        guard let t = tabs.values.first(where: { $0.tab.title == tab }) else { throw TVError("리본 탭 '\(tab)' 없음") }
        await clickWindow(t.convert(CGPoint(x: t.bounds.midX, y: t.bounds.midY), to: nil))
        await sleep(400); await settle()
        let items: [RibbonActionButton] = peek(ribbon, "actionButtons") ?? []
        guard let b = items.first(where: { $0.item.title == item }), ribbon.isExpanded else { throw TVError("마우스로 리본 '\(tab)' 탭이 펼쳐지지 않음") }
        await clickWindow(b.convert(CGPoint(x: b.bounds.midX, y: b.bounds.midY), to: nil), right: right)
        await sleep(300); await settle()
        await leaveRibbon()
    }

    // MARK: 화면 옮기기

    var root: UINavigationController? { FocusDriver.shared.keyWindow?.rootViewController as? UINavigationController }

    func goHome() async {
        X1MouseController.shared.onButtons?([])
        for _ in 0..<4 where root?.presentedViewController != nil {
            root?.dismiss(animated: false)
            await sleep(120)
        }
        root?.popToRootViewController(animated: false)
        await sleep(80)
        _ = try? await Self.engine { 0 }
    }

    /// 첫 화면에서 방향키로 단추까지 가서 Return.
    func menu(_ title: String) async throws {
        try await wait("첫 화면") { self.top is RootViewController && !FocusDriver.shared.isTransitioning }
        for _ in 0..<14 {
            if let b = FocusDriver.shared.focusedView as? UIButton, b.title(for: .normal) == title {
                await tap(HIDKey.returnKey); await sleep(200)
                try await wait("화면 전환") { !FocusDriver.shared.isTransitioning }
                return
            }
            await tap(HIDKey.down); await sleep(80)
        }
        // 맨 아래에서 시작했으면 위에서부터 다시.
        for _ in 0..<14 {
            if let b = FocusDriver.shared.focusedView as? UIButton, b.title(for: .normal) == title {
                await tap(HIDKey.returnKey); await sleep(200)
                try await wait("화면 전환") { !FocusDriver.shared.isTransitioning }
                return
            }
            await tap(HIDKey.up); await sleep(80)
        }
        throw TVError("첫 화면 '\(title)' 까지 포커스가 가지 않음")
    }

    /// 표 화면(문서 목록)에서 줄을 골라 Return.
    func row(_ name: String, detail: String = "") async throws {
        guard let t = (top as? UITableViewController)?.tableView else { throw TVError("목록 화면이 아님 — \(whereAmI)") }
        for i in 0..<60 {
            if let f = FocusDriver.shared.focusedView {
                let c = (f as? UITableViewCell) ?? f.enclosing(UITableViewCell.self)
                if let c, c.textLabel?.text == name, detail.isEmpty || (c.detailTextLabel?.text ?? "").contains(detail) {
                    await tap(HIDKey.returnKey); return
                }
            }
            await tap(i < 30 ? HIDKey.down : HIDKey.up); await sleep(70)
        }
        throw TVError("목록에 '\(name)' 없음(줄 \(t.numberOfRows(inSection: 0))개)")
    }

    func waitDoc(_ seconds: Double = 40) async throws {
        try await wait("문서 열림", seconds) {
            self.viewer != nil && self.editor != nil && (self.peek(self.viewer, "shownPage") as UInt32?) != nil && !FocusDriver.shared.isTransitioning
        }
        await settle()
    }

    func fixture(_ name: String) -> URL { suite.appendingPathComponent("fixtures/\(name)") }
    var nasDocs: URL { caches.appendingPathComponent("NasDocs", isDirectory: true) }
    func saved(_ name: String) -> URL { caches.appendingPathComponent("Saved/\(name)") }

    /// 새 사본을 만들어 연다. 앞 시험의 저장본·자동 저장본·보던 쪽은 지운다.
    @discardableResult
    func open(_ file: String, fresh: Bool = true) async throws -> URL {
        await goHome()
        let fm = FileManager.default
        let url = nasDocs.appendingPathComponent(file)
        if fresh {
            for d in ["Saved", "AutoSave", "Export"] { try? fm.removeItem(at: caches.appendingPathComponent(d)) }
            UserDefaults.standard.removeObject(forKey: "view.memory.pages")
            UserDefaults.standard.removeObject(forKey: "view.fitMode")
            try fm.createDirectory(at: nasDocs, withIntermediateDirectories: true)
            for u in [url, url.appendingPathExtension("bak")] { try? fm.removeItem(at: u) }
            try fm.copyItem(at: fixture(file), to: url)
        }
        guard let host = root?.topViewController else { throw TVError("첫 화면이 없음") }
        host.present(DocumentViewerViewController(fileURL: url), animated: true)     // LocalDocsViewController 와 같은 부름
        try await waitDoc()
        tableControl = 0
        return url
    }

    // MARK: 그림

    /// 지금 쪽 그림에서 조건에 맞는 점의 수.
    func pixels(_ f: (UInt8, UInt8, UInt8) -> Bool) -> Int {
        guard let cg = canvas?.currentPage?.image.cgImage else { return -1 }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 255, count: w * h * 4)
        guard let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var n = 0
        var i = 0
        while i < buf.count { if f(buf[i], buf[i + 1], buf[i + 2]) { n += 1 }; i += 4 }
        return n
    }
    func ink() -> Int { pixels { Int($0) + Int($1) + Int($2) < 380 } }
    func red() -> Int { pixels { $0 > 130 && $1 < 90 && $2 < 90 } }
    func yellow() -> Int { pixels { $0 > 200 && $1 > 200 && $2 < 120 } }

    func shot(_ name: String) {
        guard let w = FocusDriver.shared.keyWindow else { return }
        let size = CGSize(width: 960, height: 540)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: size, format: f).image { _ in
            w.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: false)
        }
        try? img.jpegData(compressionQuality: 0.6)?.write(to: suite.appendingPathComponent("results/\(name).jpg"))
    }

    // MARK: 자주 쓰는 묶음

    func profile(_ m: KeyboardProfile.ShortcutModifier) {
        KeyboardProfileStore.shared.save(KeyboardProfile(shortcutModifier: m, hangulToggleCodes: [230, 144], hanjaCode: 145,
                                                         leftControlCode: 224, rightControlCode: 228, vendor: "tvdev", createdAt: Date()))
    }

    func save() async throws -> URL {
        await key("s", .control)
        try await waitAlert("저장 검증 보고", 30)
        let name = DocumentSaver.copyName(for: peek(viewer, "fileURL") ?? URL(fileURLWithPath: "/x"))
        return saved(name)
    }

    func menuAt(_ p: Pos, _ item: String) async throws { try await rightClick(p); try await choose(item, stay: true) }
}
