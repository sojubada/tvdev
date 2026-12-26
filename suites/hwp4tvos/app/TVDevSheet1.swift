import UIKit

// 시험표 1~40: 키보드 설정, 입력, 이동·선택, 되돌리기, 클립보드, 메뉴, 화면, 글자·문단 모양, 찾기.
extension TVDevSuite {
    @MainActor static func sheet1() {
        add(1) { t in
            KeyboardProfileStore.shared.reset()
            try await t.menu("키보드 맞추기")
            try await t.wait("키보드 설정 화면") { t.top is KeyboardSetupViewController }
            @MainActor func log() -> String { (t.peek(t.top, "logLabel") as UILabel?)?.text ?? "" }
            await t.tap(HIDKey.a, .control); await t.sleep(60)
            t.check(log().contains("왼쪽 Ctrl = 왼Ctrl"), "① 왼쪽 Ctrl 기록")
            t.down(228, .control); t.down(HIDKey.a, .control); t.up(HIDKey.a, .control); t.up(228); await t.sleep(60)
            t.check(log().contains("오른쪽 Ctrl = 오른Ctrl"), "② 오른쪽 Ctrl 기록")
            await t.tap(K.c("c"), .control); await t.sleep(60)
            t.check(log().contains("단축키 = Ctrl"), "③ 복사 단축키 기록")
            t.down(230, .alternate); t.up(230); await t.sleep(60)
            t.check(log().contains("한/영 = 오른Alt"), "④ 한/영 기록")
            await t.tap(HIDKey.escape); await t.sleep(60)
            t.check(log().contains("단축키 Ctrl · 한/영") && log().contains("한자 없음"), "끝 요약")
            t.shot("1-summary")
            await t.tap(HIDKey.returnKey); await t.sleep(700)
            t.check(t.top is RootViewController, "Return 뒤 첫 화면")
            t.check(KeyboardProfileStore.shared.profile?.shortcutModifier == .control, "설정 저장됨")
        }
        add(2) { t in
            KeyboardProfileStore.shared.reset()
            UserDefaults.standard.removeObject(forKey: "keyboard.setupOffered")
            try await t.open("body.hwpx")
            await t.clickWindow(try await t.window(t.at(0, 2)))
            try await t.waitAlert("키보드 설정")
            t.check(true, "처음 클릭에 안내 창이 뜸")
            t.shot("2-offer")
            try await t.choose("나중에")
            try await t.click(t.at(1, 3)); await t.sleep(500)
            t.check(t.alert == nil, "두 번째 클릭에는 안 뜸")
            try await t.open("body.hwpx", fresh: false)
            try await t.click(t.at(0, 2)); await t.sleep(500)
            t.check(t.alert == nil, "다시 열어 클릭해도 안 뜸")
        }
        add(3) { t in
            try await t.open("body.hwpx"); try await t.korean(false)
            let before = try await t.para(3)
            for (m, good, bad) in [(KeyboardProfile.ShortcutModifier.control, UIKeyModifierFlags.control, UIKeyModifierFlags.command), (.command, .command, .control)] {
                t.profile(m)
                try await t.click(t.at(3)); await t.type("x")
                await t.key("z", bad)
                t.equal(try await t.para(3), before + "x", "\(m.rawValue) 설정, 다른 수식키+Z 뒤 글")
                await t.key("z", good)
                t.equal(try await t.para(3), before, "\(m.rawValue)+Z 뒤 글")
            }
        }
        add(4) { t in
            try await t.open("body.hwpx")
            await t.key(HIDKey.escape); t.check(!t.editing, "클릭 전 캐럿 없음")
            try await t.click(t.at(0, 4))
            t.check(t.editing, "클릭으로 캐럿 생김")
            t.equal(t.caret, t.at(0, 4), "캐럿 자리")
            t.check(t.status.contains("[편집 한]") || t.status.contains("[편집 영]"), "상태줄 [편집 한/영]")
            guard let v = t.caretView else { throw TVError("캐럿 뷰 없음") }
            var seen: Set<Bool> = []
            for _ in 0..<30 { seen.insert(v.alpha > 0.5); await t.sleep(50) }
            t.check(!v.isHidden && seen.count == 2, "캐럿이 깜박임")
        }
        add(5) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            await t.type("gks")
            t.equal(try await t.para(3), "한", "조합 중 글"); t.check(t.editor?.isComposing == true, "조합 중")
            await t.type("rmf")
            t.equal(try await t.para(3), "한글", "입력 결과")
        }
        add(6) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            await t.type("rksk"); t.equal(try await t.para(3), "가나", "입력 결과")
        }
        add(7) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            await t.type("ekfr"); t.equal(try await t.para(3), "닭", "입력 결과")
        }
        add(8) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            await t.type("rkr"); t.equal(try await t.para(3), "각", "조합 글")
            for want in ["가", "ㄱ", ""] {
                await t.key(HIDKey.backspace); t.equal(try await t.para(3), want, "Backspace 뒤")
            }
        }
        add(9) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            t.check(t.status.contains("[편집 한]"), "처음 [편집 한]")
            await t.key(HIDKey.lang1); t.check(t.status.contains("[편집 영]"), "한/영 키(LANG1) → 영")
            t.down(230, .alternate); await t.sleep(40); t.up(230); await t.settle()
            t.check(t.status.contains("[편집 한]"), "오른쪽 Alt 홀로 → 한")
            await t.key(HIDKey.space, .control); t.check(t.status.contains("[편집 영]"), "Ctrl+Space → 영")
            KeyboardProfileStore.shared.reset()
            await t.key(HIDKey.capsLock); t.check(t.status.contains("[편집 한]"), "Caps Lock(설정 전 기본값) → 한")
        }
        add(10) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3))
            await t.type("abc 123 !?"); t.equal(try await t.para(3), "abc 123 !?", "입력 결과")
        }
        add(11) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3))
            await t.type("rk"); t.check(t.editor?.isComposing == true, "조합 중")
            await t.key(HIDKey.space)
            t.equal(try await t.para(3), "가 ", "입력 결과"); t.check(t.editor?.isComposing == false, "조합이 굳음")
        }
        add(12) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(0, 2))
            await t.key(HIDKey.backspace); t.equal(try await t.para(0), "가다 ABC abc 123", "Backspace 뒤")
            await t.key(HIDKey.deleteForward); t.equal(try await t.para(0), "가 ABC abc 123", "Delete 뒤")
        }
        add(13) { t in
            try await t.open("body.hwpx"); let n = try await t.paragraphs()
            try await t.click(t.at(0, 3)); await t.key(HIDKey.returnKey)
            t.equal(try await t.paragraphs(), n + 1, "문단 수")
            t.equal(try await t.para(0), "가나다", "앞 문단"); t.equal(try await t.para(1), " ABC abc 123", "뒤 문단")
            t.equal(t.caret, t.at(1, 0), "캐럿")
        }
        add(14) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(4, 120))
            let n = try await t.para(4).unicodeScalars.count
            t.down(HIDKey.backspace); await t.sleep(300)
            let early = try await t.para(4).unicodeScalars.count
            await t.sleep(1000); t.up(HIDKey.backspace); await t.settle()
            let late = try await t.para(4).unicodeScalars.count
            await t.sleep(400)
            let rest = try await t.para(4).unicodeScalars.count
            t.equal(n - early, 1, "0.3초에 지운 글자"); t.check(n - late >= 8, "1.3초에 지운 글자 \(n - late)"); t.equal(rest, late, "뗀 뒤 글자 수")
            let from = t.caret?.scalarOffset ?? 0
            t.down(HIDKey.right); await t.sleep(1300); t.up(HIDKey.right); await t.settle()
            let to = t.caret?.scalarOffset ?? 0
            t.check(to >= from + 8, "→ 1.3초에 \(Int(to) - Int(from))칸 이동")
        }
        add(15) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 5))
            await t.key(HIDKey.left); t.equal(t.caret, t.at(1, 4), "←")
            await t.key(HIDKey.right, times: 2); t.equal(t.caret, t.at(1, 6), "→ 두 번")
            await t.key(HIDKey.home); t.equal(t.caret, t.at(1, 0), "Home")
            await t.key(HIDKey.end); t.equal(t.caret, t.at(1, 15), "End")
            await t.key(HIDKey.up); t.equal(t.caret?.paragraph, 0, "↑ 문단")
            await t.key(HIDKey.down, times: 2); t.equal(t.caret?.paragraph, 2, "↓ 두 번 문단")
        }
        add(16) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(0, 0))
            await t.key(HIDKey.right, .shift, times: 3)
            t.equal(try await t.selected(), "가나다", "Shift+→ 세 번 고른 글"); t.check(!t.selectionRects.isEmpty, "선택 표시 있음")
            t.shot("16-right")
            await t.key(HIDKey.down, .shift)
            t.equal(t.selection?.focus.paragraph, 1, "Shift+↓ 뒤 끝 문단"); t.check(t.selectionRects.count >= 2, "두 줄에 선택 표시")
        }
        add(17) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(1, 0), t.at(1, 6))
            t.equal(try await t.selected(), "사과 바나나", "끌어서 고른 글"); t.check(!t.selectionRects.isEmpty, "선택 표시 있음")
        }
        add(18) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 2)); await t.key("a", .control)
            let s = try await t.selected()
            t.check(s.hasPrefix("가나다") && s.hasSuffix("마지막 문단"), "처음부터 끝까지 선택(\(s.count)자)")
        }
        add(19) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3)); await t.type("gksrmf")
            await t.key("z", .control); t.equal(try await t.para(3), "한", "Ctrl+Z 한 번")
            await t.key("z", .control); t.equal(try await t.para(3), "", "Ctrl+Z 두 번")
        }
        add(20) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("ab")
            let typed = try await t.para(3)
            await t.key("z", .control); let undone = try await t.para(3)
            t.check(undone != typed, "Ctrl+Z 로 취소됨('\(undone)')")
            await t.key("z", [.control, .shift]); t.equal(try await t.para(3), typed, "Ctrl+Shift+Z 뒤")
        }
        add(21) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); await t.key("c", .control)
            try await t.click(t.at(5, 0)); await t.key("v", .control)
            t.equal(try await t.para(5), "가나다다음 문단입니다 검사용", "붙인 문단")
        }
        add(22) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); await t.key("x", .control)
            t.equal(try await t.para(0), " ABC abc 123", "오려둔 뒤"); await t.key("v", .control)
            t.equal(try await t.para(0), "가나다 ABC abc 123", "붙인 뒤")
        }
        add(23) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3))
            try await t.rightClick(t.at(0, 1))
            let names = t.titles()
            for want in ["되돌리기", "복사", "굵게", "찾기·바꾸기", "저장 (사본"] { t.check(names.contains { $0.hasPrefix(want) }, "메뉴에 '\(want)'") }
            t.shot("23-menu")
            try await t.choose("굵게")
            t.equal(try await t.char(t.at(0, 0)).bold, true, "메뉴 굵게 실행")
            try await t.menuAt(t.at(0, 1), "모두 선택")
            t.check(try await t.selected().hasSuffix("마지막 문단"), "메뉴 모두 선택 실행")
        }
        add(24) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3))
            try await t.mousePress("글자", "굵게", right: true)
            t.equal(try await t.char(t.at(0, 0)).bold, true, "리본 '굵게' 를 오른쪽 클릭: 굵게"); t.note("뜬 창: \(t.alert?.title ?? "없음")"); await t.dismissAlert()
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); try await t.mousePress("글자", "굵게")
            t.equal(try await t.char(t.at(0, 0)).bold, true, "리본 '굵게' 를 왼쪽 클릭: 굵게"); t.check(t.hasSelection, "고른 글이 그대로 있음")
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); try await t.press("글자", "굵게"); t.equal(try await t.char(t.at(0, 0)).bold, true, "키보드(F10·화살표·Return)로 리본 굵게")
        }
        add(25) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(0, 2))
            await t.key(HIDKey.escape)
            t.check(!t.editing && t.viewer != nil, "첫 Esc: 캐럿만 사라지고 문서는 열려 있음")
            await t.key(HIDKey.escape); await t.sleep(700)
            t.check(t.viewer == nil, "두 번째 Esc: 문서 닫힘")
        }
        add(26) { t in
            try await t.open("onepage.hwpx"); t.equal(t.totalPages, 1, "처음 쪽 수")
            await t.key(HIDKey.pageDown, .control)
            for _ in 0..<8 where t.page == 1 { await t.key(HIDKey.returnKey) }
            t.check(t.totalPages >= 2, "쪽 수 \(t.totalPages)"); t.equal(t.page, 2, "보이는 쪽"); t.equal(t.caretRect?.page, 2, "캐럿 쪽")
            try await t.korean(false); await t.type("next")
            t.check(try await t.text().contains("next"), "다음 쪽에서 이어 입력")
        }
        add(27) { t in
            try await t.open("nested.hwpx"); let before = try await t.text()
            try await t.findTable(in: 1)
            // 표 칸은 4단계에서 편집되게 바뀌었다(62번). 지금도 막는 곳은 표 안의 표다.
            let base = t.at(1, cell: 1)
            var inner: Pos?
            for c in UInt32(0)...3 {
                var p = base; p.cellPath[0].paragraph = 1; p.cellPath.append(RhwpCellPathEntry(control: c, cell: 0, paragraph: 0))
                if (try? await t.rect(p)) != nil { inner = p; break }
            }
            guard let inner else { throw TVError("안쪽 표 자리를 못 찾음") }
            try await t.korean(false); try await t.click(inner); await t.type("x")
            t.check(t.status.contains("편집 불가"), "상태줄 안내: \(t.status.components(separatedBy: "⚠︎ ").last ?? "-")")
            t.equal(try await t.text(), before, "글이 안 바뀜")
            t.note("일반 표 칸은 이제 편집됨(62번)")
        }
        add(28) { t in
            try await t.open("big.hwp"); try await t.korean(true)
            t.note("시뮬레이터, \(t.totalPages)쪽 문서")
            var ms: [Int] = []
            for ch in "gksrmfdlqfurxptmxm" {
                let s = Date(); await t.tap(K.plain[ch]!); await t.settle(); ms.append(Int(Date().timeIntervalSince(s) * 1000))
            }
            let sorted = ms.sorted()
            t.check(true, "키 \(ms.count)번: 누름→화면 갱신 중앙값 \(sorted[sorted.count / 2])ms, 최대 \(sorted.last!)ms")
            t.check(try await t.text().contains("한글"), "입력된 글 확인")
            t.hold = "속도는 실기기에서 판단"
        }
        @MainActor func toggleTest(_ n: Int, _ name: String, _ key: Character?, _ get: @escaping (RhwpCharProperties) -> Bool?) {
            add(n) { t in
                try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3))
                let ink = t.ink()
                @MainActor func hit() async throws { if let key { await t.key(key, .control) } else { try await t.press("글자", name) } }
                try await hit()
                t.equal(get(try await t.char(t.at(0, 1))), true, "\(name) 켬"); t.check(get(try await t.char(t.at(0, 5))) != true, "안 고른 글은 그대로")
                let on = t.ink(); t.check(on != ink, "그림이 바뀜(어두운 점 \(ink)→\(on))"); t.shot("\(n)-on")
                try await hit()
                t.equal(get(try await t.char(t.at(0, 1))) ?? false, false, "한 번 더 누르면 풀림"); t.equal(t.ink(), ink, "그림도 원래대로")
            }
        }
        toggleTest(29, "굵게", "b") { $0.bold }
        toggleTest(30, "기울임", "i") { $0.italic }
        toggleTest(31, "밑줄", "u") { $0.underline }
        toggleTest(32, "취소선", nil) { $0.strikethrough }
        add(33) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3))
            await t.key("]", .control); t.equal(try await t.char(t.at(0, 0)).fontSize, 1100, "Ctrl+] 뒤")
            t.check(t.status.contains("글자 크기 11pt"), "상태줄 '글자 크기 11pt'")
            await t.key("[", .control); t.equal(try await t.char(t.at(0, 0)).fontSize, 1000, "Ctrl+[ 뒤")
            try await t.press("글자", "크기"); try await t.waitAlert("글자 크기"); try await t.choose("+2pt")
            t.equal(try await t.char(t.at(0, 0)).fontSize, 1200, "리본 크기 +2pt 뒤")
        }
        add(34) { t in
            try await t.open("body.hwpx"); let red = t.red()
            try await t.drag(t.at(0, 0), t.at(0, 3)); try await t.press("글자", "글자 색"); try await t.waitAlert("글자 색"); try await t.choose("빨강")
            t.equal(try await t.char(t.at(0, 0)).textColor?.uppercased(), "#C00000", "글자 색")
            t.check(t.red() > red, "빨간 점 \(red)→\(t.red())")
        }
        add(35) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(1, 2))
            var x: [String: Double] = [:]
            for (k, want) in [("l", "left"), ("c", "center"), ("r", "right"), ("j", "justify")] {
                await t.key(Character(k), [.control, .shift])
                t.equal(try await t.paraProps(t.at(1))["alignment"] as? String, want, "Ctrl+Shift+\(k.uppercased())")
                x[want] = try await t.rect(t.at(1)).x
            }
            t.check(x["left"]! < x["center"]! && x["center"]! < x["right"]!, "줄 처음 자리 왼쪽<가운데<오른쪽")
            try await t.press("문단", "가운데"); t.equal(try await t.paraProps(t.at(1))["alignment"] as? String, "center", "리본 가운데")
        }
        add(36) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3)); await t.key("b", .control)
            t.equal(try await t.char(t.at(0, 0)).bold, true, "굵게"); await t.key("z", .control)
            t.equal(try await t.char(t.at(0, 0)).bold ?? false, false, "Ctrl+Z 뒤 굵게")
        }
        add(37) { t in
            try await t.open("body.hwpx"); await t.key("f", .control); try await t.waitAlert("찾기"); try t.fill("사과"); try await t.choose("다음 찾기")
            t.equal(try await t.selected(), "사과", "고른 글"); t.equal(t.selection?.anchor, t.at(1, 0), "찾은 자리")
            t.check(t.status.contains("찾음 · 모두 3곳"), "상태줄 '찾음 · 모두 3곳'")
        }
        add(38) { t in
            try await t.open("body.hwpx"); await t.key("f", .control); try await t.waitAlert("찾기"); try t.fill("사과"); try await t.choose("다음 찾기")
            await t.key("l", .control); t.equal(t.selection?.anchor, t.at(1, 7), "Ctrl+L")
            await t.key("l", .control); t.equal(t.selection?.anchor, t.at(1, 13), "Ctrl+L 한 번 더")
            await t.key("q", .control); await t.key(K.c("l")); t.equal(t.selection?.anchor, t.at(1, 7), "Ctrl+Q, L(거꾸로)")
        }
        add(39) { t in
            try await t.open("body.hwpx")
            @MainActor func again() async throws { await t.key("h", .control); try await t.waitAlert("찾아 바꾸기"); try t.fill("사과", "배"); try await t.choose("바꾸기") }
            try await again(); t.equal(try await t.para(1), "사과 바나나 사과 포도 사과", "첫 번째: 아직 그대로"); t.equal(try await t.selected(), "사과", "첫 번째: 찾음")
            t.check(t.status.contains("찾음"), "상태줄 '찾음'")
            try await again(); t.equal(try await t.para(1), "배 바나나 사과 포도 사과", "두 번째: 바꿈"); t.equal(try await t.selected(), "사과", "두 번째: 다음 것을 찾음")
        }
        add(40) { t in
            try await t.open("body.hwpx"); await t.key("h", .control); try await t.waitAlert("찾아 바꾸기"); try t.fill("사과", "배"); try await t.choose("모두 바꾸기")
            t.equal(try await t.para(1), "배 바나나 배 포도 배", "바꾼 글"); t.check(t.status.contains("모두 바꿈 3곳"), "상태줄 '모두 바꿈 3곳'")
            await t.key("z", .control); t.equal(try await t.para(1), "사과 바나나 사과 포도 사과", "Ctrl+Z 한 번 뒤")
        }
    }
}
