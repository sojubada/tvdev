import UIKit

// 시험표 120~148: 키보드 편집, 단축키, Esc, 화면, 지우기, 되돌리기.
extension TVDriver {
    func edge(_ p: Pos) async throws -> RhwpLineEdge { try await ask(.hwp4LineEdge(position: p), as: RhwpLineEdge.self) }
    func flat(_ p: UInt32) async throws -> String { try await para(p).replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ") }
    /// 글자 번호 [a, b) 를 뺀 글.
    func cut(_ s: String, _ a: UInt32, _ b: UInt32) -> String {
        let u = Array(s.unicodeScalars)
        var out = String.UnicodeScalarView()
        out.append(contentsOf: u[..<Int(a)]); out.append(contentsOf: u[min(Int(b), u.count)...])
        return String(out)
    }
    /// 여러 줄 문단의 둘째 줄 가운데 자리.
    func middleLine(_ p: Pos) async throws -> (at: Pos, edge: RhwpLineEdge) {
        let first = try await edge(p)
        guard first.lineCount >= 3 else { throw TVError("시험 문단이 \(first.lineCount)줄뿐") }
        var q = p; q.scalarOffset = first.end + 4
        return (q, try await edge(q))
    }
    var caretVisible: Bool {
        guard let c = caretRect, let v = canvas.viewRect(forCaret: c) else { return false }
        return c.page == page && canvas.bounds.insetBy(dx: -2, dy: -2).contains(CGPoint(x: v.midX, y: v.midY)) && caretView?.isHidden == false
    }
}

extension TVDevSuite {
    @MainActor static func sheet4() {
        add(120) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.open("body.hwpx"); t.check(t.editing, "열자마자 캐럿 있음"); t.equal(t.caret, t.at(0, 0), "캐럿 자리"); t.check(t.status.contains("[편집"), "상태줄 '[편집…'"); t.check(t.status.contains("[편집 한"), "상태줄 '[편집 한]'")
            t.shot("120-open"); try await t.korean(true); await t.type("rk"); t.equal(try await t.para(0), "가가나다 ABC abc 123", "넣은 글")
        }
        add(121) { t in
            try await t.open("body.hwpx"); try await t.korean(false); await t.type("key"); await t.key("s", .alternate); try await t.waitAlert("저장 검증 보고", 30); await t.dismissAlert(); await t.key(HIDKey.escape, times: 2); await t.sleep(800); t.check(t.viewer == nil, "키보드로 닫힘(저장했으니 묻지 않음)")
            await t.goHome(); try await t.menu("문서 열기 (기기 안)"); await t.sleep(300); try await t.row("body (편집).hwpx", detail: "저장한 사본"); try await t.waitDoc(); t.equal(try await t.para(0), "key가나다 ABC abc 123", "다시 연 글")
        }
        add(122) { t in
            try await t.open("pages.hwpx"); try await t.korean(false); await t.key(HIDKey.pageDown); t.equal(t.page, 2, "쪽"); t.equal(t.caret, t.at(4, 0), "캐럿"); await t.type("p2"); t.check(try await t.para(4).hasPrefix("p2"), "그 쪽 첫 글: \(try await t.para(4))")
        }
        add(123) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); var path: [String] = []
            for _ in 0..<20 {
                await t.key(HIDKey.down)
                let s = t.caretCell.map { "칸\($0)" } ?? "문단\(t.caret?.paragraph ?? 99)"
                if path.last != s { path.append(s) }
                if s == "문단2" { break }
            }
            if let c = t.caret, !c.cellPath.isEmpty {
                let m = try await t.ask(.moveVertical(position: c, direction: .down, preferredX: nil), as: RhwpVerticalMove.self)
                t.note("칸 \(t.caretCell!) 의 \(c.scalarOffset)번째에서 엔진의 '아래' 답: 칸 \(m.position.cellPath.first?.cell ?? 99) 의 \(m.position.scalarOffset)번째")
                t.shot("123-stuck"); await t.key(HIDKey.end); await t.key(HIDKey.right); t.note("칸 끝에서 → 를 누르면 \(t.caretCell.map { "칸 \($0)" } ?? "본문 문단 \(t.caret?.paragraph ?? 99)")")
            }
            t.check(path == ["칸0", "칸3", "칸6", "문단2"], "↓ 로 지나간 자리: " + path.joined(separator: " → ")); await t.key(HIDKey.up); t.check(t.caretCell != nil, "↑ 로 다시 표 안으로")
        }
        add(1230) { t in      // 앱에서 만든 표에서도 같은지
            try await t.open("body.hwpx"); try await t.click(t.at(3)); try await t.press("표", "표 만들기"); try await t.waitAlert("표 만들기"); try await t.choose("3 × 3")
            await t.key(HIDKey.down, times: 5); t.check(t.caretCell == nil, "앱에서 만든 표: ↓ 다섯 번 뒤 \(t.caretCell.map { "칸 \($0)" } ?? "본문")")
            await t.key(HIDKey.up, times: 5); t.note("이어서 ↑ 다섯 번 뒤 \(t.caretCell.map { "칸 \($0)" } ?? "본문")")
            await t.key(HIDKey.up, times: 3); t.check(t.caretCell == nil, "↑ 로 위 본문까지 나감")
            await t.key(HIDKey.pageDown, .control); t.check(t.caretCell == nil, "Ctrl+PgDn 으로는 나감")
        }
        add(124) { t in
            try await t.open("tableonly.hwpx"); try await t.findTable(in: 0); try await t.korean(false); t.check(t.caretCell != nil, "열자마자 캐럿이 칸 안"); await t.key(HIDKey.tab); await t.type("name1"); let c = t.caretCell; t.check(try await t.text().contains("name1"), "칸 \(c ?? 99)에 글이 들어감"); let f = try await t.save(); t.check(try await t.read(f).text.contains("name1"), "저장본에 있음")
            try await t.open("form.hwp"); try await t.korean(false); await t.type("hwpx1"); t.check(try await t.text().contains("hwpx1"), "실제 서식(.hwp)에도 들어감"); let g = try await t.save(); t.check(try await t.read(g).text.contains("hwpx1"), "그 저장본에 있음")
        }
        add(125) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 0)); await t.key(HIDKey.right, .control); t.equal(t.caret, t.at(1, 3), "Ctrl+→(다음 낱말)"); await t.key(HIDKey.right, .control); t.equal(t.caret, t.at(1, 7), "Ctrl+→ 한 번 더"); await t.key(HIDKey.left, .control); t.equal(t.caret, t.at(1, 3), "Ctrl+←")
            await t.key(HIDKey.down, .control); t.equal(t.caret, t.at(2, 0), "Ctrl+↓(다음 문단)"); await t.key(HIDKey.up, .control); t.equal(t.caret, t.at(1, 0), "Ctrl+↑(앞 문단)"); await t.key(HIDKey.end, .alternate); t.equal(t.caret, t.at(1, 15), "Alt+End"); await t.key(HIDKey.home, .alternate); t.equal(t.caret, t.at(1, 0), "Alt+Home")
            await t.key(HIDKey.pageDown, .control); t.equal(t.caret, t.at(7, 6), "Ctrl+PgDn(문서 끝)"); await t.key(HIDKey.pageUp, .control); t.equal(t.caret, t.at(0, 0), "Ctrl+PgUp(문서 처음)")
        }
        add(126) { t in
            try await t.open("body.hwpx"); let whole = try await t.text()
            @MainActor func back(_ s: String) async throws { await t.key("z", .control); t.check(try await t.text() == whole, "\(s) 뒤 Ctrl+Z 한 번에 되돌아옴") }
            try await t.click(t.at(1, 7)); await t.key(HIDKey.backspace, .control); t.equal(try await t.para(1), "사과 사과 포도 사과", "Ctrl+Backspace"); try await back("Ctrl+Backspace")
            try await t.click(t.at(1, 3)); await t.key("t", .control); t.equal(try await t.para(1), "사과 사과 포도 사과", "Ctrl+T"); try await back("Ctrl+T")
            try await t.click(t.at(1, 3)); await t.key("y", .control); t.check(try await !t.text().contains("사과"), "Ctrl+Y: 그 줄이 지워짐"); try await back("Ctrl+Y")
            try await t.click(t.at(1, 7)); await t.key("y", .alternate); t.equal(try await t.para(1), "사과 바나나 ", "Alt+Y"); try await back("Alt+Y")
        }
        add(127) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 4)); await t.key(HIDKey.f3); await t.key(HIDKey.right, times: 2); t.equal(try await t.selected(), "나나", "F3 뒤 → 두 번"); await t.key(HIDKey.escape)
            for (n, want) in [(2, "바나나"), (3, "사과 바나나 사과 포도 사과")] { try await t.click(t.at(1, 4)); await t.key(HIDKey.f3, times: n); t.equal(try await t.selected().trimmingCharacters(in: .whitespacesAndNewlines), want, "F3 \(n)번"); await t.key(HIDKey.escape) }
            try await t.click(t.at(1, 4)); await t.key(HIDKey.f3, times: 4); let s = t.selection; t.check(s?.anchor == t.at(0, 0) && s?.focus.paragraph == 7, "F3 네 번: 전체(\(s?.anchor.paragraph ?? 99)~\(s?.focus.paragraph ?? 99)문단)")
        }
        add(128) { t in
            try await t.openTable(); let before = try await t.cells(1); try await t.click(t.at(1, cell: 0)); await t.key(HIDKey.f5); await t.key(HIDKey.right); t.shot("128-block"); await t.key(K.c("m")); let c = try await t.cells(1); t.equal(c.count, 8, "F5 → 오른쪽 → M 뒤 칸 수"); t.check(!c.joined().contains("m"), "글자 m 은 안 들어감")
            await t.key(HIDKey.f5); await t.key(K.c("s")); let d = try await t.cells(1); t.equal(d.count, 9, "F5 → S 뒤 칸 수"); t.check(d.joined().count >= before.joined().count, "글은 남아 있음")
        }
        add(129) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3)); await t.key("n", .control); await t.key(K.c("t")); try await t.waitAlert("표 만들기"); t.check(true, "Ctrl+N, T: 표 만들기"); await t.dismissAlert()
            try await t.drag(t.at(0, 0), t.at(0, 3)); await t.key("m", .control); await t.key(K.c("r")); t.equal(try await t.char(t.at(0, 0)).textColor?.uppercased(), "#FF0000", "Ctrl+M, R: 글자 색")
            t.canvas.setFitMode(.fitPage); await t.key("g", .control); await t.key(K.c("w")); t.equal("\(t.canvas.fitMode)", "fitWidth", "Ctrl+G, W: 맞춤"); await t.key("q", .control); await t.key(K.c("i")); try await t.waitAlert("문서 정보"); t.check(true, "Ctrl+Q, I: 문서 정보"); t.equal(try await t.para(0), "가나다 ABC abc 123", "글은 그대로")
        }
        add(130) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 2)); let p = t.at(1)
            for (k, w) in [("l", "left"), ("c", "center"), ("r", "right"), ("m", "justify")] { await t.key(Character(k), [.control, .shift]); t.equal(try await t.paraProps(p)["alignment"] as? String, w, "Ctrl+Shift+\(k.uppercased())") }
            let l = try await t.num(p, "lineSpacing"); await t.key("z", [.alternate, .shift]); t.equal(try await t.num(p, "lineSpacing"), l + 10, "Alt+Shift+Z 줄 간격"); await t.key("a", [.alternate, .shift]); t.equal(try await t.num(p, "lineSpacing"), l, "Alt+Shift+A 줄 간격")
            let x = try await t.rect(p).x; await t.key("g", [.control, .shift]); let y = try await t.rect(p).x; await t.key("e", [.control, .shift]); let z = try await t.rect(p).x; t.check(y > x + 3 && abs(z - x) < 0.6, "왼쪽 여백 Ctrl+Shift+G/E: 글 자리 \(Int(x))→\(Int(y))→\(Int(z))")
        }
        add(131) { t in
            try await t.openTable(); try await t.click(t.at(1, cell: 4))
            for (k, w, s) in [(HIDKey.left, UInt32(3), "←"), (HIDKey.right, 4, "→"), (HIDKey.up, 1, "↑"), (HIDKey.down, 4, "↓")] { await t.key(k, .alternate); t.equal(t.caretCell, w, "Alt+\(s)") }
            await t.key(HIDKey.returnKey, .control); t.equal(try await t.cells(1).count, 12, "Ctrl+Enter 뒤 칸 수"); await t.key(HIDKey.backspace, .control); t.equal(try await t.cells(1).count, 9, "Ctrl+Backspace 뒤 칸 수"); try await t.click(t.at(1, cell: 0)); await t.key(HIDKey.insert, .alternate); try await t.waitAlert("줄·칸 추가하기"); t.check(true, "Alt+Insert 메뉴: \(t.titles().joined(separator: ", "))")
        }
        add(132) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); let n = try await t.paragraphs(), x = try await t.rect(t.at(3)).x; await t.key(HIDKey.tab); t.equal(try await t.para(3).unicodeScalars.count, 1, "Tab 뒤 문단의 글자 수"); let x2 = try await t.rect(t.at(3, 1)).x; t.check(x2 > x + 5, "탭 간격 \(Int(x))→\(Int(x2))")
            await t.type("ab"); await t.key(HIDKey.returnKey, .shift); await t.type("cd"); t.equal(try await t.flat(3), " ab cd", "Shift+Enter 뒤 문단(탭·줄 나눔은 빈칸으로 읽음)"); t.equal(try await t.paragraphs(), n, "문단 수 그대로"); let a = try await t.rect(t.at(3, 2)).y, b = try await t.rect(t.at(3, 5)).y; t.check(b > a + 5, "뒤 글이 다음 줄에 있음 y \(Int(a))→\(Int(b))")
        }
        add(133) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3)); await t.key(HIDKey.f1); let up = await t.maybe(5) { t.top is ShortcutHelpViewController }; t.check(up, "F1: 단축키 표"); await t.sleep(400); t.shot("133-help"); await t.key(HIDKey.escape); let gone = await t.maybe(5) { t.top is DocumentViewerViewController }; t.check(gone, "Esc 로 닫힘(문서는 열려 있음)")
            await t.key(HIDKey.f10, .control); let table = await t.maybe(5) { t.top is SymbolPicker && !FocusDriver.shared.isTransitioning }; t.check(table, "Ctrl+F10: 문자표"); await t.sleep(300); t.shot("133-symbols"); t.check(t.symbol("○"), "'○' 칸을 누름"); await t.settle(); await t.key(HIDKey.escape); _ = await t.maybe(5) { t.top is DocumentViewerViewController }; t.equal(try await t.para(3), "○", "고른 기호")
        }
        add(134) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3)); await t.type("rk"); t.equal(try await t.para(3), "가", "조합 중"); await t.key(HIDKey.escape); t.equal(try await t.para(3), "가", "Esc: 글자가 굳음"); t.check(!t.editing && t.viewer != nil, "보기로, 문서는 열려 있음")
            try await t.drag(t.at(1, 0), t.at(1, 2)); t.check(t.hasSelection, "블록 있음"); await t.key(HIDKey.escape); t.check(!t.hasSelection && t.editing, "Esc: 블록만 풀림"); await t.key(HIDKey.escape); t.check(!t.editing && t.viewer != nil && t.alert == nil, "Esc: 보기로, 문서는 열려 있음"); t.check(t.status.contains("[보기]"), "상태줄 '[보기]'")
        }
        add(135) { t in
            try await t.open("body.hwpx"); await t.key(HIDKey.escape); t.check(!t.editing, "보기"); await t.key(HIDKey.returnKey); t.check(t.editing, "Enter: 다시 편집"); t.equal(try await t.paragraphs(), 8, "글은 그대로"); await t.key(HIDKey.escape, times: 2); await t.sleep(800); t.check(t.viewer == nil, "고치지 않았으면 Esc 두 번에 닫힘")
            try await t.open("body.hwpx"); try await t.korean(false); await t.type("x"); await t.key(HIDKey.escape); t.check(!t.editing && t.viewer != nil, "Esc 한 번: 보기"); await t.key(HIDKey.escape); try await t.waitAlert("저장하지 않은 편집"); t.check(t.titles().contains("사본으로 저장"), "고쳤으면 저장을 물음"); try await t.choose("취소"); t.check(t.viewer != nil, "취소하면 문서가 남음")
        }
        add(136) { t in
            try await t.open("body.hwpx"); let f = t.canvas.convert(t.canvas.bounds, to: nil); t.check(!t.ribbon.isExpanded, "평소 접혀 있음"); t.shot("136-closed")
            for (code, mods, name) in [(HIDKey.f10, UIKeyModifierFlags(), "F10"), (HIDKey.tab, .shift, "Shift+Tab")] { await t.key(code, mods); await t.sleep(300); t.check(t.ribbon.isExpanded, "\(name): 펼쳐짐"); t.equal(t.canvas.convert(t.canvas.bounds, to: nil), f, "문서 자리(위에 덮임)"); t.shot("136-\(name)"); await t.key(HIDKey.escape); await t.sleep(300); t.check(!t.ribbon.isExpanded && t.viewer != nil, "Esc: 접힘") }
        }
        add(137) { t in
            try await t.open("body.hwpx"); await t.sleep(300); guard let l: UILabel = t.peek(t.viewer, "statusLabel"), let w = l.window else { throw TVError("상태줄 없음") }
            let r = l.convert(l.bounds, to: nil); t.check(r.maxY > w.bounds.height - 70, "상태줄이 화면 맨 아래(\(Int(r.minY))~\(Int(r.maxY)) / \(Int(w.bounds.height)))"); t.equal(l.numberOfLines, 1, "상태줄 줄 수"); let c = try await t.rect(t.at(0)); let h = t.canvas.viewRect(forCaret: c)?.height ?? 0; t.note("본문 10pt 글의 줄 높이 \(Int(h))px(1080 기준)"); t.hold = "3m 거리에서 읽히는지는 실제 TV 에서 봐야 함"
        }
        add(138) { t in
            try await t.openTable(); try await t.click(t.at(1, cell: 0)); await t.key(HIDKey.f10)
            for s in ["줄 추가", "칸 추가", "합치기", "나누기", "줄 삭제", "칸 삭제"] { t.check(try await t.ribbonButton("표", s).isEnabled, "'\(s)' 켜짐") }
            t.shot("138-table"); await t.leaveRibbon(); try await t.click(t.at(0)); t.note("본문에서는 '줄 추가' \(try await t.ribbonButton("표", "줄 추가").isEnabled ? "켜짐" : "꺼짐")")
        }
        add(139) { t in
            try await t.open("flow.hwpx"); t.canvas.setFitMode(.fitWidth); await t.settle(); var lost: [Int] = []; for i in 1...70 { await t.key(HIDKey.down); if !t.caretVisible { lost.append(i) } }
            t.equal(t.caret?.paragraph, 70, "↓ 70번 뒤 문단"); t.check(lost.isEmpty, lost.isEmpty ? "70번 내내 캐럿이 화면 안(지금 \(t.page)쪽)" : "캐럿이 안 보인 때: \(lost)")
        }
        add(140) { t in
            for (p, name, table) in [(UInt32(1), "떠 있는 표", true), (3, "그림", false)] {
                for (how, line) in [("블록+Delete", false), ("Ctrl+Y", true)] {
                    try await t.open("float.hwpx"); t.shot("140-before"); let whole = try await t.text(), s0 = try await t.stats(), ink = t.ink()
                    // 떠 있는 개체와 글이 겹칠 수 있어 캐럿은 키보드로 옮긴다.
                    @MainActor func act() async throws {
                        await t.key(HIDKey.pageUp, .control); await t.key(HIDKey.down, .control, times: Int(p)); t.equal(t.caret, t.at(p, 0), "캐럿 문단")
                        if line { await t.key("y", .control) } else { await t.key(HIDKey.f3, times: 3); await t.key(HIDKey.deleteForward) }
                        try await t.waitAlert("함께 지울까요?")
                    }
                    try await act(); try await t.choose("취소"); var s = try await t.stats()
                    t.check(try await t.text() == whole && s.tables == s0.tables && s.pictures == s0.pictures, "\(name) \(how): 물어봄, 취소하면 그대로")
                    try await act(); try await t.choose("함께 지우기"); s = try await t.stats()
                    t.check(table ? s.tables == s0.tables - 1 : s.pictures == s0.pictures - 1, "\(name) \(how): 함께 지우기로 지워짐"); await t.key("z", .control); s = try await t.stats()
                    t.check(try await t.text() == whole && s.tables == s0.tables && s.pictures == s0.pictures, "\(name) \(how): Ctrl+Z 로 돌아옴"); t.check(t.ink() == ink, "화면도 그대로(어두운 점 \(ink)→\(t.ink()))"); t.shot("140-\(p)-\(line ? 1 : 0)")
                }
            }
        }
        add(141) { t in
            @MainActor func run(_ base: Pos, _ name: String) async throws { let (p, e) = try await t.middleLine(base); try await t.click(p); await t.key(HIDKey.home); t.equal(t.caret?.scalarOffset, e.start, "\(name) Home(줄 \(e.line + 1)/\(e.lineCount) 처음)"); try await t.click(p); await t.key(HIDKey.end); let c = t.caret?.scalarOffset ?? 9999; t.check(c == e.end || c + 1 == e.end, "\(name) End: 줄 끝 \(e.end), 캐럿 \(c)") }
            try await t.open("body.hwpx"); try await run(t.at(4), "본문"); try await t.openTable(); try await run(t.at(1, cell: 3), "칸")
        }
        add(142) { t in
            @MainActor func run(_ base: Pos, _ name: String) async throws { let was = try await t.text(at: base); let (p, e) = try await t.middleLine(base); try await t.click(p); await t.key("y", .control); t.equal(try await t.text(at: base), t.cut(was, e.start, e.end), "\(name): 둘째 줄(\(e.start)~\(e.end))만 빠진 글") }
            try await t.open("body.hwpx"); let n = try await t.paragraphs(); try await run(t.at(4), "본문"); t.equal(try await t.paragraphs(), n, "문단 수"); try await t.openTable(); try await run(t.at(1, cell: 3), "칸")
        }
        add(143) { t in try await t.open("body.hwpx"); let was = try await t.para(1); try await t.drag(t.at(1, 0), t.at(1, 2)); await t.key(HIDKey.tab); t.equal(try await t.flat(1), "  바나나 사과 포도 사과", "Tab 뒤"); await t.key("z", .control); t.equal(try await t.para(1), was, "Ctrl+Z 한 번 뒤") }
        add(144) { t in try await t.openTable(); try await t.korean(false); try await t.click(t.at(1, cell: 1, 2)); await t.type("abc"); await t.key("z", .control); t.equal(try await t.text(at: t.at(1, cell: 1)), "사과ab", "Ctrl+Z 뒤(영문은 한 글자씩)"); t.equal(t.caretCell, 1, "캐럿 칸"); await t.type("xy"); t.equal(try await t.text(at: t.at(1, cell: 1)), "사과abxy", "이어서 입력") }
        add(145) { t in try await t.openTable(); try await t.click(t.at(1, cell: 0)); await t.key(HIDKey.f5); await t.key(HIDKey.pageUp, .control); t.equal(t.caret, t.at(0, 0), "Ctrl+PgUp 뒤 캐럿"); await t.key(HIDKey.right, times: 2); t.equal(t.caret, t.at(0, 2), "→ 두 번 뒤"); await t.key(HIDKey.left); t.equal(t.caret, t.at(0, 1), "← 뒤") }
        add(146) { t in
            try await t.openTable(); try await t.korean(false); try await t.click(t.at(1, cell: 1, 2)); let was = try await t.cells(1); await t.key(HIDKey.f5); await t.key(HIDKey.backspace); t.equal(try await t.cells(1), was, "F5 → Backspace 뒤 칸 글"); await t.key(HIDKey.f5); await t.key(K.c("a")); t.equal(try await t.cells(1), was, "F5 → a 뒤 칸 글"); await t.type("z"); t.check(try await t.cells(1) != was, "블록이 풀려 다음 글자는 들어감")
        }
        add(147) { t in
            try await t.open("pages.hwpx"); await t.key(HIDKey.pageDown, .shift); t.check(t.selection?.anchor == t.at(0, 0) && t.selection?.focus == t.at(4, 0), "Shift+PgDn: \(t.selection?.anchor.paragraph ?? 99)~\(t.selection?.focus.paragraph ?? 99)문단"); await t.key(HIDKey.pageDown, .shift); t.equal(t.selection?.focus, t.at(8, 0), "한 번 더"); await t.key(HIDKey.pageUp, .shift); t.check(t.selection?.anchor == t.at(0, 0) && t.selection?.focus == t.at(4, 0), "Shift+PgUp: 앞 쪽 첫 자리로")
        }
        add(148) { t in
            try await t.open("picpage.hwpx"); try await t.korean(false); let was = try await t.text(); await t.key(HIDKey.pageDown); t.equal(t.page, 2, "쪽"); let first = try await t.para(0); await t.type("zz"); t.equal(try await t.para(0), first, "앞 쪽 글"); let now = try await t.text(); t.check(t.editing ? now != was && t.page == 2 : now == was, "그림 문단에 캐럿이 놓이면 이 쪽에 들어가고, 못 놓으면 아무 데도 안 들어감(편집=\(t.editing), 쪽=\(t.page))")
        }
    }
}
