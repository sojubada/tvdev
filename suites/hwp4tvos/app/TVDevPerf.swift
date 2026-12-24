import UIKit

/// 5~7단계 성능평가 항목. 번호 501~ = 5단계, 601~ = 6단계, 701~ = 7단계, 801~ = 큰 문서.
/// `item(` 줄의 글은 엑셀 시트의 줄이 된다(tools/perf_sheet.py 가 읽는다).
extension TVDevSuite {
    @MainActor static func item(_ n: Int, _ ids: String, _ group: String, _ name: String, _ how: String, _ want: String, _ run: @escaping TVTest) {
        add(n, run)
    }
}

/// 기준(ms) — 누른 때부터 바뀐 쪽이 화면에 나올 때까지.
enum Limit {
    static let direct = 1000        // 단추·단축키 하나로 끝나는 편집
    static let dialog = 1500        // 창에서 적용(창이 닫히는 움직임 포함)
    static let open = 1000          // 창 열기
    static let view = 700           // 보기 켜고 끄기
    static let file = 5000          // 저장·내보내기·비교
    static let big = 3000           // 큰 문서에서의 편집
    static let memory = 1400.0      // MB
}

extension TVDriver {
    /// 앞 시험이 바꾼 설정·열린 문서를 치운다.
    func resetFeatures() {
        OpenDocuments.list.removeAll()
        for k in ["glossary", "autocorrect", "autocorrect.on", "autocapital.on", "autoindent.on", "style.keys", "user.keys", "memo.author", "status.items", "memo.show",
                  "export.dpi", "object.snap", "object.grid", "char.spaces", "last.edit", "form.livePreview", "print.name", "print.uris", "print.options"] { UserDefaults.standard.removeObject(forKey: k) }
        HangulLayout.customKeys = [:]
        HangulLayout.current = HangulLayout.allCases[0]
        try? FileManager.default.removeItem(at: caches.appendingPathComponent("Pictures"))
    }

    // MARK: 재기

    func measured(_ name: String, _ ms: Int, _ limit: Int) {
        let mb = MachTaskMemory.currentFootprintMB()
        perfs.append(["name": name, "ms": ms, "limit": limit, "mb": Int(mb.rounded())])
        check(ms <= limit, "\(name) \(ms)ms (기준 \(limit)ms)")
        if mb > Limit.memory { check(false, "메모리 \(Int(mb))MB (기준 \(Int(Limit.memory))MB)") }
    }
    /// 시키고, 엔진과 화면이 다 따라올 때까지 잰다.
    func timed(_ name: String, _ limit: Int = Limit.direct, _ body: () async throws -> Void) async rethrows {
        let from = Date()
        try await body()
        await settle()
        measured(name, Int(Date().timeIntervalSince(from) * 1000), limit)
    }
    /// 기능 하나(창이 뜨지 않는 것).
    func act(_ id: String, _ name: String, _ limit: Int = Limit.direct) async throws {
        guard let v = viewer else { throw TVError("열린 문서가 없음") }
        await timed(name, limit) { v.runAction(id) }
        await sleep(120); await settle()
    }

    // MARK: 설정 창

    var sheet: FormSheet? { top as? FormSheet }
    func heading(_ f: FormSheet?) -> String { peek(f, "heading") ?? "" }

    func waitSheet(_ title: String) async throws -> FormSheet {
        try await wait("창 '\(title)'") { self.heading(self.sheet).hasPrefix(title) }
        let f = sheet!
        try await wait("창이 다 열림") { !FocusDriver.shared.isTransitioning }
        return f
    }
    func open(form id: String, _ title: String) async throws -> FormSheet {
        guard let v = viewer else { throw TVError("열린 문서가 없음") }
        let from = Date()
        v.runAction(id)
        let f = try await waitSheet(title)
        measured("'\(title)' 창 열기", Int(Date().timeIntervalSince(from) * 1000), Limit.open)
        await sleep(100)
        return f
    }
    private func closed(_ f: FormSheet) async throws { try await wait("설정 창 닫힘") { f.presentingViewController == nil && f.viewIfLoaded?.window == nil && !FocusDriver.shared.isTransitioning } }

    /// Ctrl+Enter 로 적용.
    func apply(_ f: FormSheet, _ name: String, _ limit: Int = Limit.dialog) async throws {
        let from = Date()
        await tap(HIDKey.returnKey, .control)
        try await closed(f)
        await sleep(20); await settle()
        measured(name, Int(Date().timeIntervalSince(from) * 1000), limit)
        await sleep(100); await settle()
    }
    /// 창의 줄 하나를 누른다.
    func press(_ f: FormSheet, _ row: String, _ name: String? = nil, _ limit: Int = Limit.dialog) async throws {
        for (s, g) in f.sections.enumerated() {
            guard let r = g.rows.firstIndex(where: { $0.title.hasPrefix(row) }) else { continue }
            guard let table: UITableView = peek(f, "table") else { throw TVError("창에 표가 없음") }
            var closes = false
            if case .run(let c, _) = g.rows[r].kind { closes = c }
            let from = Date()
            f.tableView(table, didSelectRowAt: IndexPath(row: r, section: s))
            if closes { try await closed(f) }
            await sleep(20); await settle()
            if let name { measured(name, Int(Date().timeIntervalSince(from) * 1000), limit) }
            await sleep(100); await settle()
            return
        }
        throw TVError("창 '\(heading(f))' 에 '\(row)' 줄이 없음: \(f.sections.flatMap(\.rows).map(\.title).prefix(40).joined(separator: ", "))")
    }
    func rows(_ f: FormSheet) -> [String] { f.sections.flatMap(\.rows).map(\.title) }

    /// 목록에서 고른다.
    func pick(_ title: String, _ item: String, _ name: String? = nil, _ limit: Int = Limit.dialog) async throws {
        try await waitAlert(title)
        try await choose(item, stay: true)
        if let name { measured(name, pressMs, limit) }
        await sleep(100); await settle()
    }
    /// 글 칸을 채우고 확인.
    func answer(_ title: String, _ values: [String], ok: String = "확인", _ name: String? = nil, _ limit: Int = Limit.dialog) async throws {
        try await waitAlert(title)
        guard let f = alert?.textFields, f.count >= values.count else { throw TVError("글 칸이 모자람 — \(whereAmI)") }
        for (i, v) in values.enumerated() { f[i].text = v }
        try await choose(ok, stay: true)
        if let name { measured(name, pressMs, limit) }
        await sleep(100); await settle()
    }
    /// 시험 파일을 앱의 문서 폴더에 두고, 앱의 '기기 안에서' 목록으로 고른다.
    func pickFile(_ title: String, _ file: String) async throws {
        try await waitAlert(title)
        try await choose("기기 안에서", stay: true)
        try await wait("파일 목록") { self.top is LocalDocsViewController && !FocusDriver.shared.isTransitioning }
        await sleep(150)
        try await row(file)
        try await wait("파일 목록 닫힘") { !(self.top is LocalDocsViewController) && !FocusDriver.shared.isTransitioning }
        await sleep(500); await settle()       // 고른 뒤 파일을 읽어 넣는 일은 뒤에서 돈다
    }
    func put(_ files: String...) throws {
        for f in files {
            let to = nasDocs.appendingPathComponent(f)
            try? FileManager.default.removeItem(at: to)
            try FileManager.default.copyItem(at: fixture(f), to: to)
        }
    }

    // MARK: 문서 보기

    func q(_ name: String, _ args: [String: Any] = [:], at: Pos? = nil, end: Pos? = nil) async throws -> JSONValue {
        JSONValue(text: try await ask(.hwp4Query(name: name, position: at, end: end, args: JSONValue.text(args)), as: String.self))
    }
    func look(_ p: Pos) async throws -> JSONValue { try await ask(.hwp4CharPropertiesAt(position: p), as: JSONValue.self) }
    func paraLook(_ p: Pos) async throws -> JSONValue { try await ask(.hwp4ParaPropertiesAt(position: p), as: JSONValue.self) }
    func pageInfo() async throws -> JSONValue { try await q("page", at: at(0)) }
    func objects(_ kind: String? = nil) async throws -> [JSONValue] { try await q("objects").array.filter { kind == nil || $0["kind"].string == kind } }
    func object(_ kind: String) async throws -> JSONValue {
        guard let o = try await objects(kind).last else { throw TVError("문서에 \(PageObject.names[kind] ?? kind) 없음") }
        return try await q("object", ["obj": ["s": o["s"].int ?? 0, "p": o["p"].int ?? 0, "c": o["c"].int ?? 0]])["props"]
    }

    /// 글을 고른다(끌기 대신 앱의 '자리로 가기'로 — 끌기는 1~148 에서 본다).
    func select(_ p: UInt32, _ from: UInt32, _ length: UInt32) async throws {
        if !editing { try await click(at(p, from)) }
        editor?.go(to: at(p, from), length: length)
        await settle()
    }
    func put(_ p: UInt32, _ off: UInt32 = 0) async throws { try await select(p, off, 0) }

    /// 쪽 그림의 지문 — 화면이 바뀌었는지 본다.
    func picture() -> Int {
        guard let data = canvas?.currentPage?.image.cgImage?.dataProvider?.data as Data? else { return 0 }
        var h = Hasher()
        data.withUnsafeBytes { h.combine(bytes: $0) }   // Data 를 그대로 넣으면 앞 80바이트만 본다
        return h.finalize()
    }
    /// 하고 나서 쪽 그림이 달라졌는지.
    func redrawn(_ what: String, _ body: () async throws -> Void) async throws {
        let was = picture()
        try await body()
        check(picture() != was, "\(what): 화면이 바뀜")
    }
    /// 되돌리기 한 번에 돌아오는지.
    func undone<T: Equatable>(_ what: String, _ want: T, _ get: () async throws -> T) async throws {
        await timed("되돌리기") { await tap(K.plain["z"]!, .control) }
        await sleep(100); await settle()
        equal(try await get(), want, "되돌린 뒤 \(what)")
    }

    // MARK: 표·개체

    func calc() async throws { try await open("calc.hwpx"); try await findTable(in: 1) }
    func cellText(_ i: UInt32) async throws -> String { try await text(at: at(1, cell: i)) }
    func cellLook(_ i: UInt32) async throws -> JSONValue { try await q("table", at: at(1, cell: i))["cell"] }
    func tableLook() async throws -> JSONValue { try await q("table", at: at(1, cell: 0)) }
    /// 칸 블록: 첫 칸에서 오른쪽·아래로 늘린다.
    func block(_ cell: UInt32, right: Int = 0, down: Int = 0) async throws {
        try await click(at(1, cell: cell))
        viewer?.runAction("TB-04"); await settle()
        await key(HIDKey.right, times: right)
        await key(HIDKey.down, times: down)
    }

    /// 지금 쪽의 개체가 화면에 잡힐 때까지 기다린다(그린 뒤 0.35초에 읽는다).
    func waitObjects(_ kind: String? = nil, _ count: Int = 1) async throws -> [PageObject] {
        func list() -> [PageObject] { (viewer?.fx.objects ?? []).filter { kind == nil || $0.kind == kind } }
        await sleep(450); await settle()
        try await wait("쪽의 \(kind.map { PageObject.names[$0] ?? $0 } ?? "개체") \(count)개") { list().count >= count }
        return list()
    }
    /// 개체를 고른다.
    @discardableResult func grab(_ kind: String) async throws -> PageObject {
        let o = try await waitObjects(kind).last!
        viewer?.select([o]); await settle()
        return o
    }
    /// 본문에 도형을 하나 넣고 고른다.
    @discardableResult func shaped(_ id: String = "OB-06.rect", _ kind: String = "rectangle") async throws -> PageObject {
        try await open("onepage.hwpx")
        try await put(3)
        viewer?.runAction(id); await settle()
        return try await grab(kind)
    }
    func pictured() async throws -> PageObject {
        try await open("float.hwpx")
        return try await grab("picture")
    }
    /// 개체 가운데 → 창 좌표.
    func window(_ r: CGRect, _ fx: CGFloat = 0.5, _ fy: CGFloat = 0.5) throws -> CGPoint {
        guard let v = viewer?.objectViewRect(r) else { throw TVError("쪽 그림이 없음") }
        return canvas.convert(CGPoint(x: v.minX + v.width * fx, y: v.minY + v.height * fy), to: nil)
    }
    func dragWindow(_ a: CGPoint, _ b: CGPoint, steps: Int = 8) async {
        move(to: a); await sleep(40)
        X1MouseController.shared.onButtons?(.left); await settle()
        for i in 1...steps {
            let f = CGFloat(i) / CGFloat(steps)
            move(to: CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)); await sleep(25)
        }
    }
    func release() { X1MouseController.shared.onButtons?([]) }
    /// 열린 문자표에서 그 기호 칸을 누른다.
    func symbol(_ s: String) -> Bool {
        guard let table = top as? SymbolPicker, let grid: UICollectionView = peek(table, "grid"),
              let i = SymbolPicker.groups[0].1.map(String.init).firstIndex(of: s) else { return false }
        table.collectionView(grid, didSelectItemAt: IndexPath(item: i, section: 0)); return true
    }
    var overlayShapes: Int { (peek(viewer, "featureOverlay") as FeatureOverlayView?)?.shapes.count ?? 0 }
    var panelRows: [String] { ((peek(viewer, "sidePanel") as SidePanelView?)?.rows ?? []).map(\.title) }

    /// 상태줄에 그 글이 나올 때까지(오래 걸리는 저장·내보내기).
    func waitStatus(_ text: String, _ seconds: Double = 60) async throws { try await wait("상태줄 '\(text)'", seconds) { self.status.contains(text) } }
}
