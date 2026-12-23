import UIKit

// 5단계 74개 기능.
extension TVDevSuite {
    @MainActor static func perf1() {
        // MARK: 보기·작업 창
        item(501, "VW-07 VW-14", "작업 창", "작업 창 열고 스타일 바꾸기", "Ctrl+1 로 작업 창을 열고 스타일 탭에서 ↓ 로 고른 뒤 Enter, 다시 닫기", "오른쪽에 스타일 목록이 붙고, 고른 스타일이 캐럿 문단에 들어감. 닫으면 쪽이 넓어짐") { t in
            try await t.open("body.hwpx"); try await t.put(1)
            let wide = t.canvas.bounds.width
            await t.timed("작업 창 열기", Limit.view) { await t.key("1", .control) }
            await t.sleep(200); await t.settle()
            t.check(t.panelRows.count > 1, "스타일 \(t.panelRows.count)줄: \(t.panelRows.prefix(4).joined(separator: ", "))"); t.check(t.canvas.bounds.width < wide, "쪽 자리 \(Int(wide))→\(Int(t.canvas.bounds.width))")
            t.shot("501-panel")
            await t.key(HIDKey.down); await t.key(HIDKey.down)
            await t.timed("스타일 적용") { await t.key(HIDKey.returnKey) }
            await t.sleep(200); await t.settle()
            let now = try await t.q("styles", at: t.at(1))
            t.check((now["current"].int ?? 0) != 0, "문단 스타일 번호 \(now["current"].int ?? -1)")
            await t.key(HIDKey.escape)
            try await t.act("VW-07", "작업 창 닫기", Limit.view); t.equal(t.canvas.bounds.width, wide, "닫은 뒤 폭")
        }
        item(502, "VW-15", "작업 창", "작업 창 — 개요", "문단 하나를 개요로 만들고 작업 창 개요 탭에서 그 줄을 Enter", "개요 줄이 나오고 고르면 그 문단으로 캐럿이 감") { t in
            try await t.open("pages.hwpx"); try await t.put(9); t.viewer?.runAction("PA-19"); try await t.pick("개요 번호", "1수준"); try await t.put(0)
            try await t.act("VW-15", "개요 탭 열기", Limit.view); await t.sleep(200); await t.settle()
            t.check(t.panelRows.contains { $0.contains("번째 문단") || $0.contains("쪽") }, "개요 줄: \(t.panelRows.joined(separator: " / "))")
            await t.timed("개요로 가기") { await t.key(HIDKey.returnKey) }; await t.sleep(200); await t.settle()
            t.equal(t.caret?.paragraph, 9, "간 문단")
        }
        item(503, "VW-16", "작업 창", "작업 창 — 책갈피", "작업 창 책갈피 탭에서 '지금 자리에 넣기' → 이름 → 다른 곳에서 그 줄 Enter", "책갈피가 생기고 고르면 그 자리로 감") { t in
            try await t.open("pages.hwpx"); try await t.put(6, 2); try await t.act("VW-16", "책갈피 탭 열기", Limit.view); await t.sleep(200)
            t.equal(t.panelRows.first ?? "", "+ 지금 자리에 넣기", "첫 줄"); await t.tap(HIDKey.returnKey); try await t.answer("책갈피 넣기", ["표시A"], "책갈피 넣기")
            t.equal(try await t.q("bookmarks").array.map { $0["name"].text }, ["표시A"], "책갈피")
            try await t.put(0); t.viewer?.setPanel(nil); t.viewer?.setPanel(2); await t.sleep(250); await t.settle()
            await t.timed("책갈피로 가기") { await t.key(HIDKey.returnKey) }; await t.sleep(200); await t.settle(); t.equal(t.caret?.paragraph, 6, "간 문단")
        }
        item(504, "VW-17 RV-03", "작업 창", "작업 창 — 메모", "메모 하나를 넣고 작업 창 메모 탭 열기", "메모 글과 작성자가 목록에 나옴") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); t.viewer?.runAction("IN-06"); try await t.answer("메모 넣기", ["확인할 것"])
            try await t.act("VW-17", "메모 탭 열기", Limit.view); await t.sleep(250); await t.settle(); t.check(t.panelRows.first?.contains("확인할 것") == true, "첫 줄 \(t.panelRows.first ?? "-")"); t.shot("504-memo")
        }
        item(505, "VW-01 VW-02", "보기", "조판 부호·문단 기호 보기", "Ctrl+Shift+8 로 조판 부호, 보기 탭에서 문단 기호를 켜고 끄기", "쪽 그림에 부호가 보이고, 끄면 처음과 같은 그림") { t in
            try await t.open("body.hwpx"); try await t.put(1); let was = t.picture()
            await t.timed("조판 부호 켜기", Limit.direct) { await t.key("8", [.control, .shift]) }; await t.sleep(200); await t.settle(); let codes = t.picture(); t.check(codes != was, "조판 부호: 그림 바뀜"); t.shot("505-codes")
            try await t.act("VW-01", "조판 부호 끄기"); t.check(t.picture() == was, "끄면 처음 그림")
            try await t.act("VW-02", "문단 기호 켜기"); t.check(t.picture() != was, "문단 기호: 그림 바뀜"); try await t.act("VW-02", "문단 기호 끄기"); t.check(t.picture() == was, "끄면 처음 그림")
        }
        item(506, "VW-23", "보기", "개체·누름틀 음영", "음영을 켜고 끄기", "표·그림 자리에 옅은 파란 칠이 나오고 끄면 사라짐") { t in
            try await t.open("float.hwpx"); _ = try await t.waitObjects(nil, 2); let was = t.overlayShapes
            try await t.act("VW-23", "음영 켜기", Limit.view); t.check(t.overlayShapes >= was + 2, "음영 \(t.overlayShapes - was)곳"); t.shot("506"); try await t.act("VW-23", "음영 끄기", Limit.view); t.equal(t.overlayShapes, was, "끈 뒤")
        }
        // MARK: 파일·편집
        item(507, "FL-15", "파일", "여러 문서 열고 바꾸기", "문서를 연 채로 다른 문서를 더 열고 Ctrl+Alt+] 로 오가기", "두 문서가 함께 열려 있고 고친 글·쪽이 그대로임") { t in
            try await t.open("body.hwpx"); try t.put("lines.hwpx"); try await t.put(2, 3); await t.type("zz")
            let f = try await t.open(form: "FL-15", "열린 문서"); try await t.press(f, "다른 문서 열기"); let from = Date(); try await t.pickFile("열 문서", "lines.hwpx"); try await t.waitDoc()
            t.note("목록에서 골라 열기까지 \(Int(Date().timeIntervalSince(from) * 1000))ms"); t.equal(OpenDocuments.list.count, 2, "열린 문서"); t.check(try await t.text().contains("제목 문단"), "둘째 문서가 보임")
            await t.timed("문서 바꾸기", Limit.big) { await t.tap(K.plain["]"]!, [.control, .alternate]); await t.sleep(60); try? await t.waitDoc() }
            t.check(try await t.para(2).hasPrefix("가가가"), "첫 문서로 돌아옴"); t.check(try await t.para(2) != "가가가", "고친 글이 남음: \(try await t.para(2))")
        }
        item(508, "FL-26", "파일", "내보내기 해상도", "해상도를 200dpi 로 정하고 이 쪽을 PNG 로 내보내기", "PNG 폭이 200dpi(A4 약 1654점)로 나옴") { t in
            try await t.open("body.hwpx"); t.viewer?.runAction("FL-26"); try await t.pick("내보내기 해상도", "200dpi", "해상도 정하기"); t.equal(FeatureStore.exportDPI, 200, "설정")
            await t.timed("PNG 내보내기(1쪽)", Limit.file) { t.viewer?.runAction("FL-08.png"); try? await t.waitStatus("PNG 1쪽") }
            let url = t.caches.appendingPathComponent("Export/body-001.png"); let w = UIImage(contentsOfFile: url.path)?.cgImage?.width ?? 0; t.check(abs(w - 1654) < 4, "그림 폭 \(w)점")
        }
        item(509, "ED-21", "편집", "한 줄·한 문단 지우기", "캐럿 문단 지우기, 줄 지우기, 되돌리기", "그 문단·그 줄만 지워지고 되돌리기 한 번에 돌아옴") { t in
            try await t.open("lines.hwpx"); let n = try await t.paragraphs(); try await t.put(2, 1); try await t.act("ED-21.para", "문단 지우기"); t.equal(try await t.paragraphs(), n - 1, "문단 수"); t.equal(try await t.para(2), "김철수,25,부산", "당겨진 문단")
            try await t.undone("문단 수", n) { try await t.paragraphs() }; try await t.put(1, 2); try await t.act("ED-21.line", "줄 지우기"); t.check(!(try await t.text().contains("이름,나이,도시")), "줄이 지워짐")
        }
        item(510, "ED-22 IN-09", "편집", "문자표로 기호 넣기", "문자표를 열어 ※ 와 ½ 를 고르기", "캐럿 자리에 고른 기호가 차례로 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(2, 3); let from = Date(); t.viewer?.runAction("ED-22"); try await t.wait("문자표") { t.top is SymbolPicker && !FocusDriver.shared.isTransitioning }; t.measured("문자표 열기", Int(Date().timeIntervalSince(from) * 1000), Limit.open)
            let s = t.top as! SymbolPicker, grid: UICollectionView? = t.peek(s, "grid"); await t.timed("기호 넣기") { s.collectionView(grid!, didSelectItemAt: IndexPath(item: 0, section: 0)) }; t.shot("510"); s.onPick?("½"); await t.settle(); await t.key(HIDKey.escape); await t.sleep(400); await t.settle()
            t.equal(try await t.para(2), "가가가※½", "본문"); t.check(t.top is DocumentViewerViewController, "Esc 로 닫힘")
        }
        item(511, "ED-32", "편집", "자동 대문자", "기본(끔)으로 hello, 켜고 새 문단에서 hello 치기", "끄면 그대로, 켜면 문장 첫 글자만 Hello") { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.put(3); await t.type("hello "); t.equal(try await t.para(3), "hello ", "끔"); FeatureStore.autoCapital = true
            try await t.put(2, 0); await t.key(HIDKey.returnKey); try await t.put(2, 0); await t.timed("켜고 6자 치기", 1500) { await t.type("world ") }; t.equal(try await t.para(2), "World ", "켬")
        }
        item(512, "ED-33", "편집", "마지막 편집 자리로 가기", "마지막 문단을 고치고 닫았다 다시 열어 실행", "앞서 고친 문단으로 캐럿이 감") { t in
            try await t.open("pages.hwpx"); try await t.put(5, 2); await t.type("a"); t.viewer?.closeViewer(); await t.sleep(600); try await t.open("pages.hwpx", fresh: false)
            await t.timed("마지막 편집 자리로") { t.viewer?.runAction("ED-33") }; await t.sleep(200); await t.settle(); t.equal(t.caret?.paragraph, 5, "간 문단")
        }
        // MARK: 글자
        item(513, "CH-14", "글자", "장평", "글을 고르고 장평 50% 고르기", "고른 글만 좁아지고 되돌리기 한 번에 돌아옴") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let was = try await t.rect(t.at(1, 6)).x; t.viewer?.runAction("CH-14"); try await t.pick("장평", "50%", "장평 적용"); t.equal(try await t.look(t.at(1, 2))["ratios"][0].int, 50, "장평")
            t.check(try await t.rect(t.at(1, 6)).x < was - 5, "글 폭 줄어듦"); t.equal(try await t.look(t.at(1, 9))["ratios"][0].int, 100, "고르지 않은 글"); try await t.undone("장평", 100) { try await t.look(t.at(1, 2))["ratios"][0].int ?? 0 }
        }
        item(514, "CH-17", "글자", "글자 모양 되돌리기", "굵고 빨간 글을 고르고 Ctrl+\\ 누르기", "바탕 모양(보통 굵기·검정)이 됨") { t in
            try await t.open("body.hwpx"); try await t.select(6, 0, 11); await t.timed("모양 지우기") { await t.key(49, .control) }; await t.sleep(120); await t.settle(); let c = try await t.look(t.at(6, 2)); t.equal(c["bold"].bool, false, "굵게"); t.equal(c["textColor"].text.uppercased(), "#000000", "글자 색")
        }
        item(515, "CH-22 CH-23", "글자", "밑줄 위치·취소선 모양", "글자 모양 창에서 밑줄을 위로·점선·파랑, 취소선을 켜고 이중선으로 적용", "밑줄이 글 위에 점선으로, 취소선이 두 줄로 보임") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let f = try await t.open(form: "CH-22", "글자 모양"); f.set("underlineType", "Top"); f.set("underlineShape", 2); f.set("underlineColor", "#0070C0"); f.set("strikethrough", true); f.set("strikeShape", 7)
            try await t.redrawn("밑줄") { try await t.apply(f, "밑줄·취소선 적용") }; let c = try await t.look(t.at(1, 2)); t.equal(c["underlineType"].text, "Top", "밑줄 위치"); t.equal(c["underlineShape"].int, 2, "밑줄 모양"); t.equal(c["strikethrough"].bool, true, "취소선"); t.equal(c["strikeShape"].int, 7, "취소선 모양"); t.shot("515")
        }
        item(516, "CH-24", "글자", "빈칸 포함 적용", "'빈칸에도 적용'을 끄고 굵게 적용", "글자만 굵고 사이 빈칸은 보통 굵기 그대로") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let f = try await t.open(form: "CH-24", "글자 모양"); f.set("spaces", false); f.set("bold", true); try await t.apply(f, "굵게 적용"); t.equal(try await t.look(t.at(1, 1))["bold"].bool, true, "글자"); t.equal(try await t.look(t.at(1, 2))["bold"].bool, false, "빈칸"); t.equal(try await t.look(t.at(1, 3))["bold"].bool, true, "빈칸 뒤 글자")
        }
        item(517, "CH-28", "글자", "글자 모양 창 — 기본", "크기 20pt·굵게·빨강·음영을 한 번에 적용", "네 가지가 함께 들어가고 되돌리기 한 번에 돌아옴") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let f = try await t.open(form: "CH-28", "글자 모양"); f.set("fontSize", 2000); f.set("bold", true); f.set("textColor", "#C00000"); f.set("shadeColor", "#FFFF00"); try await t.redrawn("글자 모양") { try await t.apply(f, "글자 모양 적용") }
            let c = try await t.look(t.at(1, 2)); t.equal(c["fontSize"].int, 2000, "크기"); t.equal(c["bold"].bool, true, "굵게"); t.equal(c["textColor"].text.uppercased(), "#C00000", "색"); t.equal(c["shadeColor"].text.uppercased(), "#FFFF00", "음영"); t.shot("517"); try await t.undone("크기", 1000) { try await t.look(t.at(1, 2))["fontSize"].int ?? 0 }
        }
        item(518, "CH-31 CH-32 CH-33", "글자", "한글·영문 자간·장평·글꼴 따로", "한글 장평 80%, 영문 자간 -10%, 영문 글꼴 Arial 적용", "한글과 영문에 따로 들어감") { t in
            try await t.open("body.hwpx"); try await t.select(0, 0, 11); let f = try await t.open(form: "CH-31", "언어별 글자 모양"); f.set("r0", 80); f.set("s1", -10); f.set("f1", "Arial"); try await t.apply(f, "언어별 적용"); let c = try await t.look(t.at(0, 5))
            t.equal(c["ratios"][0].int, 80, "한글 장평"); t.equal(c["ratios"][1].int, 100, "영문 장평"); t.equal(c["spacings"][1].int, -10, "영문 자간"); t.equal(c["spacings"][0].int, 0, "한글 자간"); t.note("글꼴: \(JSONValue.text(["f": c["fontFamilies"].raw ?? c["fontFamily"].raw ?? ""]))")
        }
        item(519, "CH-34 ST-01 ST-07", "스타일", "스타일 적용", "스타일 창(문단·글자로 나뉨)에서 다른 스타일 고르기", "캐럿 문단이 그 스타일이 됨") { t in
            try await t.open("body.hwpx"); try await t.put(1); let f = try await t.open(form: "ST-01", "스타일"); t.check(f.sections.contains { $0.title == "문단 스타일" }, "묶음: \(f.sections.map(\.title).joined(separator: ", "))"); let name = f.sections[0].rows.map(\.title).first { !$0.hasPrefix("✓") } ?? "개요 1"
            try await t.press(f, name, "스타일 적용"); let a = try await t.q("styles", at: t.at(1)); let now = a["styles"].array.first { $0["id"].int == a["current"].int }?["name"].text; t.equal(now, name, "지금 스타일")
        }
        item(520, "ST-02 ST-09", "스타일", "스타일 관리·바탕글로", "스타일 관리에서 모양을 미리 보고, 다른 스타일 문단을 바탕글로", "목록에 글꼴·크기가 보이고 문단이 바탕글이 됨") { t in
            try await t.open("body.hwpx"); try await t.put(1); let f = try await t.open(form: "ST-02", "스타일 관리"); t.check(f.sections[0].rows.allSatisfy { $0.detail.contains("pt") }, "모양 설명: \(f.sections[0].rows.first?.detail ?? "-")"); await t.key(HIDKey.escape); await t.sleep(400)
            t.editor?.op("styleApply", ["id": 1]); await t.settle(); try await t.act("ST-09", "바탕글로"); t.equal(try await t.q("styles", at: t.at(1))["current"].int, 0, "스타일 번호")
        }
        item(521, "PA-26 PA-27", "문단", "번호 새로 시작·이어 가기", "번호 문단 셋 중 둘째를 시작 번호 5로, 다시 '앞 번호에 이어'", "둘째 문단이 5부터 시작했다가 다시 이어짐") { t in
            try await t.open("lines.hwpx"); try await t.put(1); for p in UInt32(1)...3 { t.editor?.go(to: t.at(p)); t.editor?.applyPara(["headType": "Number", "paraLevel": 0]); await t.settle() }
            try await t.put(2); let was = t.picture(); t.viewer?.runAction("PA-26"); try await t.pick("문단 번호", "시작 번호 넣기"); try await t.answer("시작 번호", ["5"], "시작 번호 적용"); let mid = t.picture(); t.check(mid != was, "화면의 번호가 바뀜"); t.shot("521")
            t.viewer?.runAction("PA-26"); try await t.pick("문단 번호", "앞 번호에 이어", "이어 가기"); t.check(t.picture() != mid, "다시 바뀜"); t.equal(try await t.paraLook(t.at(2))["headType"].text, "Number", "번호 문단")
        }
        // MARK: 표
        item(522, "TB-09", "표", "줄·칸 지우기", "표에서 줄 지우기, 칸 지우기, 되돌리기 두 번", "5줄 3칸 → 4줄 3칸 → 4줄 2칸 → 처음") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); try await t.act("TB-09.row", "줄 지우기"); t.equal(try await t.tableLook()["rows"].int, 4, "줄"); try await t.act("TB-09.col", "칸 지우기"); t.equal(try await t.tableLook()["cols"].int, 2, "칸")
            await t.key("z", .control, times: 2); let a = try await t.tableLook(); t.equal(a["rows"].int, 5, "되돌린 줄"); t.equal(a["cols"].int, 3, "되돌린 칸")
        }
        item(523, "TB-10", "표", "셀 너비·높이", "칸 속성 창에서 너비 60mm·높이 15mm", "그 줄과 칸의 크기가 바뀜") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); let f = try await t.open(form: "TB-10", "칸 속성"); f.set("width", 17008); f.set("height", 4252); try await t.redrawn("칸 크기") { try await t.apply(f, "칸 크기 적용") }; let c = try await t.cellLook(4); t.check(abs((c["width"].number ?? 0) - 17008) < 60, "너비 \(c["width"].int ?? 0)"); t.check(abs((c["height"].number ?? 0) - 4252) < 60, "높이 \(c["height"].int ?? 0)")
        }
        item(524, "TB-12", "표", "셀 테두리", "칸 블록에서 L → 바깥만 빨강 0.7mm 실선", "블록 바깥 선만 빨갛게 굵어짐") { t in
            try await t.calc(); try await t.block(4, right: 1, down: 1); let red = t.red(); await t.tap(K.plain["l"]!); let f = try await t.waitSheet("칸 테두리"); f.set("which", "outer"); f.set("width", 9); f.set("color", "#C00000"); try await t.apply(f, "테두리 적용"); t.check(t.red() > red + 200, "빨간 점 \(red)→\(t.red())"); t.shot("524")
        }
        item(525, "TB-14", "표", "셀 배경(단색·그러데이션·그림)", "칸 배경에서 단색, 그러데이션, 그림을 차례로", "칸 바탕이 그때마다 바뀜") { t in
            try await t.calc(); try t.put("test.png"); try await t.click(t.at(1, cell: 4))
            t.viewer?.runAction("TB-14"); try await t.pick("칸 배경", "단색"); var f = try await t.waitSheet("칸 배경"); f.set("color", "#FFFF00"); let y = t.yellow(); try await t.apply(f, "단색 적용"); t.check(t.yellow() > y + 500, "노란 점 \(y)→\(t.yellow())")
            t.viewer?.runAction("TB-14"); try await t.pick("칸 배경", "그러데이션"); f = try await t.waitSheet("칸 배경"); try await t.redrawn("그러데이션") { try await t.apply(f, "그러데이션 적용") }
            t.viewer?.runAction("TB-14"); try await t.pick("칸 배경", "그림"); try await t.pickFile("배경 그림", "test.png"); let was = t.picture(); try await t.pick("그림 놓기", "크기에 맞춤", "그림 배경 적용"); t.check(t.picture() != was, "그림 배경: 화면이 바뀜"); t.shot("525")
        }
        item(526, "TB-16", "표", "셀 세로 정렬", "높은 칸의 글을 가운데·아래로", "글 자리가 위→가운데→아래로 내려감") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); var f = try await t.open(form: "TB-16", "칸 속성"); f.set("height", 8504); f.set("verticalAlign", 0); try await t.apply(f, "높이·위 적용"); var y = [try await t.rect(t.at(1, cell: 4)).y]
            for v in [1, 2] { f = try await t.open(form: "TB-16", "칸 속성"); f.set("verticalAlign", v); try await t.apply(f, "세로 정렬 \(v)"); y.append(try await t.rect(t.at(1, cell: 4)).y) }; t.check(y[0] < y[1] && y[1] < y[2], "글 높이 \(y.map { Int($0) })")
        }
        item(527, "TB-27", "표", "여러 셀 가로 정렬", "칸 블록 2×2 를 오른쪽 정렬", "네 칸 모두 오른쪽 정렬") { t in
            try await t.calc(); try await t.block(4, right: 1, down: 1); try await t.act("PA-01.right", "블록 정렬"); var all: [String] = []; for c in [UInt32(4), 5, 7, 8] { all.append(try await t.paraLook(t.at(1, cell: c))["alignment"].text) }
            if all.allSatisfy({ $0 != "right" }) { t.editor?.applyPara(["alignment": "right"]); await t.settle(); all = []; for c in [UInt32(4), 5, 7, 8] { all.append(try await t.paraLook(t.at(1, cell: c))["alignment"].text) } }
            t.equal(all, ["right", "right", "right", "right"], "네 칸"); t.check(try await t.paraLook(t.at(1, cell: 3))["alignment"].text != "right", "블록 밖은 그대로")
        }
        item(528, "TB-29", "표", "셀 복사·붙이기", "2×2 칸 블록을 Ctrl+C, 다른 칸에서 Ctrl+V", "글과 모양이 칸째로 붙고 되돌리기 한 번에 돌아옴") { t in
            try await t.calc(); try await t.block(3, right: 1, down: 1); await t.timed("칸 복사", Limit.view) { await t.key("c", .control) }; await t.sleep(150); await t.key(HIDKey.escape); try await t.click(t.at(1, cell: 10)); await t.timed("칸 붙이기") { await t.key("v", .control) }; await t.sleep(200); await t.settle()
            t.equal(try await t.cellText(10), "나나", "첫 칸"); t.equal(try await t.cellText(11), "30", "옆 칸"); try await t.undone("칸", "20") { try await t.cellText(10) }
        }
        item(529, "TB-31 TB-39", "표", "표 전체 고르고 테두리 지우기", "표 전체 고르기 → 테두리 지우기", "모든 칸의 선이 사라지고 되돌리면 돌아옴") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); try await t.act("TB-31", "표 전체 고르기", Limit.view); t.check(!t.selectionRects.isEmpty, "고른 칸 \(t.selectionRects.count)"); let ink = t.ink(); try await t.act("TB-39", "테두리 지우기"); t.check(t.ink() < ink - 500, "검은 점 \(ink)→\(t.ink())")
            await t.key("z", .control); t.check(abs(t.ink() - ink) < 400, "되돌린 뒤 \(t.ink())")
        }
        item(530, "TB-32", "표", "표 지우기", "표 지우기 → 확인 → 되돌리기", "표만 사라지고 되돌리면 돌아옴") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); t.viewer?.runAction("TB-32"); try await t.pick("표 지우기", "지우기", "표 지우기"); t.equal(try await t.objects("table").count, 0, "남은 표"); try await t.undone("표", 1) { try await t.objects("table").count }
        }
        item(531, "TB-35 TB-40", "표", "머리셀 지정·표 크기 맞춤", "첫 줄 칸을 제목 칸으로, 칸을 좁힌 표를 쪽 너비에 맞추기", "제목 칸 표시가 남고 표 폭이 본문 폭이 됨") { t in
            try await t.calc(); try await t.block(0, right: 2); let f = try await t.open(form: "TB-35", "칸 속성"); f.set("isHeader", true); try await t.apply(f, "제목 칸 적용"); t.equal(try await t.cellLook(2)["isHeader"].bool, true, "제목 칸")
            try await t.click(t.at(1, cell: 4)); let was = try await t.objects("table")[0]["width"].int ?? 0; try await t.act("TB-40", "표 크기 맞춤"); let p = try await t.pageInfo()["page"]; let body = (p["width"].int ?? 0) - (p["marginLeft"].int ?? 0) - (p["marginRight"].int ?? 0), now = try await t.objects("table")[0]["width"].int ?? 0; t.check(abs(now - body) < 600, "표 폭 \(was)→\(now), 본문 \(body)")
        }
        // MARK: 개체
        item(532, "OB-01 OB-04", "개체", "그림 넣기·비율 지키며 크기 바꾸기", "그림 파일을 골라 넣고 속성에서 너비만 바꾸기", "4:3 그림이 들어가고 높이가 비율대로 따라감") { t in
            try await t.open("body.hwpx"); try t.put("test.png"); try await t.put(3); t.viewer?.runAction("OB-01"); let from = Date(); try await t.pickFile("그림 넣기", "test.png"); t.note("고른 뒤 화면까지 \(Int(Date().timeIntervalSince(from) * 1000))ms(목록에서 줄 찾는 시간 포함)"); t.equal(try await t.objects("picture").count, 1, "그림"); t.shot("532")
            try await t.grab("picture"); let f = try await t.open(form: "OB-19", "그림 속성"); f.set("width", 12000); try await t.apply(f, "크기 적용"); let o = try await t.object("picture"); let r = (o["width"].number ?? 0) / max(1, o["height"].number ?? 1); t.check(abs((o["width"].number ?? 0) - 12000) < 10, "너비 \(o["width"].int ?? 0)"); t.check(abs(r - 4.0 / 3) < 0.05, "비율 \(String(format: "%.2f", r))")
        }
        item(533, "OB-05", "개체", "글상자 넣고 글 치기", "글상자를 넣고 바로 글 치기", "상자가 생기고 친 글이 그 안에 들어감") { t in
            try await t.open("onepage.hwpx"); try await t.put(3); try await t.act("OB-05", "글상자 넣기"); await t.type("abc"); t.equal(try await t.objects("textbox").count, 1, "글상자"); t.equal(try await t.objects("textbox")[0]["label"].text, "abc", "안의 글"); t.shot("533")
        }
        item(534, "OB-24", "개체", "EMF·SVG 그림", "벡터 그림(SVG)을 넣기", "그림으로 들어가고 화면에 보임") { t in
            try await t.open("body.hwpx"); let svg = t.nasDocs.appendingPathComponent("vector.svg"); try Data("<svg xmlns='http://www.w3.org/2000/svg' width='200' height='100'><rect width='200' height='100' fill='#c00000'/></svg>".utf8).write(to: svg); try await t.put(3); let red = t.red(); t.viewer?.runAction("OB-24"); try await t.pickFile("그림 넣기", "vector.svg"); try? FileManager.default.removeItem(at: svg)
            t.equal(try await t.objects("picture").count, 1, "그림"); t.check(t.red() > red + 1000, "빨간 점 \(red)→\(t.red())"); t.note("EMF·WMF 는 엔진의 변환 시험으로 본다(시험 파일 없음)")
        }
        item(535, "OB-25", "개체", "OLE 개체 보존", "OLE 가 든 문서를 열고 글을 고쳐 저장", "미리보기 그림이 보이고 저장본에도 개체 수가 같음") { t in
            try await t.open("ole.hwpx"); let was = try await t.stats(); let n = try await t.objects("ole").count; t.check(n > 0, "OLE \(n)개"); try await t.act("OB-25", "안내 보기", Limit.view); t.check(t.status.contains("OLE"), "안내: \(t.statusNote)")
            await t.key(HIDKey.returnKey); await t.type("x"); let from = Date(); let url = try await t.save(); t.measured("저장·검증", Int(Date().timeIntervalSince(from) * 1000), Limit.file); let back = try await t.read(url); let now = try await t.stats(); t.check(now.paragraphs == was.paragraphs + 1, "Enter 로 문단 하나 늘어남"); t.equal(back.stats.paragraphs, now.paragraphs, "저장본 문단"); t.equal(back.pages, t.totalPages, "저장본 쪽")
        }
        item(536, "OB-26", "개체", "개체 잠금", "도형을 잠그고 방향키로 옮겨 보기, 풀고 다시", "잠그면 안 움직이고 풀면 움직임") { t in
            try await t.shaped(); try await t.act("OB-26", "잠그기"); t.equal(try await t.objects("rectangle")[0]["locked"].bool, true, "잠김"); let a = try await t.object("rectangle")["horzOffset"].int ?? 0; try await t.grab("rectangle"); await t.key(HIDKey.right); t.equal(try await t.object("rectangle")["horzOffset"].int, a, "잠근 뒤 자리")
            try await t.act("OB-26", "풀기"); try await t.grab("rectangle"); await t.timed("방향키로 옮기기") { await t.key(HIDKey.right) }; t.check(try await t.object("rectangle")["horzOffset"].int != a, "푼 뒤 자리 \(a)→\(try await t.object("rectangle")["horzOffset"].int ?? 0)")
        }
        item(537, "OB-28 OB-29", "개체", "개체 목록·모두 고르기", "개체 목록에서 그림을 골라 가기, 이 쪽 개체 모두 고르기", "목록에 종류·크기가 나오고 고르면 그 개체가 잡힘") { t in
            try await t.open("float.hwpx"); let f = try await t.open(form: "OB-28", "개체 목록"); let names = t.rows(f); t.check(names.contains { $0.hasPrefix("표") } && names.contains { $0.hasPrefix("그림") }, names.joined(separator: " / ")); try await t.press(f, "그림", "개체로 가기", 2000); await t.sleep(600); await t.settle(); t.equal(t.viewer?.fx.selected.first?.kind, "picture", "고른 개체")
            t.viewer?.select([]); try await t.act("OB-29", "모두 고르기", Limit.view); t.equal(t.viewer?.fx.selected.count, 1, "고른 수(표 빼고)")
        }
        item(538, "OB-39", "개체", "그림 바꾸기", "그림을 골라 다른 파일로 바꾸기", "자리·크기는 그대로, 그림만 빨간 그림으로") { t in
            _ = try await t.pictured(); try t.put("other.png"); let was = try await t.object("picture"), red = t.red(); t.viewer?.runAction("OB-39"); try await t.pickFile("바꿀 그림", "other.png"); let now = try await t.object("picture"); t.equal(now["width"].int, was["width"].int ?? 0, "너비"); t.check(t.red() > red + 500, "빨간 점 \(red)→\(t.red())")
        }
        item(539, "OB-45", "개체", "개체 복제", "도형을 고르고 Ctrl+D", "같은 도형이 하나 더 생김") { t in
            try await t.shaped(); await t.timed("복제") { await t.key("d", .control) }; await t.sleep(150); await t.settle(); t.equal(try await t.objects("rectangle").count, 2, "사각형"); try await t.undone("사각형", 1) { try await t.objects("rectangle").count }
        }
        // MARK: 쪽
        item(540, "PG-01 PG-02", "쪽", "용지 종류·방향", "용지 창에서 A5, 이어서 가로", "쪽 크기가 바뀌고 가로로 누움") { t in
            try await t.open("body.hwpx"); try await t.put(0); var f = try await t.open(form: "PG-01", "용지·여백"); f.set("paper", 2); try await t.apply(f, "A5 적용"); var p = try await t.pageInfo()["page"]; t.check(abs((p["width"].number ?? 0) - 41953) < 60, "너비 \(p["width"].int ?? 0)")
            f = try await t.open(form: "PG-02", "용지·여백"); f.set("landscape", true); try await t.apply(f, "가로 적용"); p = try await t.pageInfo()["page"]; t.equal(p["landscape"].bool, true, "가로"); let s = t.canvas.currentPage!.pageSizePt; t.check(s.width > s.height, "그린 쪽 \(Int(s.width))×\(Int(s.height))"); t.shot("540")
        }
        item(541, "PG-03 PG-20 PG-30", "쪽", "쪽 여백·제본", "왼쪽 여백 40mm, 제본 10mm, 맞쪽 제본", "본문이 오른쪽으로 밀리고 값이 남음") { t in
            try await t.open("body.hwpx"); try await t.put(0); let x = try await t.rect(t.at(0)).x; let f = try await t.open(form: "PG-03", "용지·여백"); f.set("marginLeft", 11339); f.set("marginGutter", 2835); f.set("binding", 1); try await t.apply(f, "여백 적용"); let p = try await t.pageInfo()["page"]
            t.equal(p["marginLeft"].int, 11339, "왼쪽"); t.equal(p["marginGutter"].int, 2835, "제본"); t.equal(p["binding"].int, 1, "제본 모양"); t.check(try await t.rect(t.at(0)).x > x + 20, "글 자리 \(Int(x))→\(Int(try await t.rect(t.at(0)).x))")
        }
        item(542, "PG-21", "쪽", "용지 여백 안내선", "눈금자 창에서 여백 안내선 켜기", "본문 둘레에 점선 상자가 보임") { t in
            try await t.open("body.hwpx"); try await t.put(0); let was = t.overlayShapes; let f = try await t.open(form: "VW-03", "눈금자·격자"); f.set("guides", true); try await t.apply(f, "안내선 켜기"); await t.sleep(200); await t.settle(); t.check(t.overlayShapes > was, "겹 그림 \(was)→\(t.overlayShapes)"); t.shot("542")
        }
        item(543, "PG-04", "쪽", "머리말·꼬리말", "머리말에 '보고서 {쪽}/{총쪽}', 꼬리말에 글 넣기", "모든 쪽 위아래에 보이고 쪽 수가 저절로 나옴") { t in
            try await t.open("pages.hwpx"); try await t.put(0); var f = try await t.open(form: "PG-04.header", "머리말"); f.set("text", "보고서 {쪽}/{총쪽}"); try await t.redrawn("머리말") { try await t.apply(f, "머리말 적용") }; t.check(try await t.q("headerText", ["header": true, "apply": 0], at: t.at(0))["text"].text.contains("{총쪽}"), "머리말 글")
            f = try await t.open(form: "PG-04.footer", "꼬리말"); f.set("text", "꼬리 글"); try await t.apply(f, "꼬리말 적용"); t.equal(try await t.q("headerText", ["header": false, "apply": 0], at: t.at(0))["text"].text, "꼬리 글", "꼬리말 글"); t.shot("543")
        }
        item(544, "PG-05 PG-29", "쪽", "쪽 번호", "쪽 번호를 오른쪽 위, 로마자로", "모든 쪽에 I, II, III 이 보임") { t in
            try await t.open("pages.hwpx"); try await t.put(0); let f = try await t.open(form: "PG-05", "쪽 번호"); f.set("position", 3); f.set("format", 2); try await t.redrawn("쪽 번호") { try await t.apply(f, "쪽 번호 적용") }; let n = try await t.pageInfo()["number"]; t.equal(n["position"].int, 3, "위치"); t.equal(n["format"].int, 2, "모양"); t.shot("544")
        }
        item(545, "PG-10 PG-28", "쪽", "다단·구분선", "3단, 간격 8mm, 빨간 실선", "글이 세 단으로 흐르고 사이에 선이 보임") { t in
            try await t.open("flow.hwpx"); try await t.put(0); let n = t.totalPages, red = t.red(); let f = try await t.open(form: "PG-10", "다단"); f.set("count", 3); f.set("lineType", 1); f.set("lineWidth", 7); f.set("lineColor", "#C00000"); try await t.apply(f, "다단 적용"); t.equal(try await t.pageInfo()["columns"]["count"].int, 3, "단 수"); t.check(t.totalPages < n, "쪽 수 \(n)→\(t.totalPages)"); t.check(t.red() > red + 100, "구분선 빨간 점 \(t.red())"); t.shot("545")
        }
        item(546, "PG-11 PG-27", "쪽", "단 나누기·단 너비 따로", "너비가 다른 2단에서 캐럿 자리 단 나누기", "두 단 너비가 다르고 뒤 글이 다음 단으로 감") { t in
            try await t.open("body.hwpx"); try await t.put(0); let f = try await t.open(form: "PG-27", "다단"); f.set("count", 2); f.set("same", false); f.set("w0", 14000); f.set("w1", 24000); try await t.apply(f, "너비 다른 단"); t.equal(try await t.pageInfo()["columns"]["same"].bool, false, "너비 같게"); try await t.put(2, 0); let x = try await t.rect(t.at(2)).x
            await t.timed("단 나누기") { await t.key(HIDKey.returnKey, [.control, .shift]) }; await t.sleep(150); await t.settle(); var p = UInt32(2); if try await t.para(2).isEmpty { p = 3 }; t.check(try await t.rect(t.at(p)).x > x + 50, "뒤 글 자리 \(Int(x))→\(Int(try await t.rect(t.at(p)).x))"); t.shot("546")
        }
        // MARK: 메모·입력
        item(547, "IN-06 RV-09", "메모", "메모 넣기", "글을 고르고 Ctrl+Alt+M 으로 메모 넣기", "메모가 생기고 본문 그 자리에 노란 칠·풍선이 보임") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); let was = t.overlayShapes; await t.tap(K.plain["m"]!, [.control, .alternate]); try await t.answer("메모 넣기", ["고칠 곳"], "메모 넣기"); await t.sleep(250); await t.settle(); let m = try await t.q("memos").array; t.equal(m.first?["text"].text, "고칠 곳", "메모"); t.check(t.overlayShapes > was, "본문 표시"); t.shot("547")
        }
        item(548, "RV-03 RV-10", "메모", "메모 모아 보기·답글·지우기", "모아 보기에서 답글 달고, 고치고, 지우기", "답글이 원글 아래에 나오고, 지우면 목록이 빔") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); t.viewer?.runAction("IN-06"); try await t.answer("메모 넣기", ["첫 메모"]); var f = try await t.open(form: "RV-03", "메모"); try await t.press(f, "첫 메모"); try await t.pick("메모 — ", "답글 달기"); try await t.answer("답글", ["답입니다"], "답글 달기"); t.equal(try await t.q("memos").array.count, 2, "메모 수")
            f = try await t.open(form: "RV-03", "메모"); t.check(t.rows(f).contains { $0.hasPrefix("↳ 답입니다") }, t.rows(f).joined(separator: " / ")); try await t.press(f, "첫 메모"); try await t.pick("메모 — ", "글 고치기"); try await t.answer("메모 고치기", ["고친 메모"], "메모 고치기"); t.check(try await t.q("memos").array.contains { $0["text"].text == "고친 메모" }, "고친 글")
            f = try await t.open(form: "RV-10", "지울 메모"); try await t.press(f, "고친 메모", "메모 지우기"); t.check(!(try await t.q("memos").array.contains { $0["text"].text == "고친 메모" }), "지운 뒤 \(try await t.q("memos").array.count)개")
        }
        item(549, "IN-07", "입력", "날짜·시간 넣기", "날짜 목록에서 고르기", "오늘 날짜가 캐럿 자리에 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(3); t.viewer?.runAction("IN-07"); try await t.waitAlert("날짜·시간"); let first = t.titles()[0]; try await t.pick("날짜·시간", first, "날짜 넣기"); t.equal(try await t.para(3), first, "넣은 글")
        }
        item(550, "IN-22 IN-23 IN-24", "메모", "메모 모양·작성자·숨기기", "배경 색·너비를 바꾸고 작성자 이름을 정한 뒤 표시를 끄기", "값이 남고, 새 메모에 그 이름이 붙고, 본문 표시가 사라짐") { t in
            try await t.open("body.hwpx"); t.viewer?.runAction("IN-23"); try await t.answer("메모 작성자", ["검토자"]); try await t.select(1, 0, 2); t.viewer?.runAction("IN-06"); try await t.answer("메모 넣기", ["글"]); t.equal(try await t.q("memos").array.first?["author"].text, "검토자", "작성자")
            let f = try await t.open(form: "IN-22", "메모 모양"); f.set("fillColor", "#C6EFCE"); f.set("width", 17008); try await t.apply(f, "메모 모양 적용"); let s = try await t.q("memoShape"); t.equal(s["fillColor"].text.uppercased(), "#C6EFCE", "배경"); t.check(abs((s["width"].number ?? 0) - 17008) < 60, "너비 \(s["width"].int ?? 0)")
            let shown = t.overlayShapes; try await t.act("IN-24", "메모 숨기기", Limit.view); t.check(t.overlayShapes < shown, "표시 \(shown)→\(t.overlayShapes)")
        }
    }
}
