import UIKit

// 추가 기능 — 인쇄(FL-29). 시험 기계의 CUPS 가상 프린터(ippeveprinter)로 실제로 보낸다. 받은 쪽은 out/print 에 그림으로 남는다.
extension TVDriver {
    static let printers = ["TVDev Color": 8631, "TVDev Mono": 8632, "TVDev PDF": 8633]

    func openPrint() async throws -> FormSheet {
        let from = Date()
        await tap(K.plain["p"]!, .control)
        let f = try await waitSheet("인쇄")
        measured("'인쇄' 창 열기", Int(Date().timeIntervalSince(from) * 1000), Limit.open)     // 다른 창과 같게: 누른 때부터 다 열릴 때까지
        await sleep(100)
        return f
    }
    /// 찾은 목록에서 고른다. 시험 기계에서 찾기가 막히면 주소로 넣는다(그 사실을 적는다).
    func printer(_ f: FormSheet, _ name: String) async throws {
        let from = Date()
        func row() -> FormRow? { f.sections[0].rows.first { $0.title.hasSuffix(name) } }
        while row() == nil, Date().timeIntervalSince(from) < 6 { await sleep(50) }
        if let r = row() { if !r.title.hasPrefix("✓") { try await press(f, name) } } else {
            note("찾기에 안 나와 주소로 넣음")
            try await press(f, "주소로 추가")
            try await answer("프린터 주소", ["localhost:\(Self.printers[name]!)/ipp/print"])
        }
        try await wait("프린터 준비됨") { f.sections[0].rows.contains { $0.title.hasPrefix("✓") && $0.detail == "준비됨" } }
    }
    /// 보내고 끝까지 기다린다. 재는 것은 프린터가 받을 때까지다 — 그 뒤는 가상 프린터가 일부러 5~15초 쉬는 시간이라 앱의 빠르기가 아니다.
    func printNow(_ f: FormSheet, _ name: String, _ limit: Int) async throws {
        let from = Date()
        await tap(HIDKey.returnKey, .control)
        func over() -> Bool { PrintCenter.current == nil && ["인쇄 끝", "실패", " 보냄", "않았습니다"].contains { self.status.contains($0) } }
        try await wait("프린터가 받음", 90) { ["기다리는 중", "— 인쇄 중", "프린터가 멈췄"].contains { self.status.contains($0) } || PrintCenter.status.hasPrefix("인쇄 중") || over() }
        measured(name, Int(Date().timeIntervalSince(from) * 1000), limit)
        try await wait("인쇄 끝", 60) { over() }
        check(status.contains("인쇄 끝"), status)
    }
}

extension TVDevSuite {
    @MainActor static func perf4() {
        item(901, "FL-29", "인쇄", "프린터 찾기", "Ctrl+P 로 인쇄 창을 열고 같은 네트워크의 프린터를 기다리기", "찾은 프린터가 목록에 나오고, 고르면 '준비됨' 과 용지·양면 선택이 나옴") { t in
            try await t.open("body.hwpx"); let f = try await t.openPrint(); let from = Date(); try await t.wait("프린터 셋", 15) { TVDriver.printers.keys.allSatisfy { n in f.sections[0].rows.contains { $0.title.hasSuffix(n) } } }; t.measured("프린터 찾기", Int(Date().timeIntervalSince(from) * 1000), 3000); try await t.printer(f, "TVDev Color"); t.check(t.rows(f).contains("양면") && t.rows(f).contains("컬러"), "선택 줄 \(t.rows(f).joined(separator: ", "))"); t.shot("901-list"); await t.key(HIDKey.escape)
        }
        item(902, "FL-29", "인쇄", "컬러·양면 인쇄", "세 쪽(1-3)을 컬러, 긴 쪽 넘김 양면으로 인쇄", "가상 프린터가 A4 세 쪽을 받고 '인쇄 끝' 이 나옴") { t in
            try await t.open("pages.hwpx"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); f.set("pages", "1-3"); t.equal(f.string("range"), "some", "범위가 저절로 바뀜"); f.set("sides", "long"); f.set("color", true); try await t.printNow(f, "3쪽 만들고 보내기", 15000); t.check(t.status.contains("3쪽"), "쪽 수")
        }
        item(903, "FL-29", "인쇄", "흑백 프린터·2부·지금 쪽", "흑백 프린터에 지금 쪽만 2부", "그 쪽만 두 부로 나감") { t in
            try await t.open("body.hwpx"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Mono"); t.check(!t.rows(f).contains("컬러"), "흑백 프린터에는 컬러 줄이 없음"); f.set("range", "now"); f.set("copies", 2); try await t.printNow(f, "지금 쪽 2부", 10000); t.check(t.status.contains("1쪽 × 2부"), t.status)
        }
        item(904, "FL-29", "인쇄", "PDF 만 받는 프린터·맞추기", "PDF 프린터에 표 문서를 인쇄 영역에 맞춰", "PDF 로 바꿔 보내고 끝남") { t in
            try await t.open("table.hwpx"); let f = try await t.openPrint(); try await t.printer(f, "TVDev PDF"); f.set("range", "all"); f.set("fit", true); try await t.printNow(f, "PDF 로 보내기", 10000)
        }
        item(905, "FL-29", "인쇄", "조판 부호는 찍지 않기", "문단 기호를 켠 채 인쇄", "종이에는 기호가 없고, 끝난 뒤 화면에는 다시 보임") { t in
            try await t.open("body.hwpx"); let plain = t.picture(); t.viewer?.runAction("VW-01"); await t.sleep(300); await t.settle(); let marked = t.picture(); t.check(marked != plain, "화면에 기호"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); try await t.printNow(f, "인쇄", 10000); await t.sleep(400); await t.settle(); t.check(t.viewer?.fx.showCodes == true && t.picture() == marked, "화면은 그대로"); t.viewer?.runAction("VW-01"); await t.settle()
        }
        item(906, "FL-29", "인쇄", "잘못 넣은 값·취소", "쪽 범위 99, 이어 큰 문서를 인쇄하다가 취소", "까닭을 알려 주고 인쇄하지 않음. 취소하면 멈춤") { t in
            try await t.open("big.hwp"); var f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); f.set("pages", "0-9999"); await t.tap(HIDKey.returnKey, .control); try await t.waitStatus("1-3, 5", 10); f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); await t.tap(HIDKey.returnKey, .control); try await t.waitStatus("만드는 중 3/", 30); let from = Date(); await t.key("p", .control); let g = try await t.waitSheet("인쇄 중"); try await t.press(g, "인쇄 취소"); try await t.waitStatus("취소했습니다", 10); t.measured("취소", Int(Date().timeIntervalSince(from) * 1000), 5000); t.check(PrintCenter.current == nil, "도는 인쇄 없음"); t.equal((try? FileManager.default.contentsOfDirectory(atPath: DocumentSaver.cachesSubdirectory("Print").path))?.count, 0, "임시 파일")
        }
        item(907, "FL-29", "인쇄", "큰 문서 20쪽·곱게", "178쪽 문서의 1-20쪽을 600dpi 로", "메모리가 쌓이지 않고 끝남") { t in
            try await t.open("big.hwp"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); f.set("pages", "1-20"); f.set("high", true); try await t.printNow(f, "20쪽 만들고 보내기", 90000)
        }
        item(908, "FL-29 FL-08", "인쇄", "내보내기 단축키 옮김", "Ctrl+Shift+P", "내보내기 메뉴가 나옴(Ctrl+P 는 인쇄)") { t in
            try await t.open("body.hwpx"); await t.key("p", [.control, .shift]); try await t.waitAlert("내보내기"); t.check(true, "내보내기 메뉴"); t.shot("908-menu"); await t.key(HIDKey.escape)
        }
        item(909, "FL-29", "인쇄", "가로 문서", "용지를 가로로 바꾼 뒤 인쇄", "가로 쪽이 돌려져 A4 에 꽉 차게 나감") { t in
            try await t.open("body.hwpx"); try await t.put(1); let p = try await t.open(form: "PG-01", "용지·여백"); p.set("landscape", true); try await t.apply(p, "가로로 바꾸기"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Color"); try await t.printNow(f, "가로 쪽 인쇄", 10000)
        }
        item(910, "FL-29", "인쇄", "암호화 연결(ipps)·주소로 추가", "스스로 서명한 인증서를 쓰는 주소를 방식 없이 넣고 인쇄", "암호화로 연결되어 끝까지 인쇄됨") { t in
            try await t.open("body.hwpx"); let f = try await t.openPrint(); try await t.press(f, "주소로 추가"); try await t.answer("프린터 주소", ["localhost:8641"]); try await t.wait("준비됨", 15) { f.sections[0].rows.contains { $0.title == "✓ localhost:8641" && $0.detail == "준비됨" } }; t.check(FeatureStore.printerName != "localhost:8641", "아직 저장 안 됨"); try await t.printNow(f, "암호화해 보내기", 10000)
        }
        item(911, "FL-29", "인쇄", "프린터가 찍는 중 취소", "보낸 뒤 Ctrl+P 로 취소", "프린터의 작업이 취소되고 그렇게 알림") { t in
            try await t.open("body.hwpx"); let f = try await t.openPrint(); try await t.printer(f, "TVDev Mono"); await t.tap(HIDKey.returnKey, .control); try await t.wait("보냄", 20) { PrintCenter.status.hasPrefix("프린터에 보냈") || PrintCenter.status.hasPrefix("인쇄 중") }; let from = Date(); await t.key("p", .control); let g = try await t.waitSheet("인쇄 중"); try await t.press(g, "인쇄 취소"); try await t.wait("끝", 20) { PrintCenter.current == nil }; t.measured("취소", Int(Date().timeIntervalSince(from) * 1000), 8000); t.check(t.status.contains("취소했습니다"), t.status)
        }
        item(912, "FL-29", "인쇄", "없는 주소", "프린터가 없는 주소를 넣고 인쇄", "까닭이 줄에 나오고 인쇄하지 않음. 앱은 멈추지 않음") { t in
            try await t.open("body.hwpx"); let f = try await t.openPrint(); let from = Date(); try await t.press(f, "주소로 추가"); try await t.answer("프린터 주소", ["localhost:9"]); try await t.wait("까닭", 20) { f.sections[0].rows.contains { $0.title == "✓ localhost:9" && !["", "확인하는 중…"].contains($0.detail) } }; t.measured("없는 주소 알리기", Int(Date().timeIntervalSince(from) * 1000), 10000); t.note(f.sections[0].rows.first { $0.title == "✓ localhost:9" }?.detail ?? ""); t.shot("912-bad"); await t.tap(HIDKey.returnKey, .control); try await t.waitStatus("인쇄하지 않았습니다", 10); t.check(PrintCenter.current == nil, "도는 인쇄 없음")
        }
        item(913, "AP-05 FL-02", "첫 화면", "새 첫 화면·아래로 끝까지", "문서를 하나 연 뒤 첫 화면에서 ↓ 를 끝까지, 다시 ↑ 를 끝까지", "'새 문서'부터 '캐시 비우기'까지 한 줄도 건너뛰지 않고, 고른 줄은 늘 화면 안에 보임") { t in
            for n in ["body.hwpx", "table.hwpx", "pages.hwpx", "field.hwpx", "calc.hwpx", "flow.hwpx"] { try await t.open(n) }; await t.goHome(); await t.sleep(400)
            let v = FocusDriver.shared.topController!.view!, w = v.window!
            @MainActor func rows(_ x: UIView) -> [HomeRow] { x.subviews.flatMap { ($0 as? HomeRow).map { [$0] } ?? rows($0) } }
            let all = rows(v), names = all.map(\.title)
            t.check(names.first == "새 문서" && names.last == "캐시 비우기" && names.contains("flow.hwpx"), "줄 \(names.count)개: \(names.joined(separator: ", "))")
            t.check(t.root?.isNavigationBarHidden == true, "제목 줄 숨김")
            for _ in 0..<30 where FocusDriver.shared.focusedView !== all[0] { await t.tap(HIDKey.up); await t.sleep(60) }
            await t.sleep(400); t.shot("913-top")
            var seen = [String](), out = [String](), worst = 0
            for i in all.indices {
                if i > 0 { let from = Date(); await t.tap(HIDKey.down); _ = await t.maybe(1) { FocusDriver.shared.focusedView === all[i] }; worst = max(worst, Int(Date().timeIntervalSince(from) * 1000)); await t.sleep(350) }
                guard let r = FocusDriver.shared.focusedView as? HomeRow else { continue }
                seen.append(r.title)
                if !w.bounds.insetBy(dx: 0, dy: 20).contains(r.convert(r.bounds, to: w)) { out.append(r.title) }
            }
            t.equal(seen, names, "↓ 로 지나간 줄"); t.check(out.isEmpty, "화면 밖 줄 \(out)"); t.measured("한 줄 이동(가장 느린 것)", worst, 200); t.shot("913-bottom")
            for i in all.indices.reversed().dropFirst() { await t.tap(HIDKey.up); await t.sleep(60); if FocusDriver.shared.focusedView !== all[i] { out.append("↑ \(all[i].title)") } }
            t.check(out.isEmpty, "↑ 로 끝까지")
        }
        item(914, "FL-16", "첫 화면", "첫 화면에서 새 문서", "'새 문서'에서 Enter, 글을 치고 저장한 뒤 나오기", "빈 문서가 열리고 바로 쓸 수 있음. 나오면 최근 문서 맨 위에 있고 포커스는 '새 문서'") { t in
            await t.goHome(); let from = Date(); try await t.menu("새 문서"); try await t.waitDoc(); t.measured("새 문서 열기", Int(Date().timeIntervalSince(from) * 1000), 5000)
            t.check(t.status.contains("새 문서") && t.status.contains("쪽 1/1"), t.status); try await t.put(0); await t.type("abc"); t.equal(try await t.para(0), "abc", "쓴 글"); t.shot("914-new"); _ = try await t.save(); await t.goHome(); await t.sleep(500)
            t.equal((FocusDriver.shared.focusedView as? HomeRow)?.title, "새 문서", "돌아온 자리"); t.check(RecentDocuments.list(1).first?.url.lastPathComponent.hasPrefix("새 문서") == true, "최근 문서 맨 위"); t.shot("914-home")
        }
        item(915, "FL-02", "첫 화면", "최근 문서 열기", "첫 화면의 최근 문서 줄에서 Enter", "그 문서가 바로 열림") { t in
            try await t.open("table.hwpx"); await t.goHome(); try await t.menu("table.hwpx"); try await t.waitDoc(); t.check(t.status.contains("table.hwpx"), t.status)
        }
    }
}
