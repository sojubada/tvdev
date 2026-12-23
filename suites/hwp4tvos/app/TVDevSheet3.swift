import UIKit

// 시험표 81~119: 칸 안 선택·편집·모양, 문단 모양, 글꼴, 누름틀, 글자 모양, 정보, 저장, 내보내기, 자동 저장.
extension TVDriver {
    var statusNote: String { status.components(separatedBy: "⚠︎ ").last?.components(separatedBy: " · [").first ?? "-" }
    func openTable() async throws { try await open("table.hwpx"); try await findTable(in: 1) }
}

extension TVDevSuite {
    @MainActor static func sheet3() {
        add(81) { t in
            try await t.openTable(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 4)); t.equal(try await t.selected(), "하나 둘", "고른 글"); t.check(!t.selectionRects.isEmpty, "선택 색 칠해짐"); t.check(t.caretView?.isHidden == true, "캐럿 숨음")
        }
        add(82) { t in
            try await t.openTable(); try await t.click(t.at(1, cell: 0, 3)); await t.key(HIDKey.right, .shift, times: 2); t.equal(try await t.selected(), "둘 ", "Shift+→ 두 번"); await t.key(HIDKey.left, .shift); t.equal(try await t.selected(), "둘", "Shift+← 한 번(줄어듦)")
            await t.key(HIDKey.end, .shift); t.equal(try await t.selected(), "둘 셋", "Shift+End"); await t.key(HIDKey.right, .shift, times: 2); t.equal(t.caretCell, 0, "끝을 넘어도 같은 칸"); await t.key(HIDKey.home, .shift); t.equal(try await t.selected(), "하나 ", "Shift+Home")
            try await t.click(t.at(1, cell: 3, 2)); await t.key(HIDKey.down, .shift); t.check(t.caretCell == 3 && t.hasSelection, "Shift+↓: 같은 칸에서 늘어남('\(try await t.selected())')"); await t.key(HIDKey.up, .shift); t.check(!t.hasSelection || t.caretCell == 3, "Shift+↑: 줄어듦")
            for _ in 0..<8 { await t.key(HIDKey.down, .shift) }
            t.equal(t.caretCell, 3, "Shift+↓ 를 계속 눌러도 같은 칸"); t.check(t.hasSelection, "선택이 남음('\(try await t.selected())')")
            for _ in 0..<12 { await t.key(HIDKey.up, .shift) }; t.equal(t.caretCell, 3, "Shift+↑ 를 계속 눌러도 같은 칸"); t.check(t.hasSelection, "선택이 남음('\(try await t.selected())')")
        }
        add(83) { t in try await t.openTable(); try await t.click(t.at(1, cell: 4, 1)); await t.key("a", .control); t.equal(try await t.selected(), "abc ABC", "고른 글"); t.check(!t.selectionRects.isEmpty, "선택 표시") }
        add(84) { t in
            try await t.openTable(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 2)); await t.key("c", .control); try await t.click(t.at(1, cell: 2)); await t.key("v", .control); t.equal(try await t.text(at: t.at(1, cell: 2)), "하나", "다른 칸에 붙임")
            try await t.click(t.at(3, 0)); await t.key("v", .control); t.equal(try await t.para(3), "하나본문 끝", "본문에 붙임")
        }
        add(85) { t in try await t.openTable(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 3)); await t.key("x", .control); t.equal(try await t.text(at: t.at(1, cell: 0)), "둘 셋", "오려둔 뒤"); await t.key("v", .control); t.equal(try await t.text(at: t.at(1, cell: 0)), "하나 둘 셋", "붙인 뒤") }
        add(86) { t in
            try await t.openTable(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 3)); await t.key(HIDKey.backspace); t.equal(try await t.text(at: t.at(1, cell: 0)), "둘 셋", "고르고 Backspace"); try await t.korean(false); try await t.drag(t.at(1, cell: 1, 0), t.at(1, cell: 1, 2)); await t.type("new"); t.equal(try await t.text(at: t.at(1, cell: 1)), "new", "고르고 입력")
        }
        add(87) { t in
            try await t.openTable(); let p = t.at(1, cell: 0, 1); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 4))
            let plain = t.ink(); var drawn: [String] = []; defer { t.note("화면: " + drawn.joined(separator: ", ")) }
            for (k, name) in [("b", "굵게"), ("i", "기울임"), ("u", "밑줄")] {
                @MainActor func get(_ c: RhwpCharProperties) -> Bool { (k == "b" ? c.bold : k == "i" ? c.italic : c.underline) ?? false }
                await t.key(Character(k), .control); t.equal(get(try await t.char(p)), true, "\(name) 켬"); drawn.append("\(name) \(t.ink() == plain ? "그림 그대로" : "그림 바뀜")"); t.check(t.ink() != plain, "\(name): 화면 글자가 바뀜"); if k == "i" { t.shot("87-italic") }; await t.key(Character(k), .control); t.equal(get(try await t.char(p)), false, "\(name) 풀림")
            }
        }
        add(88) { t in
            try await t.openTable(); let p = t.at(1, cell: 0, 1), red = t.red(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 4)); await t.key("]", .control); t.equal(try await t.char(p).fontSize, 1100, "Ctrl+] 뒤 크기")
            try await t.menuAt(p, "글자 색…"); try await t.waitAlert("글자 색"); try await t.choose("빨강"); t.equal(try await t.char(p).textColor?.uppercased(), "#C00000", "글자 색"); t.check(t.red() > red, "빨간 점 \(red)→\(t.red())")
        }
        add(89) { t in
            try await t.openTable(); let p = t.at(1, cell: 0); try await t.click(t.at(1, cell: 0, 1)); var x: [Double] = []
            for (n, w) in [("왼쪽", "left"), ("가운데", "center"), ("오른쪽", "right")] { try await t.press("문단", n); t.equal(try await t.paraProps(p)["alignment"] as? String, w, "리본 \(n)"); x.append(try await t.rect(p).x) }
            t.check(x[0] < x[1] && x[1] < x[2], "글 자리도 왼쪽<가운데<오른쪽")
        }
        add(90) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(4, 3)); var y: [Double] = []
            for v in [100, 200] { try await t.press("문단", "줄 간격"); try await t.waitAlert("줄 간격"); try await t.choose("\(v)%"); t.equal(Int(try await t.num(t.at(4), "lineSpacing")), v, "본문 줄 간격"); y.append(try await t.rect(t.at(5)).y) }
            t.check(y[1] > y[0] + 20, "아래 문단 자리 \(Int(y[0]))→\(Int(y[1]))")
            try await t.openTable(); let p = t.at(1, cell: 3); try await t.click(p)
            for v in [100, 200] { try await t.press("문단", "줄 간격"); try await t.waitAlert("줄 간격"); try await t.choose("\(v)%"); t.equal(Int(try await t.num(p, "lineSpacing")), v, "칸 줄 간격") }
        }
        add(91) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 3)); var x = [try await t.rect(t.at(1)).x]
            for s in ["늘리기", "늘리기", "줄이기"] { try await t.press("문단", "여백"); try await t.waitAlert("왼쪽 여백"); try await t.choose(s); x.append(try await t.rect(t.at(1)).x) }
            let step = x[1] - x[0]; t.check(step > 5 && abs(x[2] - x[1] - step) < 1 && abs(x[2] - x[3] - step) < 1, "글 왼쪽 자리: " + x.map { String(format: "%.1f", $0) }.joined(separator: " → ")); t.note("marginLeft=\(try await t.num(t.at(1), "marginLeft"))")
        }
        add(92) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(4, 3))
            @MainActor func xs() async throws -> (Double, Double) { let line = try await t.ask(.hwp4LineEdge(position: t.at(4, 0)), as: RhwpLineEdge.self); return (try await t.rect(t.at(4)).x, try await t.rect(t.at(4, line.end + 1)).x) }
            @MainActor func go(_ s: String) async throws { try await t.press("문단", "첫줄"); try await t.waitAlert("첫 줄"); try await t.choose(s) }
            let a = try await xs(); try await go("들여쓰기"); let b = try await xs(); t.check(b.0 > a.0 + 5 && abs(b.1 - a.1) < 3, "들여쓰기: 첫 줄 \(Int(a.0))→\(Int(b.0)), 둘째 줄 \(Int(a.1))→\(Int(b.1))"); try await go("없애기"); let c = try await xs(); t.check(abs(c.0 - a.0) < 1, "없애기: 첫 줄 \(Int(c.0))")
            try await go("내어쓰기"); let d = try await xs(); t.check(d.1 - d.0 > 5, "내어쓰기: 첫 줄 \(Int(d.0)), 둘째 줄 \(Int(d.1))"); try await go("없애기"); let e = try await xs(); t.check(abs(e.0 - a.0) < 1 && abs(e.1 - a.1) < 3, "없애면 원래대로")
        }
        add(93) { t in
            try await t.open("body.hwpx"); let ink = t.ink(); try await t.drag(t.at(0, 1), t.at(2, 2)); try await t.press("문단", "글머리표")
            for p in UInt32(0)...2 { t.equal(try await t.paraProps(t.at(p))["headType"] as? String, "Bullet", "문단 \(p) 머리") }
            t.check(t.ink() > ink, "글머리표가 그려짐(\(ink)→\(t.ink()))"); t.shot("93-on"); try await t.press("문단", "글머리표"); for p in UInt32(0)...2 { t.equal(try await t.paraProps(t.at(p))["headType"] as? String, "None", "문단 \(p) 머리 없앰") }; t.equal(t.ink(), ink, "그림도 원래대로")
        }
        add(94) { t in
            try await t.open("body.hwpx"); let ink = t.ink(); try await t.click(t.at(1, 2)); try await t.press("문단", "번호"); t.equal(try await t.paraProps(t.at(1))["headType"] as? String, "Number", "리본 번호"); t.check(t.ink() > ink, "번호가 그려짐"); t.shot("94-on"); try await t.press("문단", "번호")
            @MainActor func pick(_ s: String, stay: Bool = false) async throws { try await t.menuAt(t.at(1, 2), "문단 모양…"); try await t.waitAlert("문단 모양"); try await t.choose(s, stay: stay) }
            for (s, w) in [("왼쪽 정렬", "left"), ("가운데 정렬", "center"), ("오른쪽 정렬", "right"), ("양쪽 정렬", "justify")] { try await pick(s); t.equal(try await t.paraProps(t.at(1))["alignment"] as? String, w, s) }
            try await pick("줄 간격…", stay: true); try await t.waitAlert("줄 간격"); try await t.choose("200%"); t.equal(Int(try await t.num(t.at(1), "lineSpacing")), 200, "줄 간격…")
            for (up, down, key) in [("왼쪽 여백 늘리기", "왼쪽 여백 줄이기", "marginLeft"), ("첫 줄 들여쓰기", "첫 줄 내어쓰기", "indent"), ("문단 위 간격 +5pt", "문단 위 간격 −5pt", "spacingBefore"), ("문단 아래 간격 +5pt", "문단 아래 간격 −5pt", "spacingAfter")] {
                let a = try await t.num(t.at(1), key); try await pick(up); let b = try await t.num(t.at(1), key); try await pick(down); let c = try await t.num(t.at(1), key); t.check(b > a && abs(c - a) < 0.6, "\(up)/\(down): \(a)→\(b)→\(c)")
            }
            try await pick("첫 줄 들여쓰기"); try await pick("첫 줄 모양 없애기"); t.equal(try await t.num(t.at(1), "indent"), 0, "첫 줄 모양 없애기")
            for (s, w) in [("글머리표", "Bullet"), ("문단 번호", "Number")] { try await pick(s); t.equal(try await t.paraProps(t.at(1))["headType"] as? String, w, s); try await pick(s) }
        }
        add(95) { t in try await t.openTable(); try await t.korean(true); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 2)); await t.type("rk"); await t.key(HIDKey.right); t.equal(try await t.text(at: t.at(1, cell: 0)), "가 둘 셋", "덮어쓴 뒤"); await t.key("z", .control); t.equal(try await t.text(at: t.at(1, cell: 0)), "하나 둘 셋", "Ctrl+Z 한 번 뒤") }
        add(96) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); let was = try await t.char(t.at(0, 0)).fontFamily; try await t.press("글자", "글꼴"); try await t.waitAlert("글꼴"); t.check(t.titles().contains("나눔명조") && t.titles().contains("Pretendard"), "목록: \(t.titles().joined(separator: ", "))"); t.shot("96-list"); try await t.choose("Pretendard")
            t.equal(try await t.char(t.at(0, 0)).fontFamily, "Pretendard", "글꼴(전 \(was ?? "-"))"); try await t.menuAt(t.at(0, 1), "글꼴…"); try await t.waitAlert("글꼴"); try await t.choose("나눔명조"); t.equal(try await t.char(t.at(0, 0)).fontFamily, "나눔명조", "오른쪽 클릭 글꼴"); t.check(try await t.char(t.at(0, 6)).fontFamily == was, "안 고른 글은 그대로")
        }
        add(97) { t in try await t.openTable(); try await t.drag(t.at(1, cell: 0, 0), t.at(1, cell: 0, 4)); let ink = t.ink(); try await t.press("글자", "글꼴"); try await t.waitAlert("글꼴"); try await t.choose("Pretendard"); t.equal(try await t.char(t.at(1, cell: 0, 1)).fontFamily, "Pretendard", "칸 글꼴"); t.check(t.ink() != ink, "그림이 바뀜") }
        add(98) { t in try await t.open("field.hwpx"); try await t.press("입력", "누름틀 목록"); try await t.waitAlert("누름틀 2개"); let n = t.titles(); t.check(n.contains("성명 — 홍길동") && n.contains("부서 — 총무과"), "목록: \(n.joined(separator: ", "))") }
        add(99) { t in
            try await t.open("field.hwpx"); try await t.press("입력", "누름틀 목록"); try await t.waitAlert("누름틀"); try await t.choose("성명", stay: true); try await t.waitAlert("성명"); t.equal(t.alert?.textFields?.first?.text, "홍길동", "창에 지금 값"); try t.fill("김철수"); try await t.choose("넣기")
            t.equal(try await t.fields().first?.value, "김철수", "누름틀 값"); t.check(try await t.para(1).contains("김철수"), "본문 글이 바뀜"); t.shot("99-set"); await t.key("z", .control); t.equal(try await t.fields().first?.value, "홍길동", "Ctrl+Z 뒤 값")
        }
        add(100) { t in
            try await t.open("field.hwpx"); let r = try await t.rect(t.at(1, 2)); t.note("누름틀 자리 x=\(Int(r.x))"); try await t.click(t.at(1, 2)); try await t.press("입력", "누름틀"); try await t.waitAlert("성명"); t.check(t.alert?.textFields?.first?.text == "홍길동", "안에서 리본: 바로 값 넣기 창"); await t.dismissAlert(); await t.leaveRibbon()
            try await t.click(t.at(2, 2)); try await t.menuAt(t.at(2, 2), "누름틀…"); try await t.waitAlert("부서"); t.check(true, "안에서 오른쪽 클릭: '부서' 창"); await t.dismissAlert(); try await t.click(t.at(3, 1)); try await t.press("입력", "누름틀"); try await t.waitAlert("누름틀 2개"); t.check(true, "밖에서는 목록")
        }
        add(101) { t in
            try await t.open("field.hwpx"); try await t.press("입력", "누름틀 목록"); try await t.waitAlert("누름틀"); try await t.choose("성명", stay: true); try await t.waitAlert("성명"); try await t.choose("비우기"); t.equal(try await t.fields().first?.value, "", "값"); t.equal(try await t.fields().first?.guide, "이름을 넣으십시오", "안내문"); t.check(t.status.contains("누름틀 비움"), "상태줄"); let red = t.red(); t.check(red > 0, "안내문이 빨간 글로 보임(점 \(red))")
        }
        add(102) { t in
            try await t.open("field.hwpx"); let red = t.red(); try await t.click(t.at(3, 7))
            @MainActor func insert(_ g: String, _ n: String) async throws { try await t.press("입력", "누름틀 추가"); try await t.waitAlert("누름틀 넣기"); try t.fill(g, n); try await t.choose("넣기"); t.check(t.status.contains("누름틀 넣음"), "상태줄 '\(t.statusNote)'") }
            try await insert("전화번호를 넣으십시오", "전화"); t.check(t.red() > red, "안내문이 빨간 글로 보임"); try await t.findTable(in: 4); try await t.click(t.at(4, cell: 1)); try await insert("칸 안내문", "칸틀"); let names = try await t.fields().map(\.name); t.equal(names.sorted(), ["부서", "성명", "전화", "칸틀"], "누름틀 이름"); t.shot("102-fields")
            let f = try await t.save(); try t.hwpxCheck(f); await t.goHome(); try await t.menu("문서 열기 (기기 안)"); await t.sleep(300); try await t.row("field (편집).hwpx", detail: "저장한 사본"); try await t.waitDoc(); t.equal(try await t.fields().map(\.name).sorted(), ["부서", "성명", "전화", "칸틀"], "저장본의 누름틀"); t.note("PC 한글 확인은 못 함")
        }
        add(103) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 4), t.at(0, 7)); let p = t.at(0, 5), ink = t.ink()
            @MainActor func pick(_ s: String) async throws { try await t.menuAt(p, "글자 모양 더…"); try await t.waitAlert("글자 모양"); try await t.choose(s) }
            try await pick("위 첨자"); var c = try await t.char(p); t.check(c.superscript == true && c.subscript != true, "위 첨자"); t.check(t.ink() != ink, "그림이 바뀜"); t.shot("103-super"); try await pick("아래 첨자"); c = try await t.char(p); t.check(c.subscript == true && c.superscript != true, "아래 첨자로 바뀜(하나만)"); try await pick("아래 첨자"); c = try await t.char(p); t.check(c.subscript != true && c.superscript != true, "다시 누르면 풀림"); t.equal(t.ink(), ink, "그림도 원래대로")
        }
        add(104) { t in
            try await t.open("body.hwpx"); let y = t.yellow(); try await t.drag(t.at(0, 0), t.at(0, 3)); try await t.press("글자", "음영 색"); try await t.waitAlert("글자 음영"); try await t.choose("노랑"); t.equal(try await t.char(t.at(0, 0)).shadeColor?.uppercased(), "#FFFF00", "음영 색"); t.check(t.yellow() > y + 100, "노란 점 \(y)→\(t.yellow())"); t.shot("104-on"); try await t.press("글자", "음영 색"); try await t.waitAlert("글자 음영"); try await t.choose("없애기"); t.equal(t.yellow(), y, "없앤 뒤 노란 점")
        }
        add(105) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 7)); var x = [try await t.rect(t.at(0, 7)).x]
            for (k, w) in [("w", 1), ("w", 2), ("n", 1)] { await t.key(Character(k), [.alternate, .shift]); t.equal(try await t.char(t.at(0, 1)).spacings?.first, w, "Alt+Shift+\(k.uppercased()) 뒤 자간"); t.check(t.status.contains("자간 \(w)%"), "상태줄 '자간 \(w)%'"); x.append(try await t.rect(t.at(0, 7)).x) }
            t.check(x[1] > x[0] && x[2] > x[1] && x[3] < x[2], "글 끝 자리: " + x.map { String(format: "%.2f", $0) }.joined(separator: " → ")); try await t.press("글자", "자간"); try await t.waitAlert("자간"); try await t.choose("넓게 +10%"); t.equal(try await t.char(t.at(0, 1)).spacings?.first, 11, "리본 자간 +10%")
        }
        add(106) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 2)); let y = try await t.rect(t.at(1)).y; for _ in 0..<2 { try await t.menuAt(t.at(1, 2), "문단 모양…"); try await t.waitAlert("문단 모양"); try await t.choose("문단 위 간격 +5pt") }
            let y2 = try await t.rect(t.at(1)).y; let w = t.canvas.currentPage?.pageSizePt.width ?? 595; let pt = (y2 - y) * 595.28 / w; t.check(abs(pt - 10) < 1.5, "문단이 \(String(format: "%.1f", pt))pt 내려감"); t.note("spacingBefore=\(try await t.num(t.at(1), "spacingBefore"))")
        }
        add(107) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 6)); await t.key(HIDKey.returnKey, .control); t.equal(t.page, 2, "보이는 쪽"); t.equal(try await t.para(1), "사과 바나나", "앞 글"); t.equal(try await t.para(2), " 사과 포도 사과", "뒤 글"); t.equal(t.caret, t.at(2, 0), "캐럿"); t.equal(try await t.rect(t.at(2)).page, 2, "뒤 글이 있는 쪽")
            try await t.click(t.at(3, 2)); try await t.press("쪽", "쪽 나눔"); t.equal(t.page, 3, "리본 쪽 나눔 뒤 쪽")
        }
        add(108) { t in
            try await t.openTable(); try await t.click(t.at(1, cell: 0)); let shown = await t.maybe(2) { t.status.contains("칸 A1") }; t.check(shown, "마우스로 칸을 누르면 상태줄 '칸 A1' (\(t.status))"); await t.key(HIDKey.tab); t.equal(t.caretCell, 1, "Tab"); t.check(t.status.contains("칸 B1"), "상태줄 '칸 B1'"); await t.key(HIDKey.tab, times: 3); t.check(t.status.contains("칸 B2"), "Tab 세 번 더 → '칸 B2'"); await t.key(HIDKey.tab, .shift); t.check(t.status.contains("칸 A2"), "Shift+Tab → '칸 A2'")
        }
        add(109) { t in
            try await t.open("body.hwpx"); await t.key("f", .control); try await t.waitAlert("찾기"); try t.fill("ABC"); try await t.choose("다음 찾기"); t.check(t.status.contains("모두 2곳"), "구분 끔: 모두 2곳"); await t.key("f", .control); try await t.waitAlert("찾기"); try await t.choose("대소문자 구분: 끔", stay: true); try await t.waitAlert("찾기"); t.check(t.titles().contains { $0.hasPrefix("대소문자 구분: 켬") }, "단추가 '켬'으로"); try t.fill("ABC"); try await t.choose("다음 찾기")
            t.check(t.status.contains("모두 1곳"), "구분 켬: 모두 1곳"); t.equal(try await t.selected(), "ABC", "고른 글"); await t.key("l", .control); t.equal(t.selection?.anchor, t.at(0, 4), "다시 찾아도 'ABC' 자리")
        }
        add(110) { t in
            try await t.open("pages.hwpx"); try await t.press("편집", "찾아가기"); try await t.waitAlert("찾아가기"); try t.fill("5"); try await t.choose("가기"); t.equal(t.page, 5, "간 쪽"); try await t.click(t.at(17, 1)); try await t.menuAt(t.at(17, 1), "찾아가기…"); try await t.waitAlert("찾아가기"); try t.fill("99"); try await t.choose("가기"); t.equal(t.page, 5, "범위 밖이면 그대로"); t.check(t.status.contains("쪽 1~8 로 넣으십시오"), "안내 '\(t.statusNote)'")
        }
        add(111) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(6, 2)); let src = try await t.char(t.at(6, 2)); t.check(src.bold == true && src.textColor?.uppercased() == "#FF0000", "바탕: 굵고 빨간 글"); await t.key("c", .alternate); t.check(t.status.contains("모양을 복사했습니다"), "상태줄 '모양을 복사했습니다'"); try await t.drag(t.at(1, 0), t.at(1, 6)); await t.key("c", .alternate); try await t.waitAlert("모양 붙이기"); try await t.choose("글자·문단 모양 모두")
            let c = try await t.char(t.at(1, 1)); t.check(c.bold == true && c.textColor?.uppercased() == "#FF0000", "붙인 글이 굵고 빨강"); let p = try await t.paraProps(t.at(1)); t.equal(p["alignment"] as? String, "center", "정렬"); t.equal(p["lineSpacing"] as? Double, 200, "줄 간격")
        }
        add(112) { t in
            try await t.open("table.hwpx"); try await t.press("파일", "문서 정보"); try await t.waitAlert("문서 정보"); let m = t.alert?.message ?? ""; for w in ["파일: table.hwpx", "크기:", "쪽: 1", "문단", "글자", "낱말", "표 1", "그림 0"] { t.check(m.contains(w), "'\(w)'") }; t.shot("112-info"); await t.dismissAlert(); await t.leaveRibbon()
            try await t.press("검토", "문서 통계"); try await t.waitAlert("문서 정보"); t.check(true, "리본 문서 통계도 뜸"); await t.dismissAlert(); await t.leaveRibbon(); try await t.drag(t.at(0, 0), t.at(0, 3)); try await t.menuAt(t.at(0, 1), "문서 정보…"); try await t.waitAlert("문서 정보"); t.check((t.alert?.message ?? "").contains("고른 글: 3자"), "고른 글 3자")
        }
        add(113) { t in try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("r"); _ = try await t.save(); let m = t.alert?.message ?? ""; for w in ["방식: 사본", "저장 경로:", "다시 열어 1쪽", "hwpx 구조:", "(정상)"] { t.check(m.contains(w), "'\(w)'") } }
        add(114) { t in
            let url = try await t.open("body.hwpx"), original = try Data(contentsOf: url); try await t.korean(false); try await t.click(t.at(3)); await t.type("over"); try await t.press("파일", "사본 저장"); try await t.waitAlert("저장"); try await t.choose("원본 덮어쓰기", stay: true); try await t.waitAlert("저장 검증 보고", 30); t.check((t.alert?.message ?? "").contains("원본 덮어쓰기"), "보고 '원본 덮어쓰기'"); t.check(try await t.read(url).text.contains("over"), "원본이 바뀜"); t.check((try? Data(contentsOf: url.appendingPathExtension("bak"))) == original, ".bak = 옛 원본")
            try await t.openFromNas("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("nasover"); try await t.press("파일", "사본 저장"); try await t.waitAlert("저장"); try await t.choose("원본 덮어쓰기", stay: true); try await t.waitAlert("저장 검증 보고", 30); let list = try await t.nasList(); t.check(list.contains("body.hwpx.bak"), "NAS: \(list.joined(separator: ", "))"); t.check(try await t.nasFile("body.hwpx.bak") == original, "NAS .bak = 옛 원본"); let f = t.suite.appendingPathComponent("nas-over.hwpx"); try await t.nasFile("body.hwpx").write(to: f); t.check(try await t.read(f).text.contains("nasover"), "NAS 원본이 바뀜")
            try await t.open("form.hwp"); try await t.press("파일", "사본 저장"); try await t.waitAlert("저장"); t.check(!t.titles().contains { $0.hasPrefix("원본 덮어쓰기") }, "hwp 원본은 메뉴에 없음"); t.note("리본 이름은 '다른 이름으로 저장'이 아니라 '사본 저장'")
        }
        add(115) { t in
            try await t.openFromNas("pages.hwpx"); t.seen = false; try await t.press("파일", "내보내기"); try await t.waitAlert("내보내기")
            let watch = Task { @MainActor in while !Task.isCancelled { if t.status.contains("내보내는 중") { t.seen = true }; try? await Task.sleep(nanoseconds: 5_000_000) } }
            try await t.choose("PDF"); let done = await t.maybe(60) { t.status.contains("내보냄 pages.pdf") }; watch.cancel(); t.check(done && t.status.contains("NAS 올림"), "상태줄 '\(t.statusNote)'"); t.check(t.seen, "진행이 보임"); let data = try await t.nasFile("pages.pdf"); let pdf = CGDataProvider(data: data as CFData).flatMap { CGPDFDocument($0) }; t.equal(pdf?.numberOfPages, 8, "NAS 의 PDF 쪽 수"); try data.write(to: t.suite.appendingPathComponent("results/115.pdf")); t.note("PC 대신 이 PDF 를 따로 열어 확인")
        }
        add(116) { t in try await t.open("table.hwpx"); try await t.press("파일", "내보내기"); try await t.waitAlert("내보내기"); try await t.choose("글(txt)"); try await t.wait("내보냄", 20) { t.status.contains("내보냄 table.txt") }; let s = try String(contentsOf: t.caches.appendingPathComponent("Export/table.txt"), encoding: .utf8); for w in ["표 위 문단", "하나 둘 셋", "마지막 칸", "본문 끝"] { t.check(s.contains(w), "'\(w)'") } }
        add(117) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("auto"); let s = await t.maybe(135) { t.status.contains("자동 저장") }; t.check(s, "2분 안팎에 상태줄 '자동 저장'"); await t.key(HIDKey.escape, times: 2); try await t.waitAlert("저장하지 않은 편집"); try await t.choose("저장하지 않고 닫기"); await t.sleep(800); t.check(t.viewer == nil, "저장하지 않고 닫음")
            await t.goHome(); t.root!.topViewController!.present(DocumentViewerViewController(fileURL: t.nasDocs.appendingPathComponent("body.hwpx")), animated: true); try await t.waitAlert("자동 저장본이 있습니다", 30); t.shot("117-ask"); try await t.choose("자동 저장본 열기"); try await t.wait("자동 저장본 열림", 30) { t.status.contains("body.autosave.hwpx") }; try await t.waitDoc(); t.equal(try await t.para(3), "auto", "복구한 글")
        }
        add(118) { t in try await t.open("pages.hwpx"); await t.key(HIDKey.pageDown, times: 4); t.equal(t.page, 5, "넘긴 쪽"); await t.key(HIDKey.escape, times: 2); await t.sleep(800); t.check(t.viewer == nil, "닫음"); try await t.open("pages.hwpx", fresh: false); t.equal(t.page, 5, "다시 열린 쪽") }
        add(119) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("keep"); _ = try await t.save(); await t.goHome(); let fm = FileManager.default, auto = t.caches.appendingPathComponent("AutoSave"); try fm.createDirectory(at: auto, withIntermediateDirectories: true); try Data("x".utf8).write(to: auto.appendingPathComponent("keep.autosave.hwpx"))
            try await t.menu("캐시 비우기"); try await t.waitAlert("캐시 비우기"); let m = t.alert?.message ?? ""; t.check(m.contains("개 항목") && m.contains("MB"), "안내 '\(m.components(separatedBy: "\n")[0])'"); t.shot("119-ask"); try await t.choose("지우기"); await t.sleep(300)
            t.check(!fm.fileExists(atPath: t.nasDocs.appendingPathComponent("body.hwpx").path), "내려받은 문서 지워짐"); t.check(fm.fileExists(atPath: t.saved("body (편집).hwpx").path), "저장한 사본 남음"); t.check(fm.fileExists(atPath: auto.appendingPathComponent("keep.autosave.hwpx").path), "자동 저장본 남음")
        }
    }
}
