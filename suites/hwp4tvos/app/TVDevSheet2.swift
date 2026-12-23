import CoreGraphics
import UIKit

// 시험표 41~80: 저장, 키보드 설정, 입력, 리본, 찾기, 표 칸, 표 다루기.
extension TVDriver {
    /// 시험용 WebDAV(러너에서 도는 tools/suite.py) — 주소는 실행 인자로 받는다.
    var davURL: String { UserDefaults.standard.string(forKey: "tvdev.dav") ?? "" }

    /// NAS 연결을 앱 설정에 넣고, 시험 문서를 올려 둔 뒤 첫 화면 → NAS 목록에서 연다.
    func openFromNas(_ file: String) async throws {
        var s = WebDAVServer(); s.urlString = davURL; s.username = "tester"; s.password = "tester"
        DiagConfig.shared.webdav = s
        UserDefaults.standard.removeObject(forKey: "nas.lastFolder")
        for d in ["Saved", "AutoSave", "Export", "NasDocs"] { try? FileManager.default.removeItem(at: caches.appendingPathComponent(d)) }
        UserDefaults.standard.removeObject(forKey: "view.memory.pages")
        for name in try await nasList() where name != file { try await nas { $0.delete(path: "/dav/" + name, completion: $1) } }
        try await nas { $0.upload(localPath: self.fixture(file).path, toRemotePath: "/dav/" + file, completion: $1) }
        await goHome()
        try await menu("문서 열기 (NAS)")
        try await wait("NAS 목록") { ((self.top as? UITableViewController)?.tableView.numberOfRows(inSection: 0) ?? 0) > 0 }
        try await row(file)
        try await waitDoc()
        tableControl = 0
    }
    func nas(_ run: @escaping (WebDAVClient, @escaping (Result<Void, Error>) -> Void) -> Void) async throws {
        let c = WebDAVClient(server: DiagConfig.shared.webdav!)
        defer { withExtendedLifetime(c) {} }        // 풀리면 답이 오지 않는다
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<Void, Error>) in run(c) { k.resume(with: $0) } }
    }
    func nasList() async throws -> [String] {
        let c = WebDAVClient(server: DiagConfig.shared.webdav!)
        defer { withExtendedLifetime(c) {} }
        return try await withCheckedThrowingContinuation { (k: CheckedContinuation<[WebDAVItem], Error>) in c.list(path: "/dav") { k.resume(with: $0) } }.map(\.name)
    }
    func nasFile(_ name: String) async throws -> Data {
        try await URLSession.shared.data(from: URL(string: davURL)!.appendingPathComponent(name)).0
    }
    /// 시험용 NAS 를 끄고 켠다(조종 포트 = NAS 포트 + 1).
    func nasPower(_ on: Bool) async throws {
        var c = URLComponents(string: davURL)!; c.port = c.port! + 1; c.path = on ? "/up" : "/down"
        _ = try await URLSession.shared.data(from: c.url!)
        await sleep(300)
    }
    func hwpxCheck(_ url: URL) throws {
        guard let z = ZipProbe.summary(try Data(contentsOf: url)) else { throw TVError("저장본이 ZIP 이 아님") }
        check(z.mimetypeFirstStored, "저장본 구조 정상(항목 \(z.entries)개, mimetype 첫 항목·무압축)")
    }
    /// 문단 p 의 표에서 칸 글 전부.
    func cells(_ p: UInt32) async throws -> [String] {
        let n = try await cell(at(p, cell: 0)).cellCount ?? 0
        var out: [String] = []
        for c in 0..<n {
            var parts: [String] = []
            for q in 0..<(try await cell(at(p, cell: c)).paragraphCount) { parts.append(try await text(at: at(p, cell: c, 0, para: q))) }
            out.append(parts.joined(separator: "\n"))
        }
        return out
    }
    func leaveCellFocus(_ c: UInt32) -> Bool { caret?.cellPath.first?.cell == c }
    var caretCell: UInt32? { caret?.cellPath.first?.cell }
}

extension TVDevSuite {
    @MainActor static func sheet2() {
        add(41) { t in
            let url = try await t.open("body.hwpx"); let original = try Data(contentsOf: url)
            try await t.korean(false); try await t.click(t.at(3)); await t.type("saved")
            await t.key("s", .control); try await t.waitAlert("저장 검증 보고", 30); await t.dismissAlert()
            t.check(t.status.contains("저장됨 body (편집).hwpx") && t.status.contains("KB") && t.status.contains("ms"), "상태줄 '저장됨 body (편집).hwpx · KB · ms'")
            t.check(try await t.read(t.saved("body (편집).hwpx")).text.contains("saved"), "저장본에 고친 글이 있음")
            t.equal(try Data(contentsOf: url), original, "원본 바이트")
            await t.type("2"); try await t.press("파일", "저장"); try await t.waitAlert("저장 검증 보고", 30)
            t.check(try await t.read(t.saved("body (편집).hwpx")).text.contains("saved2"), "리본 저장도 됨")
        }
        add(42) { t in
            try await t.openFromNas("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("nas")
            await t.key("s", .control); try await t.waitAlert("저장 검증 보고", 30); await t.dismissAlert()
            t.check(t.status.contains("NAS 올림"), "상태줄 'NAS 올림'")
            let list = try await t.nasList(); t.check(list.contains { $0.precomposedStringWithCanonicalMapping == "body (편집).hwpx" }, "NAS 폴더: \(list.joined(separator: ", "))")
            let f = t.suite.appendingPathComponent("nas-check.hwpx"); try await t.nasFile("body (편집).hwpx").write(to: f)
            t.check(try await t.read(f).text.contains("nas"), "NAS 에 올라간 파일에 고친 글이 있음")
            t.note("시험용 WebDAV 서버 사용")
        }
        add(43) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("reopen"); _ = try await t.save()
            await t.goHome(); try await t.menu("문서 열기 (기기 안)"); await t.sleep(300)
            try await t.row("body (편집).hwpx", detail: "저장한 사본"); try await t.waitDoc()
            t.equal(try await t.para(3), "reopen", "다시 연 문서의 고친 글")
        }
        add(44) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("pc")
            let f = try await t.save(); try t.hwpxCheck(f); _ = try await t.read(f); t.note("앱에서 다시 열림")
            t.hold = "PC 한글에서 열어 봐야 함"
        }
        add(45) { t in
            let url = try await t.open("form.hwp"); let original = try Data(contentsOf: url); let before = try await t.text()
            try await t.korean(false); await t.type("zzz"); t.check(try await t.text().contains("zzz"), "고친 글이 들어감")
            let f = try await t.save(); await t.goHome()
            t.check(try await t.read(f).text.contains("zzz"), "저장본에는 고친 글이 있음")
            t.equal(try Data(contentsOf: url), original, "원본 .hwp 바이트")
            try await t.open("form.hwp", fresh: false); await t.dismissAlert()
            t.equal(try await t.text(), before, "다시 연 원본의 글")
        }
        add(46) { t in
            try await t.menu("키보드 설정")
            @MainActor func log() -> String { (t.peek(t.top, "logLabel") as UILabel?)?.text ?? "" }
            @MainActor func prompt() -> String { (t.peek(t.top, "promptLabel") as UILabel?)?.text ?? "" }
            t.check(prompt().contains("①"), "① 안내"); await t.tap(HIDKey.a, .control); await t.sleep(50); t.check(prompt().contains("②"), "키를 누르자 바로 ②로")
            await t.tap(K.c("q")); await t.sleep(50); t.check(prompt().contains("③") && log().contains("오른쪽 Ctrl 자리"), "다른 키도 바로 기록됨: \(log().components(separatedBy: "\n").last ?? "")")
        }
        add(47) { t in
            try await t.menu("키보드 설정")
            @MainActor func log() -> String { (t.peek(t.top, "logLabel") as UILabel?)?.text ?? "" }
            @MainActor func prompt() -> String { (t.peek(t.top, "promptLabel") as UILabel?)?.text ?? "" }
            await t.tap(HIDKey.a, .control); t.down(228, .control); t.down(HIDKey.a, .control); t.up(HIDKey.a, .control); t.up(228)
            await t.tap(HIDKey.escape); await t.tap(HIDKey.lang1); await t.tap(145); await t.sleep(80)
            t.check(log().contains("단축키 ⌘·Ctrl"), "건너뛴 단축키 = 둘 다"); t.check(log().contains("한자 한자(LANG2)"), "한자 기록")
            await t.tap(HIDKey.escape); await t.sleep(80)
            t.check(prompt().contains("①") && log().isEmpty, "끝에서 Esc: 처음부터, 앞 기록 지워짐")
            for _ in 0..<5 { await t.tap(HIDKey.escape) }
            await t.sleep(80)
            t.check(log().contains("한자 없음") && log().contains("오른쪽 Ctrl 없음"), "앞에서 넣은 한자·오른쪽 Ctrl 이 남지 않음")
            await t.tap(HIDKey.returnKey); await t.sleep(500); t.equal(KeyboardProfileStore.shared.profile?.shortcutModifier, .either, "저장된 단축키")
        }
        add(48) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3)); let k = t.editor?.koreanMode
            await t.key(HIDKey.space, .control); t.check(t.editor?.koreanMode != k, "Ctrl+Space 로 한/영 바뀜"); t.equal(try await t.para(3), "", "글은 안 들어감")
        }
        add(49) { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); let before = try await t.text()
            await t.key("a", .command); await t.key("c", .command); t.equal(try await t.text(), before, "⌘A·⌘C 뒤 글")
        }
        add(50) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.drag(t.at(1, 0), t.at(1, 2))
            await t.type("r"); t.equal(try await t.para(1), "ㄱ 바나나 사과 포도 사과", "한 글자 덮어씀")
            await t.key(HIDKey.backspace); t.equal(try await t.para(1), " 바나나 사과 포도 사과", "자모를 다 지운 뒤")
        }
        add(51) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3)); await t.type("rk"); await t.key(HIDKey.escape)
            let after = try await t.para(3)
            t.note("조합 중 Esc 뒤 글: '\(after)', 캐럿 \(t.editing ? "있음" : "없음")")
            if t.editing { await t.key(HIDKey.escape); t.note("Esc 한 번 더 누르면 편집이 끝남") }
            await t.sleep(700); t.check(!t.editing && t.caretView?.isHidden == true, "편집이 끝난 뒤 캐럿이 다시 생기지 않음"); t.equal(try await t.para(3), after, "글이 더 바뀌지 않음")
        }
        add(52) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(3)); await t.type("rk")
            await t.key(HIDKey.f3, .alternate); try await t.waitAlert("저장하지 않은 편집"); t.equal(try await t.para(3), "가", "조합 중이던 글이 굳음")
            try await t.choose("저장하지 않고 닫기"); await t.sleep(800); t.check(t.viewer == nil, "문서가 닫힘")
            try await t.open("body.hwpx"); try await t.click(t.at(3)); await t.type("rk")
            for _ in 0..<3 where t.alert == nil && t.viewer != nil { await t.key(HIDKey.escape); await t.sleep(300) }
            if t.alert != nil { try await t.choose("저장하지 않고 닫기"); await t.sleep(800) }
            t.check(t.viewer == nil, "Esc 로도 닫힘")
            let logs = (try? FileManager.default.contentsOfDirectory(at: t.caches.appendingPathComponent("Diag"), includingPropertiesForKeys: nil)) ?? []
            let tail = logs.filter { $0.pathExtension == "log" }.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined().components(separatedBy: "n=52 begin=1").last ?? ""
            t.check(!tail.contains("세션이 이미 닫혔습니다") && !tail.contains("sessionClosed"), "로그에 닫힌 세션 오류 없음")
        }
        add(53) { t in
            try await t.open("body.hwpx"); try await t.korean(true); try await t.click(t.at(1, 2)); let before = try await t.para(1)
            let p = try await t.window(t.at(5, 0)); await t.clickWindow(p)
            for ch in "rk" { await t.tap(K.plain[ch]!) }
            await t.settle()
            t.equal(try await t.para(5), "가다음 문단입니다 검사용", "새로 누른 문단"); t.equal(try await t.para(1), before, "앞 자리 문단")
        }
        add(54) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(4, 0))
            t.down(HIDKey.right); await t.sleep(700)
            t.check(!t.hasSelection && (t.caret?.scalarOffset ?? 0) > 2, "누르고 있으면 이동(\(t.caret?.scalarOffset ?? 0)칸)")
            t.down(225, .shift); await t.sleep(500); await t.settle(); let grown = try await t.selected().count
            t.check(grown >= 4, "Shift 를 누르면 선택이 늘어남(\(grown)자)")
            t.up(225); await t.sleep(400); let mid = t.caret?.scalarOffset ?? 0
            t.check(!t.hasSelection, "Shift 를 떼면 선택이 풀리고 이동만"); await t.sleep(300); t.check((t.caret?.scalarOffset ?? 0) > mid, "계속 이동 중")
            t.up(HIDKey.right); await t.settle()
        }
        add(55) { t in
            try await t.open("body.hwpx"); try await t.drag(t.at(0, 0), t.at(0, 3))
            t.check(try await t.ribbonButton("편집", "오려두기").isEnabled, "오려두기 켜짐"); t.check(try await t.ribbonButton("편집", "복사").isEnabled, "복사 켜짐"); t.shot("55-ribbon")
            await t.leaveRibbon(); try await t.press("편집", "복사"); t.check(t.editor?.hasClipboard == true, "복사됨")
            try await t.press("편집", "오려두기"); t.equal(try await t.para(0), " ABC abc 123", "오려둔 뒤")
        }
        add(56) { t in
            try await t.open("body.hwpx"); var steps: [String] = []
            for _ in 0..<4 { await t.key("h", .control); try await t.waitAlert("찾아 바꾸기"); try t.fill("사과", "배"); try await t.choose("바꾸기"); steps.append(try await t.para(1)) }
            t.check(steps[1] == "배 바나나 사과 포도 사과", "첫 번째 것부터: \(steps[1])"); t.check(steps[2] == "배 바나나 배 포도 사과", "두 번째: \(steps[2])"); t.check(steps[3] == "배 바나나 배 포도 배", "세 번째: \(steps[3])")
            t.note("처음 한 번은 찾기만 함(39번 규칙)이라 단추는 4번 누름")
        }
        add(57) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(2, 0)); await t.key("f", .control); try await t.waitAlert("찾기"); try t.fill("가"); try await t.choose("다음 찾기")
            var seen = [t.selection?.anchor]
            for _ in 0..<2 { await t.key("l", .control); seen.append(t.selection?.anchor) }
            t.check(seen == [t.at(2, 0), t.at(2, 1), t.at(2, 2)], "차례: " + seen.map { "\($0?.paragraph ?? 99):\($0?.scalarOffset ?? 99)" }.joined(separator: " → "))
        }
        add(58) { t in
            try await t.open("body.hwpx"); await t.key(HIDKey.escape); t.check(!t.editing, "캐럿 없음")
            await t.key("f", .control); try await t.waitAlert("찾기"); try t.fill("사과"); try await t.choose("다음 찾기")
            t.equal(try await t.selected(), "사과", "고른 글"); t.equal(t.selection?.anchor, t.at(1, 0), "첫 번째 자리")
        }
        add(59) { t in
            try await t.open("tablefirst.hwpx"); await t.key("h", .control); try await t.waitAlert("찾아 바꾸기"); try t.fill("사과", "배"); try await t.choose("모두 바꾸기")
            let s = try await t.text(); t.check(s.contains("배 바나나 배 포도 배"), "본문이 바뀜"); t.check(!s.contains("사과"), "남은 '사과' 없음")
            t.check(t.status.contains("모두 바꿈"), "상태줄: \(t.status.components(separatedBy: "⚠︎ ").last ?? "-")"); t.equal(t.caret?.scalarOffset, 0, "캐럿은 문단 처음")
        }
        add(60) { t in
            try await t.open("longp.hwpx"); let pages = t.totalPages; try await t.click(t.at(1, 3)); await t.key(HIDKey.f3, times: 3)
            t.check(try await t.selected().count > 1000, "긴 문단 선택")
            await t.key("]", .control, times: 5); t.equal(try await t.char(t.at(1, 5)).fontSize, 1500, "글자 크기"); t.check(t.totalPages > pages, "쪽 수 \(pages)→\(t.totalPages)")
            let n = UInt32(try await t.para(1).unicodeScalars.count)
            let rects = try await t.ask(.selectionRects(selection: RhwpTextSelection(anchor: t.at(1, 0), focus: t.at(1, n))), as: [RhwpSelectionRect].self)
            var overlap = 0
            for (a, b) in zip(rects, rects.dropFirst()) where a.page == b.page && b.bounds.y < a.bounds.y + a.bounds.height * 0.9 && b.bounds.y != a.bounds.y { overlap += 1 }
            t.check(rects.count > 10 && overlap == 0, "줄 \(rects.count)개, 겹친 줄 \(overlap)개")
        }
        add(61) { t in
            try await t.openFromNas("body.hwpx"); try await t.korean(false); try await t.click(t.at(3)); await t.type("fail")
            try await t.nasPower(false); defer { Task { try? await t.nasPower(true) } }
            await t.key("s", .control); try await t.waitAlert("저장 검증 보고", 90); t.check((t.alert?.message ?? "").contains("NAS 실패"), "보고 창에 'NAS 실패'"); await t.dismissAlert()
            t.check(t.status.contains("NAS 올리기 실패"), "NAS 끊김: 상태줄 'NAS 올리기 실패'")
            try await t.nasPower(true); await t.key("s", .control); try await t.waitAlert("저장 검증 보고", 60); await t.dismissAlert(); t.check(t.status.contains("NAS 올림"), "다시 저장하면 정상")
            let dir = t.caches.appendingPathComponent("Saved"), fm = FileManager.default
            try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path); defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
            await t.key("s", .control); let shown = await t.maybe(20) { t.status.contains("저장 실패") }; t.check(shown, "앱 안 폴더에 못 쓰면 상태줄 '저장 실패'")
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path); await t.key("s", .control); try await t.waitAlert("저장 검증 보고", 60); await t.dismissAlert(); t.check(t.status.contains("저장됨"), "쓸 수 있게 되면 정상 저장")
        }
        add(62) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.korean(false); try await t.click(t.at(1, cell: 1, 2)); await t.type("abc12")
            t.equal(try await t.text(at: t.at(1, cell: 1)), "사과abc12", "칸 글"); t.equal(t.caretCell, 1, "캐럿이 있는 칸")
        }
        add(63) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.korean(true); try await t.click(t.at(1, cell: 2)); await t.type("gks")
            t.equal(try await t.text(at: t.at(1, cell: 2)), "한", "조합 중 칸 글"); await t.type("rmf"); t.equal(try await t.text(at: t.at(1, cell: 2)), "한글", "칸 글")
        }
        add(64) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 0, 1))
            await t.key(HIDKey.deleteForward); t.equal(try await t.text(at: t.at(1, cell: 0)), "하 둘 셋", "Delete 뒤")
            await t.key(HIDKey.backspace); t.equal(try await t.text(at: t.at(1, cell: 0)), " 둘 셋", "Backspace 뒤")
            await t.key(HIDKey.backspace); t.equal(try await t.text(at: t.at(1, cell: 0)), " 둘 셋", "칸 맨 앞 Backspace 뒤"); t.equal(t.caretCell, 0, "캐럿 칸")
        }
        add(65) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); let h = try await t.rect(t.at(2)).y
            try await t.click(t.at(1, cell: 0, 3)); await t.key(HIDKey.returnKey, times: 3)
            t.equal(try await t.cell(t.at(1, cell: 0)).paragraphCount, 4, "칸 안 문단 수"); t.equal(try await t.text(at: t.at(1, cell: 0)), "하나 ", "첫 문단")
            let h2 = try await t.rect(t.at(2)).y; t.check(h2 > h + 5, "표 아래 글이 내려감 \(Int(h))→\(Int(h2))")
        }
        add(66) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 0, 2))
            await t.key(HIDKey.left); t.equal(t.caret?.scalarOffset, 1, "←"); await t.key(HIDKey.right); t.equal(t.caret?.scalarOffset, 2, "→")
            await t.key(HIDKey.home); t.equal(t.caret?.scalarOffset, 0, "Home"); await t.key(HIDKey.end); t.equal(t.caret?.scalarOffset, 6, "End")
            await t.key(HIDKey.up); t.check(t.caret?.cellPath.isEmpty == true, "첫 줄에서 ↑ → 본문 편집으로(지금 \(t.caretCell.map { "칸 \($0) 의 \(t.caret?.scalarOffset ?? 99)번째" } ?? "본문"))"); await t.key(HIDKey.home); await t.key(HIDKey.left); t.note("칸 처음에서 ← 를 누르면 \(t.caretCell == nil ? "본문으로 나감" : "칸에 머묾")"); if t.caretCell != nil { return }; try await t.korean(false); await t.type("z")
            t.check(try await t.para(0).contains("z"), "본문에서 이어 입력됨")
        }
        add(67) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.korean(true); try await t.click(t.at(1, cell: 2)); await t.type("gksrmf"); await t.key(HIDKey.right)
            t.equal(try await t.text(at: t.at(1, cell: 2)), "한글", "넣은 단어"); await t.key("z", .control); t.equal(try await t.text(at: t.at(1, cell: 2)), "", "Ctrl+Z 한 번 뒤")
            t.note("캐럿은 \(t.caretCell.map { "칸 \($0)" } ?? "본문") 에 있음(144번에서 '칸에 남음'으로 바뀐 규칙)")
        }
        add(68) { t in
            try await t.open("tableonly.hwpx"); try await t.findTable(in: 0); try await t.korean(false); try await t.click(t.at(0, cell: 1)); await t.type("kim")
            t.equal(try await t.text(at: t.at(0, cell: 1)), "kim", "칸 글"); t.check(!t.status.contains("편집할 수 있는 본문 문단이 없습니다"), "'본문 문단이 없습니다' 안 나옴")
        }
        add(69) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 0, 1)); await t.key("b", .control)
            t.check(t.status.contains("⚠︎"), "칸에서 고른 글 없이 Ctrl+B 안내: \(t.status.components(separatedBy: "⚠︎ ").last?.components(separatedBy: " · [").first ?? "-")")
            await t.key("a", .control); t.note("칸 안 Ctrl+A 는 이제 됨(83번): '\(try await t.selected())' 선택")
            try await t.open("nested.hwpx"); try await t.findTable(in: 1); var inner: Pos?
            for c in UInt32(0)...3 { var p = t.at(1, cell: 1); p.cellPath[0].paragraph = 1; p.cellPath.append(RhwpCellPathEntry(control: c, cell: 0, paragraph: 0)); if (try? await t.rect(p)) != nil { inner = p; break } }
            guard let inner else { throw TVError("안쪽 표 자리를 못 찾음") }
            try await t.korean(false); try await t.click(inner); await t.type("x"); t.check(t.status.contains("표 안의 표"), "표 안의 표 안내: \(t.status.components(separatedBy: "⚠︎ ").last?.components(separatedBy: " · [").first ?? "-")")
        }
        add(70) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.korean(false); try await t.click(t.at(1, cell: 2)); await t.type("cell70"); let f = try await t.save(); try t.hwpxCheck(f)
            let r = try await t.read(f); t.check(r.text.contains("cell70"), "저장본에 고친 칸 글"); t.equal(r.stats.tables, 1, "표 수")
        }
        add(71) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3)); try await t.press("표", "표 만들기"); try await t.waitAlert("표 만들기"); try await t.choose("3 × 3")
            t.check(t.status.contains("표 3×3 만듦"), "상태줄 '표 3×3 만듦'"); t.equal(try await t.stats().tables, 1, "표 수"); t.equal(t.caretCell, 0, "캐럿 칸")
            if let c = t.caret { t.equal(try await t.cell(c).cellCount, 9, "칸 수") }
        }
        add(72) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3))
            @MainActor func make(_ r: String, _ c: String) async throws { try await t.press("표", "표 만들기"); try await t.waitAlert("표 만들기"); try await t.choose("직접 입력", stay: true); try await t.waitAlert("표 크기"); try t.fill(r, c); try await t.choose("만들기") }
            try await make("0", "2"); t.check(t.status.contains("줄 1~64, 칸 1~32"), "줄 0 안내"); try await make("3", "40"); t.check(t.status.contains("줄 1~64, 칸 1~32"), "칸 40 안내"); t.equal(try await t.stats().tables, 0, "표 안 생김")
            try await make("7", "2"); t.equal(try await t.stats().tables, 1, "표 수"); if let c = t.caret { t.equal(try await t.cell(c).cellCount, 14, "칸 수(7×2)") }
        }
        @MainActor func addLine(_ n: Int, rows: Bool) {
            add(n) { t in
                try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 4, 1))
                let item = rows ? "줄 추가" : "칸 추가"
                for (where_, bump) in [(rows ? "위에" : "왼쪽에", 1), (rows ? "아래에" : "오른쪽에", 0)] {
                    let was = try await t.cell(t.caret!); try await t.press("표", item); try await t.waitAlert(item); try await t.choose(where_)
                    let now = try await t.cell(t.caret!)
                    t.equal(now.cellCount, (was.cellCount ?? 0) + 3, "\(where_) 추가 뒤 칸 수"); t.equal(try await t.text(at: t.caret!), "abc ABC", "캐럿은 원래 칸")
                    t.equal(Int((rows ? now.row : now.col) ?? 99), Int((rows ? was.row : was.col) ?? 0) + bump, "원래 칸의 \(rows ? "줄" : "열") 번호")
                    var q = t.caret!; q.cellPath[0].paragraph = 0
                    if let nb = rows ? (bump == 1 ? now.up : now.down) : (bump == 1 ? now.left : now.right) { q.cellPath[0].cell = nb; q.scalarOffset = 0; t.equal(try await t.text(at: q), "", "새 칸은 빔") } else { t.check(false, "이웃 칸 없음") }
                }
            }
        }
        addLine(73, rows: true); addLine(74, rows: false)
        add(75) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 4, 1)); try await t.press("표", "줄 삭제")
            var c = try await t.cells(1); t.equal(c.count, 6, "줄 삭제 뒤 칸 수"); t.check(!c.contains("abc ABC") && c.contains("사과"), "가운데 줄이 지워짐: \(c.joined(separator: "/"))")
            try await t.click(t.at(1, cell: 1)); try await t.press("표", "칸 삭제"); c = try await t.cells(1); t.equal(c.count, 4, "칸 삭제 뒤 칸 수"); t.check(!c.contains("사과"), "가운데 열이 지워짐: \(c.joined(separator: "/"))")
            try await t.click(t.at(1, cell: 0)); try await t.press("표", "줄 삭제"); try await t.click(t.at(1, cell: 0)); try await t.press("표", "줄 삭제")
            t.check(t.status.contains("⚠︎"), "마지막 줄 거부: \(t.status.components(separatedBy: "⚠︎ ").last?.components(separatedBy: " · [").first ?? "-")"); t.equal(try await t.cells(1).count, 2, "칸 수 그대로")
            try await t.press("표", "칸 삭제"); try await t.click(t.at(1, cell: 0)); try await t.press("표", "칸 삭제"); t.check(t.status.contains("⚠︎"), "마지막 칸 거부: \(t.status.components(separatedBy: "⚠︎ ").last?.components(separatedBy: " · [").first ?? "-")"); t.equal(try await t.cells(1).count, 1, "칸 수 그대로")
        }
        add(76) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 0)); try await t.press("표", "합치기"); t.check(t.status.contains("합칠 칸을 끌어서 고르십시오"), "끌지 않으면 안내")
            try await t.drag(t.at(1, cell: 0, 1), t.at(1, cell: 1, 1)); try await t.press("표", "합치기")
            let c = try await t.cells(1); t.equal(c.count, 8, "칸 수"); t.check(t.status.contains("칸 합침"), "상태줄 '칸 합침'"); t.check(c[0].contains("하나 둘 셋"), "합친 칸 글: \(c[0])")
        }
        add(77) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.drag(t.at(1, cell: 0, 1), t.at(1, cell: 1, 1)); try await t.press("표", "합치기"); t.equal(try await t.cells(1).count, 8, "합친 뒤 칸 수")
            try await t.click(t.at(1, cell: 0)); try await t.press("표", "나누기"); t.equal(try await t.cells(1).count, 9, "나눈 뒤 칸 수")
        }
        add(78) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); let before = try await t.cells(1)
            try await t.click(t.at(1, cell: 4)); try await t.press("표", "줄 추가"); try await t.waitAlert("줄 추가"); try await t.choose("위에"); t.equal(try await t.cells(1).count, 12, "줄 추가 뒤 칸 수"); await t.key("z", .control); t.equal(try await t.cells(1), before, "Ctrl+Z 한 번 뒤 표")
            try await t.drag(t.at(1, cell: 0, 1), t.at(1, cell: 1, 1)); try await t.press("표", "합치기"); t.equal(try await t.cells(1).count, 8, "합친 뒤 칸 수"); await t.key("z", .control); t.equal(try await t.cells(1), before, "Ctrl+Z 한 번 뒤 표")
        }
        add(79) { t in
            try await t.open("table.hwpx"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 4)); try await t.rightClick(t.at(1, cell: 4)); var n = t.titles()
            for w in ["위에 줄 추가", "아래에 줄 추가", "왼쪽에 칸 추가", "오른쪽에 칸 추가", "줄 지우기", "칸 지우기", "칸 합치기", "칸 나누기"] { t.check(n.contains { $0.hasPrefix(w) }, "칸 메뉴 '\(w)'") }
            try await t.choose("아래에 줄 추가"); t.equal(try await t.cells(1).count, 12, "메뉴로 줄 추가"); try await t.click(t.at(0)); try await t.rightClick(t.at(0)); n = t.titles()
            t.check(n.contains("표 만들기…") && !n.contains("줄 지우기"), "본문 메뉴 '표 만들기…'")
        }
        add(80) { t in
            try await t.open("body.hwpx"); try await t.click(t.at(3)); await t.key("n", .control); await t.key(K.c("t")); try await t.waitAlert("표 만들기"); try await t.choose("3 × 3")
            try await t.korean(false); await t.type("m1"); await t.key(HIDKey.tab); await t.type("m2")
            await t.key(HIDKey.f5); await t.key(HIDKey.left); await t.key(K.c("m")); let p = t.caret!.paragraph; t.tableControl = t.caret!.cellPath[0].control; let shape = try await t.cells(p); t.equal(shape.count, 8, "합친 뒤 칸 수")
            let f = try await t.save(); try t.hwpxCheck(f); await t.goHome(); try await t.menu("문서 열기 (기기 안)"); await t.sleep(300); try await t.row("body (편집).hwpx", detail: "저장한 사본"); try await t.waitDoc()
            var found: [String] = []
            for q in 0..<UInt32(try await t.paragraphs()) { if (try? await t.findTable(in: q)) != nil { found = try await t.cells(q); break } }
            t.equal(found, shape, "앱에서 다시 연 표의 칸"); t.note("PC 한글 확인은 못 함")
        }
    }
}
