import UIKit

// 6단계 80개 기능.
extension TVDevSuite {
    @MainActor static func perf2() {
        // MARK: 파일
        item(601, "FL-03b FL-04b", "파일", "hwp 바이너리로 저장", "hwpx 문서를 고친 뒤 hwp 로 저장", "다시 열어 문단·글자 수를 맞춰 본 hwp 파일이 생김") { t in
            try await t.open("body.hwpx"); try await t.put(2, 0); await t.type("abc"); await t.timed("hwp 저장·검증", Limit.file) { t.viewer?.runAction("FL-03b"); try? await t.waitStatus("저장됨") }; t.note(t.statusNote); let url = t.saved("body (편집).hwp"); let back = try await t.read(url); t.check(back.text.contains("abc가가가"), "저장본 글"); t.equal(back.pages, t.totalPages, "쪽 수")
        }
        item(602, "FL-04b", "파일", "HML 저장", "hwpx 문서에서 HML 로 저장", "엔진이 HML 로 연 문서만 HML 로 쓸 수 있어, 까닭을 알리고 쓰지 않음") { t in
            try await t.open("body.hwpx"); try await t.act("FL-04b", "HML 저장", Limit.view); t.check(t.status.contains("HML 로 연 문서만"), "안내: \(t.statusNote)"); t.check(!FileManager.default.fileExists(atPath: t.saved("body (편집).hml").path), "빈 파일을 남기지 않음")
        }
        item(603, "FL-06", "파일", "문서 암호 걸기·풀기", "암호를 걸어 저장하고, 암호 없이·있게 열어 보기", "암호 없이는 안 열리고 맞는 암호로 같은 글이 열림") { t in
            try await t.open("body.hwpx"); t.viewer?.runAction("FL-06"); try await t.pick("문서 암호", "암호를 걸어 저장"); let from = Date(); try await t.answer("암호 걸기", ["abc12345", "abc12345"]); try await t.waitStatus("저장됨"); t.measured("암호 저장·검증(창 닫힘 포함)", Int(Date().timeIntervalSince(from) * 1000), Limit.file)
            let data = try Data(contentsOf: t.saved("body (편집).hwpx")); let plain = try? await TVDriver.engine { try RhwpSession(data: data).close() }; t.check(plain == nil, "암호 없이 열리지 않음")
            let text = try await TVDriver.engine { () throws -> String in let s = try RhwpSession(data: data, password: "abc12345"); defer { s.close() }; return try s.request(.hwp4PlainText, as: String.self) }; t.check(text.contains("마지막 문단"), "암호로 연 글")
            t.viewer?.runAction("FL-06"); try await t.pick("문서 암호", "암호 없이 저장"); await t.sleep(300); try await t.waitStatus("저장됨"); t.check(try await t.read(t.saved("body (편집).hwpx")).text.contains("마지막 문단"), "암호를 푼 저장본")
        }
        item(604, "FL-07", "파일", "txt 가져오기", "UTF-8 글을 새 문서로, 옛 한글(CP949) 글을 캐럿 자리에", "줄마다 문단이 되고 한글이 깨지지 않음") { t in
            try await t.open("body.hwpx"); try t.put("import.txt", "import949.txt"); try await t.put(3); t.viewer?.runAction("FL-07"); try await t.pickFile("가져올 글 파일", "import949.txt"); try await t.pick("글 가져오기", "지금 캐럿 자리에", "캐럿 자리에 넣기"); t.check(try await t.text().contains("옛 한글 글"), "CP949 글")
            t.viewer?.runAction("FL-07"); try await t.pickFile("가져올 글 파일", "import.txt"); let from = Date(); try await t.pick("글 가져오기", "새 문서로"); try await t.waitDoc(); await t.sleep(300); try await t.waitDoc(); t.measured("새 문서로 열기", Int(Date().timeIntervalSince(from) * 1000), Limit.file); t.equal(try await t.para(1), "둘째 줄 Hello", "둘째 문단"); t.equal(OpenDocuments.list.count, 2, "열린 문서")
        }
        // MARK: 편집
        item(605, "ED-15", "편집", "정규식 찾기·바꾸기", "[0-9]+ 로 찾기, 이어 [가-힣]+동 이 아닌 (\\d+)-(\\d+) 를 $2-$1 로 바꾸기", "찾은 곳을 차례로 가고, 묶음까지 바꾸고, 되돌리기 한 번") { t in
            try await t.open("lines.hwpx"); try await t.put(0); t.viewer?.runAction("ED-15"); try await t.answer("정규식 찾기", ["[0-9]+", ""], ok: "찾기", "정규식 찾기"); let n = t.viewer?.fx.searchHits.count ?? 0; t.equal(n, 11, "찾은 곳"); t.equal(try await t.selected(), "30", "첫 곳"); await t.timed("다음 찾기(F4)", Limit.view) { await t.key(HIDKey.f4) }; t.equal(try await t.selected(), "25", "둘째 곳")
            let was = try await t.para(6); t.viewer?.runAction("ED-15"); try await t.answer("정규식 찾기", ["(\\d+)-(\\d+)-(\\d+)", "$3-$1"], ok: "찾기"); try await t.pick("모두 바꾸기", "바꾸기", "정규식 바꾸기"); t.equal(try await t.para(6), "전화 5678-010 과 4444-02", "바꾼 글"); try await t.undone("글", was) { try await t.para(6) }
        }
        item(606, "ED-16", "편집", "서식 찾아 바꾸기", "굵은 글을 찾아 기울임으로", "굵은 글만 바뀜") { t in
            try await t.open("body.hwpx"); try await t.put(0); let f = try await t.open(form: "ED-16", "서식 찾아 바꾸기"); f.set("f_bold", true); f.set("r_italic", true); try await t.apply(f, "서식 바꾸기"); t.equal(try await t.look(t.at(6, 2))["italic"].bool, true, "굵은 글"); t.equal(try await t.look(t.at(0, 2))["italic"].bool, false, "다른 글"); t.note(t.statusNote)
        }
        item(607, "ED-17", "편집", "조판 부호 찾기", "쪽 나누기를 골라 찾기", "쪽 나눔이 있는 곳으로 차례로 감") { t in
            try await t.open("pages.hwpx"); try await t.put(0); t.viewer?.runAction("ED-17"); try await t.pick("조판 부호 찾기", "쪽 나누기", "부호 찾기"); await t.sleep(150); await t.settle(); t.equal(t.viewer?.fx.searchHits.count, 7, "찾은 곳"); t.equal(t.caret?.paragraph, 4, "첫 곳")
        }
        item(608, "ED-24", "편집", "글자 겹침", "1 을 원 안에 겹치기", "동그라미 안 1 이 본문에 보임") { t in
            try await t.open("body.hwpx"); try await t.put(3); let f = try await t.open(form: "ED-24", "글자 겹치기"); f.set("text", "1"); try await t.redrawn("글자 겹침") { try await t.apply(f, "글자 겹침 적용") }; t.shot("608")
        }
        item(609, "ED-25", "편집", "상용구", "글을 상용구로 등록하고, 이름을 친 뒤 실행", "이름이 등록한 글로 바뀜") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let f = try await t.open(form: "ED-25", "상용구"); try await t.press(f, "고른 글을 상용구로 등록"); try await t.answer("상용구 등록", ["fr", "사과 바나나"]); try await t.put(3); try await t.korean(false); await t.type("fr"); try await t.act("ED-25", "상용구 넣기"); t.equal(try await t.para(3), "사과 바나나", "바뀐 글")
        }
        item(610, "ED-26", "편집", "덧말", "본말 漢字 에 덧말 한자", "글자 위에 작은 덧말이 보임") { t in
            try await t.open("body.hwpx"); try await t.put(3); let f = try await t.open(form: "ED-26", "덧말 넣기"); f.set("mainText", "漢字"); f.set("rubyText", "한자"); try await t.redrawn("덧말") { try await t.apply(f, "덧말 적용") }; t.shot("610")
        }
        // MARK: 글자
        item(611, "CH-07 CH-08 CH-09", "글자", "외곽선·그림자·양각", "글을 고르고 외곽선, 그림자, 양각을 차례로", "그때마다 글 모양이 바뀜") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); try await t.redrawn("외곽선") { try await t.act("CH-07", "외곽선") }; t.check((try await t.look(t.at(1, 2))["outlineType"].int ?? 0) > 0, "외곽선 값"); try await t.act("CH-07", "외곽선 끄기"); try await t.redrawn("그림자") { try await t.act("CH-08", "그림자") }; t.check((try await t.look(t.at(1, 2))["shadowType"].int ?? 0) > 0, "그림자 값")
            t.viewer?.runAction("CH-09"); try await t.pick("양각·음각", "양각", "양각"); t.equal(try await t.look(t.at(1, 2))["emboss"].bool, true, "양각"); t.shot("611")
        }
        item(612, "CH-15 CH-16", "글자", "글자 위치·강조점", "올림 20%, 강조점 ●", "글이 위로 올라가고 글자마다 점이 보임") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); t.viewer?.runAction("CH-15"); let was = t.picture(); try await t.pick("글자 위치", "올림 20%", "글자 위치"); t.check(t.picture() != was, "올림: 화면이 바뀜"); t.equal(abs(try await t.look(t.at(1, 1))["charOffsets"][0].int ?? 0), 20, "위치"); let mid = t.picture(); t.viewer?.runAction("CH-16"); try await t.pick("강조점", "● 검은 점", "강조점"); t.check(t.picture() != mid, "강조점: 화면이 바뀜"); t.equal(try await t.look(t.at(1, 1))["emphasisDot"].int, 1, "강조점"); t.shot("612")
        }
        item(613, "CH-18", "글자", "대문자·소문자", "ABC abc 를 고르고 대소문자 서로 바꾸기", "abc ABC 가 되고 되돌리기 한 번") { t in
            try await t.open("body.hwpx"); try await t.select(0, 4, 7); t.viewer?.runAction("CH-18"); try await t.pick("대문자·소문자", "대소문자 서로 바꾸기", "대소문자"); t.equal(try await t.para(0), "가나다 abc ABC 123", "바뀐 글"); try await t.undone("글", "가나다 ABC abc 123") { try await t.para(0) }
        }
        item(614, "CH-20 CH-21", "글자", "글자 테두리·배경", "네 변 실선과 노란 배경 적용", "글 둘레에 상자와 노란 바탕") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let y = t.yellow(); let f = try await t.open(form: "CH-20", "글자 모양"); for s in ["Left", "Right", "Top", "Bottom"] { f.set("border\(s).type", 1); f.set("border\(s).width", 6); f.set("border\(s).color", "#C00000") }; f.set("fillType", "solid"); f.set("fillColor", "#FFFF00"); let r = t.red(); try await t.apply(f, "글자 테두리·배경"); t.check(t.yellow() > y + 200, "노란 점 \(y)→\(t.yellow())"); t.check(t.red() > r + 50, "빨간 점 \(r)→\(t.red())"); t.shot("614")
        }
        // MARK: 문단
        item(615, "PA-02", "문단", "배분·나눔 정렬", "짧은 문단을 배분 정렬", "글자가 줄 끝까지 고르게 벌어짐") { t in
            try await t.open("body.hwpx"); try await t.put(2); t.viewer?.runAction("PA-02"); let x = try await t.rect(t.at(2, 2)).x; try await t.pick("정렬", "배분 정렬", "배분 정렬"); t.equal(try await t.paraLook(t.at(2))["alignment"].text, "distribute", "정렬"); t.check(try await t.rect(t.at(2, 2)).x > x + 100, "셋째 글자 자리 \(Int(x))→\(Int(try await t.rect(t.at(2, 2)).x))")
        }
        item(616, "PA-07", "문단", "탭 설정", "탭을 추가해 50mm·채움 점선으로 정하고 Tab 누르기", "Tab 뒤 글이 50mm 자리에서 시작") { t in
            try await t.open("body.hwpx"); try await t.put(2, 0); var f = try await t.open(form: "PA-07", "탭 설정"); try await t.press(f, "탭 추가"); f = try await t.waitSheet("탭 설정"); f.set("p0", 28346); f.set("f0", 3); try await t.apply(f, "탭 적용"); t.equal(try await t.paraLook(t.at(2))["tabStops"].array.first?["position"].int, 28346, "탭 자리"); let x = try await t.rect(t.at(2)).x; await t.key(HIDKey.tab); let now = try await t.rect(t.at(2, 1)).x; t.check(abs((now - x) - 189) < 6, "글이 \(Int(now - x)) 옮겨짐(50mm = 189)"); t.shot("616")
        }
        item(617, "PA-08 PA-09", "문단", "문단 테두리·배경", "네 변 실선과 하늘색 배경", "문단 둘레 상자와 바탕색") { t in
            try await t.open("body.hwpx"); try await t.put(1); let f = try await t.open(form: "PA-08", "문단 모양"); for s in ["Left", "Right", "Top", "Bottom"] { f.set("border\(s).type", 1); f.set("border\(s).width", 6); f.set("border\(s).color", "#C00000") }; f.set("fillType", "solid"); f.set("fillColor", "#FFFF00"); let r = t.red(), y = t.yellow(); try await t.apply(f, "문단 테두리·배경"); t.check(t.red() > r + 300, "빨간 점 \(r)→\(t.red())"); t.check(t.yellow() > y + 2000, "노란 점 \(y)→\(t.yellow())"); t.shot("617")
        }
        item(618, "PA-10 PA-11 PA-12", "문단", "외톨이 줄·문단 보호·다음 문단과 함께", "세 가지를 차례로 켜기", "값이 켜지고 상태줄에 알림") { t in
            try await t.open("body.hwpx"); try await t.put(4); let was = try await t.paraLook(t.at(4)); for (id, key) in [("PA-10", "widowOrphan"), ("PA-11", "keepLines"), ("PA-12", "keepWithNext")] { try await t.act(id, key); t.equal(try await t.paraLook(t.at(4))[key].bool, !was[key].bool, key) }
        }
        item(619, "PA-13 PA-14 PA-15", "문단", "줄 나눔 기준·금칙", "한글 줄 나눔을 글자로, 영어를 글자로", "긴 문단의 줄 끝이 달라짐. 금칙(문장 부호)은 엔진이 늘 지킴") { t in
            try await t.open("body.hwpx"); try await t.put(4); let was = t.picture(); let f = try await t.open(form: "PA-13", "문단 모양"); let now = Int(f.number("koreanBreakUnit")); f.set("koreanBreakUnit", 1 - now); f.set("englishBreakUnit", 2); try await t.apply(f, "줄 나눔 적용"); let p = try await t.paraLook(t.at(4)); t.equal(p["koreanBreakUnit"].int, 1 - now, "한글"); t.equal(p["englishBreakUnit"].int, 2, "영어"); t.note(t.picture() != was ? "줄 끝이 바뀜" : "이 글은 줄 끝이 같음")
        }
        item(620, "PA-16", "문단", "문단 앞 쪽 나눔", "가운데 문단에서 켜고 되돌리기", "그 문단이 새 쪽에서 시작") { t in
            try await t.open("body.hwpx"); try await t.put(5); let n = t.totalPages; try await t.act("PA-16", "문단 앞 쪽 나눔"); t.equal(t.totalPages, n + 1, "쪽 수"); t.equal(try await t.rect(t.at(5)).page, 2, "그 문단의 쪽"); try await t.undone("쪽 수", n) { t.totalPages }
        }
        item(621, "PA-19 PA-20", "문단", "개요 번호·수준 바꾸기", "개요 1수준 → 수준 내리기 → 올리기", "번호 모양이 수준마다 바뀜") { t in
            try await t.open("body.hwpx"); try await t.put(1); t.viewer?.runAction("PA-19"); try await t.pick("개요 번호", "1수준", "개요 번호"); t.equal(try await t.paraLook(t.at(1))["headType"].text, "Outline", "개요"); let a = t.picture(); try await t.act("PA-20.down", "수준 내리기"); t.equal(try await t.paraLook(t.at(1))["paraLevel"].int, 1, "수준"); t.check(t.picture() != a, "번호 모양 바뀜"); try await t.act("PA-20.up", "수준 올리기"); t.equal(try await t.paraLook(t.at(1))["paraLevel"].int, 0, "수준"); t.shot("621")
        }
        // MARK: 스타일
        item(622, "ST-03 ST-06", "스타일", "새 스타일 만들기", "빨간 굵은 문단에 캐럿을 두고 새 스타일, 다른 문단에 적용", "같은 모양이 다른 문단에 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(6, 2); let f = try await t.open(form: "ST-03", "새 스타일"); f.set("name", "강조틀"); try await t.apply(f, "스타일 만들기"); try await t.put(1); let g = try await t.open(form: "ST-01", "스타일"); try await t.press(g, "강조틀", "새 스타일 적용"); let c = try await t.look(t.at(1, 1)); t.equal(c["bold"].bool, true, "굵게"); t.equal(c["textColor"].text.uppercased(), "#FF0000", "색")
        }
        item(623, "ST-04 ST-05", "스타일", "스타일 고치기·지우기", "만든 스타일의 크기를 20pt 로 고치고, 지우기", "그 스타일을 쓰는 문단이 함께 바뀌고, 지우면 바탕글이 됨") { t in
            try await t.open("body.hwpx"); try await t.put(1); t.editor?.op("styleCreate", ["name": "강조틀", "type": 0]); await t.settle(); let id = try await t.q("styles", at: t.at(1))["styles"].array.first { $0["name"].text == "강조틀" }?["id"].int ?? -1; t.editor?.op("styleApply", ["id": id]); await t.settle()
            var f = try await t.open(form: "ST-04", "스타일 관리"); try await t.press(f, f.sections[0].rows.map(\.title).first { $0.contains("강조틀") } ?? "강조틀"); f = try await t.waitSheet("강조틀"); try await t.press(f, "모양 고치기"); f = try await t.waitSheet("스타일 — 강조틀"); f.set("c_fontSize", 2000); try await t.apply(f, "스타일 고치기"); t.equal(try await t.look(t.at(1, 1))["fontSize"].int, 2000, "문단 크기")
            f = try await t.open(form: "ST-05", "스타일 관리"); try await t.press(f, f.sections[0].rows.map(\.title).first { $0.contains("강조틀") } ?? "강조틀"); f = try await t.waitSheet("강조틀"); try await t.press(f, "지우기"); try await t.pick("스타일 지우기", "지우기", "스타일 지우기"); t.equal(try await t.q("styles", at: t.at(1))["current"].int, 0, "문단 스타일")
        }
        // MARK: 표
        item(624, "TB-11", "표", "줄 높이·칸 너비 같게", "한 칸을 넓힌 뒤 칸 너비 같게, 줄 높이 같게", "모든 칸의 크기가 같아짐") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); t.editor?.op("cellResize", ["dw": 4000, "dh": 2000]); await t.settle(); try await t.block(0, right: 2, down: 4); try await t.act("TB-11.w", "칸 너비 같게"); try await t.act("TB-11.h", "줄 높이 같게"); var w: Set<Int> = [], h: Set<Int> = []; for c in [UInt32(0), 1, 2, 4, 7] { let x = try await t.cellLook(c); w.insert((x["width"].int ?? 0) / 20); h.insert((x["height"].int ?? 0) / 20) }; t.equal(w.count, 1, "너비 가짓수"); t.equal(h.count, 1, "높이 가짓수")
        }
        item(625, "TB-13 TB-15", "표", "대각선·셀 여백", "빈칸에 ／ 대각선, 안 여백 왼쪽 10mm", "빈칸에 빗금이 보이고 글이 안쪽으로 들어감") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 13)); var f = try await t.open(form: "TB-13", "칸 대각선"); let ink = t.ink(); try await t.apply(f, "대각선 적용"); t.check(t.ink() > ink + 50, "검은 점 \(ink)→\(t.ink())"); t.shot("625"); try await t.click(t.at(1, cell: 4)); let x = try await t.rect(t.at(1, cell: 4)).x; f = try await t.open(form: "TB-15", "칸 속성"); f.set("paddingLeft", 2835); try await t.apply(f, "셀 여백 적용"); t.check(try await t.rect(t.at(1, cell: 4)).x > x + 20, "글 자리 \(Int(x))→\(Int(try await t.rect(t.at(1, cell: 4)).x))")
        }
        item(626, "TB-17", "표", "표 나누기·붙이기", "셋째 줄에서 표 나누고 다시 붙이기", "표가 둘이 되었다가 하나로, 글은 그대로") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 6)); try await t.act("TB-17.split", "표 나누기"); t.equal(try await t.objects("table").count, 2, "표 수"); try await t.findTable(in: 1); try await t.click(t.at(1, cell: 0)); try await t.act("TB-17.join", "표 붙이기"); t.equal(try await t.objects("table").count, 1, "표 수"); t.equal(try await t.cellText(9), "다다", "넷째 줄 첫 칸")
        }
        item(627, "TB-18 TB-19 TB-25", "표", "제목 줄 되풀이·쪽 나눔·배치", "표 속성에서 되풀이 켬, 칸 나눔, 글자처럼 취급 끔·어울림", "세 값이 모두 남음") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 0)); let f = try await t.open(form: "TB-18", "표 속성"); f.set("repeatHeader", true); f.set("pageBreak", 1); f.set("treatAsChar", false); f.set("textWrap", "Square"); try await t.apply(f, "표 속성 적용"); let p = try await t.tableLook()["table"]; t.equal(p["repeatHeader"].bool, true, "되풀이"); t.equal(p["pageBreak"].int, 1, "쪽 나눔"); t.equal(p["treatAsChar"].bool, false, "글자처럼"); t.equal(p["textWrap"].text, "Square", "어울림")
        }
        item(628, "TB-20", "표", "표 캡션", "위쪽에 '성적' 캡션", "표 위에 '표 1 성적' 이 보임") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 0)); let f = try await t.open(form: "TB-20", "캡션"); f.set("text", "성적"); try await t.redrawn("캡션") { try await t.apply(f, "캡션 적용") }; t.shot("628")
        }
        item(629, "TB-21 TB-22", "표", "블록 계산·계산식", "점수 칸 블록 합계, 합계 칸에 위 칸 모두 더하기, =B2*C2", "60 과 6000, 30000 이 들어감") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 13)); var f = try await t.open(form: "TB-22", "표 계산"); try await t.press(f, "위 칸 모두 더하기", "SUM(ABOVE)"); t.equal(try await t.cellText(13), "60", "점수 합"); try await t.click(t.at(1, cell: 14)); f = try await t.open(form: "TB-22", "표 계산"); try await t.press(f, "직접 쓰기"); try await t.answer("계산식", ["=B2*C2"], "직접 쓴 식"); t.equal(try await t.cellText(14), "30000", "곱")
            try await t.block(4, down: 2); f = try await t.open(form: "TB-21", "표 계산"); try await t.press(f, "평균", "블록 평균"); t.check(t.status.contains("20"), "상태줄: \(t.statusNote)")
        }
        item(630, "TB-23", "표", "자동 채우기", "'월' 이 든 칸부터 오른쪽·아래 블록을 A 로 채우기", "월·화·수 처럼 이어짐") { t in
            try await t.open("tableonly.hwpx"); try await t.findTable(in: 0); try await t.click(t.at(0, cell: 1)); t.editor?.insert("1월"); await t.settle(); t.viewer?.runAction("TB-04"); await t.settle(); await t.key(HIDKey.down, times: 4); await t.timed("자동 채우기") { await t.tap(K.plain["a"]!) }; await t.sleep(150); await t.settle(); var out: [String] = []; for c in [UInt32(3), 5, 7, 9] { out.append(try await t.text(at: t.at(0, cell: c))) }; t.equal(out, ["2월", "3월", "4월", "5월"], "채운 값")
        }
        item(631, "TB-24", "표", "표 마당", "파랑 제목·줄무늬 고르기", "제목 줄이 남색, 짝수 줄에 옅은 바탕") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 0)); let was = t.picture(); t.viewer?.runAction("TB-24"); try await t.pick("표 마당", "파랑 제목", "표 마당"); t.check(t.picture() != was, "화면이 바뀜"); t.equal(try await t.look(t.at(1, cell: 0))["textColor"].text.uppercased(), "#FFFFFF", "제목 글 색"); t.shot("631"); await t.timed("되돌리기") { await t.key("z", .control) }; t.check(t.picture() == was, "되돌리면 처음 그림")
        }
        // MARK: 개체
        item(632, "OB-02 OB-03", "개체", "그림 자르기·효과", "왼쪽 5mm 자르고 밝기 30·회색조", "그림이 바뀌고 값이 남음") { t in
            _ = try await t.pictured(); let f = try await t.open(form: "OB-02", "그림 속성"); f.set("cropLeft", 1417); f.set("brightness", 30); f.set("effect", "GrayScale"); try await t.redrawn("그림") { try await t.apply(f, "자르기·효과 적용") }; let p = try await t.object("picture"); t.equal(p["brightness"].int, 30, "밝기"); t.equal(p["effect"].text, "GrayScale", "효과"); t.check((p["cropLeft"].int ?? 0) > 0, "자르기 \(p["cropLeft"].int ?? 0)"); t.shot("632")
        }
        item(633, "OB-06", "개체", "사각형·타원·호", "셋을 차례로 넣기", "세 도형이 생김") { t in
            try await t.open("onepage.hwpx"); try await t.put(3); for (id, k) in [("OB-06.rect", "rectangle"), ("OB-06.ellipse", "ellipse"), ("OB-06.arc", "arc")] { try await t.act(id, PageObject.names[k]!); t.equal(try await t.objects(k).count, 1, PageObject.names[k]!) }; t.shot("633")
        }
        item(634, "OB-07", "개체", "직선·자유선 그리기", "직선 넣기, 자유 곡선은 마우스로 끌어 그리기", "끈 자리에 곡선이 생김") { t in
            try await t.open("onepage.hwpx"); try await t.put(3); try await t.act("OB-07.line", "직선"); t.equal(try await t.objects("line").count, 1, "직선"); try await t.put(3); t.viewer?.runAction("OB-07.curve"); await t.settle(); let a = try t.window(CGRect(x: 300, y: 200, width: 1, height: 1)), b = try t.window(CGRect(x: 600, y: 350, width: 1, height: 1)); await t.dragWindow(a, b, steps: 20); await t.timed("그리기 마침") { t.release() }; await t.sleep(200); await t.settle()
            let n = try await t.objects("curve").count + (try await t.objects("polygon").count); t.equal(n, 1, "자유선"); t.shot("634")
        }
        item(635, "OB-08", "개체", "도형 모음", "별 5 와 오른쪽 화살표 넣기", "고른 모양이 보임") { t in
            try await t.open("onepage.hwpx"); for s in ["별 5", "오른쪽 화살표"] { try await t.put(3); let f = try await t.open(form: "OB-08", "도형"); try await t.press(f, s, s) }; t.equal(try await t.objects("polygon").count, 2, "다각형"); t.note("도형 \(ShapePresets.all.count)종 + 기본 5종 + 연결선 6종(한컴의 187종 가운데 자주 쓰는 것)"); t.shot("635")
        }
        item(636, "OB-09 OB-10", "개체", "도형 채우기·선", "빨강 단색 채우기, 선 굵기 1mm 점선", "도형 안이 빨갛고 테두리가 굵은 점선") { t in
            try await t.shaped(); let red = t.red(); t.viewer?.runAction("OB-09"); try await t.pick("개체 채우기", "단색"); var f = try await t.waitSheet("개체 채우기"); f.set("color", "#C00000"); try await t.apply(f, "채우기 적용"); t.check(t.red() > red + 3000, "빨간 점 \(red)→\(t.red())"); try await t.grab("rectangle"); f = try await t.open(form: "OB-10", "사각형 속성"); f.set("borderWidth", 283); f.set("lineType", 3); f.set("borderColor", "#0070C0"); try await t.redrawn("선") { try await t.apply(f, "선 적용") }; t.equal(try await t.object("rectangle")["borderWidth"].int, 283, "굵기"); t.shot("636")
        }
        item(637, "OB-12", "개체", "회전·뒤집기", "그림을 오른쪽으로 90°, 좌우 뒤집기", "그림이 돌아가고 뒤집힘") { t in
            _ = try await t.pictured(); let was = t.picture(); t.viewer?.runAction("OB-12"); try await t.pick("회전·뒤집기", "오른쪽으로 90°", "회전"); t.equal(try await t.object("picture")["rotationAngle"].int, 90, "각도"); t.check(t.picture() != was, "화면이 바뀜"); try await t.grab("picture"); t.viewer?.runAction("OB-12"); try await t.pick("회전·뒤집기", "좌우 뒤집기", "뒤집기"); t.equal(try await t.object("picture")["horzFlip"].bool, true, "뒤집기"); t.shot("637")
        }
        item(638, "OB-13 OB-14", "개체", "배치·순서", "글 뒤로 배치, 맨 앞·맨 뒤로", "배치 값이 남고 겹친 순서가 바뀜") { t in
            try await t.shaped(); try await t.put(3); t.viewer?.runAction("OB-06.ellipse"); await t.settle(); try await t.grab("rectangle"); let f = try await t.open(form: "OB-13", "사각형 속성"); f.set("textWrap", "BehindText"); try await t.apply(f, "배치 적용"); t.equal(try await t.object("rectangle")["textWrap"].text, "BehindText", "배치")
            let z = { () -> [String: Int] in Dictionary((t.viewer?.fx.objects ?? []).map { ($0.kind, $0.zOrder) }, uniquingKeysWith: { a, _ in a }) }; try await t.grab("rectangle"); t.viewer?.runAction("OB-14"); try await t.pick("순서", "맨 앞으로", "맨 앞으로"); _ = try await t.waitObjects("rectangle"); var now = z(); t.check((now["rectangle"] ?? 0) > (now["ellipse"] ?? 0), "맨 앞: \(now)"); try await t.grab("rectangle"); t.viewer?.runAction("OB-14"); try await t.pick("순서", "맨 뒤로", "맨 뒤로"); _ = try await t.waitObjects("rectangle"); now = z(); t.check((now["rectangle"] ?? 0) < (now["ellipse"] ?? 0), "맨 뒤: \(now)")
        }
        item(639, "OB-15 OB-16", "개체", "묶기·풀기·맞춤", "두 도형을 왼쪽 맞춤, Ctrl+G 로 묶고 풀기", "왼쪽이 맞고, 하나로 묶였다가 풀림") { t in
            try await t.shaped(); try await t.put(3); t.editor?.op("shape", ["type": "ellipse", "width": 8000, "height": 8000, "x": 30000, "y": 30000], scope: .caret, quiet: true); await t.settle(); _ = try await t.waitObjects("ellipse"); let two = t.viewer!.fx.objects.filter { ["rectangle", "ellipse"].contains($0.kind) }; t.viewer?.select(two); t.viewer?.runAction("OB-16"); try await t.pick("맞춤", "왼쪽", "왼쪽 맞춤"); _ = try await t.waitObjects(nil, 2); let xs = t.viewer!.fx.objects.map(\.rect.minX); t.check(abs(xs[0] - xs[1]) < 2, "왼쪽 자리 \(xs.map { Int($0) })")
            t.viewer?.select(t.viewer!.fx.objects); await t.timed("묶기") { await t.key("g", .control) }; await t.sleep(150); await t.settle(); t.equal(try await t.objects("group").count, 1, "묶음"); try await t.grab("group"); await t.timed("풀기") { await t.key("g", [.control, .shift]) }; await t.sleep(150); await t.settle(); t.equal(try await t.objects("group").count, 0, "푼 뒤 묶음"); t.equal(try await t.objects("rectangle").count, 1, "사각형")
        }
        item(640, "OB-18", "개체", "개체 캡션", "그림에 '현장 사진' 캡션", "그림 아래 '그림 1 현장 사진'") { t in
            _ = try await t.pictured(); let f = try await t.open(form: "OB-18", "캡션"); f.set("text", "현장 사진"); try await t.redrawn("캡션") { try await t.apply(f, "캡션 적용") }; t.shot("640")
        }
        item(641, "EQ-02 EQ-05", "수식", "수식 넣기·미리보기", "근의 공식 스크립트를 넣기", "창 위에 바로 그려지고 본문에 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(3); let f = try await t.open(form: "EQ-02", "수식 넣기"); let from = Date(); f.set("script", "x = {-b +- sqrt{b^2 -4ac}} over {2a}"); await t.settle(); let v = f.headerView as? UIImageView; t.check(v?.image != nil, "미리보기 그림 \(Int(v?.image?.size.width ?? 0))×\(Int(v?.image?.size.height ?? 0))"); t.measured("미리보기", Int(Date().timeIntervalSince(from) * 1000), Limit.view); t.shot("641-form"); try await t.redrawn("수식") { try await t.apply(f, "수식 넣기") }; t.equal(try await t.objects("equation").count, 1, "수식"); t.shot("641")
        }
        // MARK: 쪽
        item(642, "PG-06 PG-07", "쪽", "새 번호·번호 감추기", "3쪽에서 새 번호 10, 이 쪽 번호 감추기", "그 쪽부터 10, 그 쪽은 번호가 안 보임") { t in
            try await t.open("pages.hwpx"); try await t.put(0); t.editor?.op("pageNumber", ["position": 5, "format": 0, "dash": true, "all": true], scope: .caret); await t.settle(); try await t.put(8); let a = t.picture(); t.viewer?.runAction("PG-06"); try await t.answer("새 번호로 시작", ["10"], "새 번호"); let b = t.picture(); t.check(a != b, "번호가 바뀜"); t.shot("642"); let f = try await t.open(form: "PG-07", "이 쪽에서 감추기"); try await t.apply(f, "번호 감추기"); t.check(t.picture() != b, "번호가 사라짐")
        }
        item(643, "PG-08", "쪽", "쪽 테두리·배경", "네 변 빨간 선과 노란 배경", "모든 쪽 둘레에 선과 바탕") { t in
            try await t.open("body.hwpx"); try await t.put(0); let r = t.red(), y = t.yellow(); var f = try await t.open(form: "PG-08", "쪽 테두리·배경"); for s in ["Left", "Right", "Top", "Bottom"] { f.set("border\(s).type", 1); f.set("border\(s).width", 9); f.set("border\(s).color", "#C00000") }; try await t.apply(f, "쪽 테두리"); t.check(t.red() > r + 500, "빨간 점 \(r)→\(t.red())"); f = try await t.open(form: "PG-08", "쪽 테두리·배경"); try await t.press(f, "배경 색"); try await t.pick("쪽 배경", "단색"); f = try await t.waitSheet("쪽 배경"); f.set("color", "#FFFF00"); try await t.apply(f, "쪽 배경"); t.check(t.yellow() > y + 50000, "노란 점 \(y)→\(t.yellow())"); t.shot("643")
        }
        item(644, "PG-09", "쪽", "바탕쪽", "'대외비' 바탕쪽 만들고 지우기", "모든 쪽에 되풀이해 보였다가 사라짐") { t in
            try await t.open("pages.hwpx"); try await t.put(0); let was = t.picture(); var f = try await t.open(form: "PG-09", "바탕쪽"); f.set("text", "대외비"); try await t.apply(f, "바탕쪽 만들기"); t.check(t.picture() != was, "화면에 보임"); t.shot("644"); f = try await t.open(form: "PG-09", "바탕쪽"); try await t.press(f, "양쪽 바탕쪽"); try await t.pick("바탕쪽", "지우기", "바탕쪽 지우기"); t.equal(try await t.pageInfo()["masters"]["masterPages"].array.count, 0, "남은 바탕쪽")
        }
        item(645, "PG-13", "쪽", "구역 나누기", "가운데 문단에서 구역 나누고 합치기", "구역이 둘이 되었다가 하나로") { t in
            try await t.open("body.hwpx"); try await t.put(5); var f = try await t.open(form: "PG-13", "구역"); try await t.press(f, "여기서 구역 나누기", "구역 나누기"); t.equal(try await t.pageInfo()["sections"].int, 2, "구역"); t.equal(t.caret?.section, 1, "캐럿 구역"); f = try await t.open(form: "PG-13", "구역"); try await t.press(f, "앞 구역과 합치기", "구역 합치기"); t.equal(try await t.pageInfo()["sections"].int, 1, "구역"); t.check(try await t.text().contains("마지막 문단"), "글 그대로")
        }
        item(646, "PG-14 PG-15 PG-16", "쪽", "각주·미주·번호 모양", "각주와 미주를 넣고 각주 번호를 가나다로", "쪽 아래에 각주, 문서 끝에 미주가 보임") { t in
            try await t.open("body.hwpx"); try await t.put(1, 2); t.viewer?.runAction("PG-14"); try await t.pick("각주", "넣기"); try await t.answer("각주 넣기", ["각주 글"], "각주 넣기"); t.shot("646"); try await t.put(1, 5); t.viewer?.runAction("PG-15"); try await t.pick("미주", "넣기"); try await t.answer("미주 넣기", ["미주 글"], "미주 넣기"); let n = try await t.q("notes").array; t.equal(n.map { $0["text"].text.trimmingCharacters(in: .whitespaces) }, ["각주 글", "미주 글"], "주석")
            let f = try await t.open(form: "PG-16", "각주 모양"); f.set("numberFormat", "hangulSyllable"); try await t.redrawn("번호 모양") { try await t.apply(f, "각주 모양") }; t.equal(try await t.pageInfo()["footnote"]["numberFormat"].text, "hangulSyllable", "번호 모양")
        }
        item(647, "PG-22", "쪽", "머리말 줄 긋기", "머리말에 '아래에 줄 긋기'", "머리말 아래 가로줄이 보임") { t in
            try await t.open("body.hwpx"); try await t.put(0); t.editor?.op("hfText", ["header": true, "apply": 0, "text": "머리"], scope: .caret); await t.settle(); let ink = t.ink(); let f = try await t.open(form: "PG-22", "머리말"); f.set("line", true); try await t.apply(f, "줄 긋기"); t.check(t.ink() > ink + 200, "검은 점 \(ink)→\(t.ink())"); t.shot("647")
        }
        // MARK: 입력·도구·보기
        item(648, "IN-02 IN-04", "입력", "누름틀 만들기·책갈피", "누름틀과 책갈피를 넣고 책갈피로 가기", "둘 다 생기고 책갈피 자리로 감") { t in
            try await t.open("body.hwpx"); try await t.put(3); t.editor?.insertField(guide: "여기에 이름", name: "성명"); await t.settle(); t.equal(try await t.fields().count, 1, "누름틀"); try await t.put(7, 1); var f = try await t.open(form: "IN-04", "책갈피"); try await t.press(f, t.rows(f).first { $0.contains("넣기") } ?? "지금"); try await t.answer("책갈피 넣기", ["끝"], "책갈피 넣기"); try await t.put(0); f = try await t.open(form: "IN-04", "책갈피"); try await t.press(f, "끝"); try await t.pick("끝", "가기", "책갈피로 가기"); t.equal(t.caret?.paragraph, 7, "간 문단")
        }
        item(649, "RV-11", "메모", "메모 모양(작성자별)", "두 작성자의 메모를 넣고 모아 보기", "작성자마다 묶여 나오고 모양을 바꿀 수 있음") { t in
            try await t.open("body.hwpx"); for (i, a) in ["가람", "나래"].enumerated() { FeatureStore.author = a; try await t.select(UInt32(1 + i), 0, 2); t.viewer?.runAction("IN-06"); try await t.answer("메모 넣기", ["\(a) 메모"]) }; let f = try await t.open(form: "RV-03", "메모"); t.check(f.sections.contains { $0.title.hasPrefix("가람") } && f.sections.contains { $0.title.hasPrefix("나래") }, f.sections.map(\.title).joined(separator: " / ")); await t.key(HIDKey.escape); await t.sleep(400); let g = try await t.open(form: "RV-11", "메모 모양"); g.set("lineColor", "#C00000"); try await t.apply(g, "메모 모양"); t.equal(try await t.q("memoShape")["lineColor"].text.uppercased(), "#C00000", "선 색")
        }
        item(650, "TL-01", "도구", "세벌식으로 바꾸기", "글자판에서 세벌식 390 을 고르고 k f 치기", "'가' 가 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(3); let f = try await t.open(form: "TL-01", "글자판"); try await t.press(f, "세벌식 390"); try await t.korean(true); await t.timed("두 글쇠", 400) { await t.type("kf") }; await t.key(HIDKey.escape); t.equal(try await t.para(3), "가", "친 글"); HangulLayout.current = .two
        }
        item(651, "TL-03", "도구", "빠른 교정", "빠른 교정을 켜고 '(c) ' 치기, 끄고 다시 치기", "켜면 © 로 바뀌고 끄면 그대로") { t in
            try await t.open("body.hwpx"); try await t.put(3); try await t.korean(false); var f = try await t.open(form: "TL-03", "빠른 교정"); try await t.press(f, "빠른 교정"); await t.timed("4글자 치기", 1500) { await t.type("(c) ") }; t.equal(try await t.para(3), "© ", "켬"); f = try await t.open(form: "TL-03", "빠른 교정"); try await t.press(f, "빠른 교정"); await t.type("(c) "); t.equal(try await t.para(3), "© (c) ", "끔")
        }
        item(652, "TL-09", "도구", "저장 호환", "이전 버전 방식으로 정하고 저장", "저장본이 검증을 통과하고 글이 같음") { t in
            try await t.open("body.hwpx"); t.viewer?.runAction("TL-09"); try await t.pick("저장 호환", "이전 버전 방식", "호환 정하기"); try await t.put(2); await t.type("a"); let url = try await t.save(); t.check(try await t.read(url).text.contains("마지막 문단"), "저장본")
        }
        item(653, "VW-03", "보기", "눈금자·격자", "둘 다 켜기", "쪽 위·왼쪽 눈금자와 격자가 보임") { t in
            try await t.open("body.hwpx"); try await t.put(0); let was = t.overlayShapes; let f = try await t.open(form: "VW-03", "눈금자·격자"); f.set("ruler", true); f.set("grid", true); try await t.apply(f, "켜기"); await t.sleep(200); await t.settle(); t.check(t.overlayShapes > was + 40, "겹 그림 \(was)→\(t.overlayShapes)"); t.shot("653"); await t.timed("눈금자 켠 채 글자 넘기기", 500) { await t.key(HIDKey.right) }
        }
        item(654, "VW-21 VW-22", "보기", "상태줄 항목·부호 종류", "메모리 항목 끄기, 탭·개체 부호만 켜기", "상태줄에서 빠지고, 고른 부호 자리에만 표시") { t in
            try await t.open("float.hwpx"); let was = t.status; var f = try await t.open(form: "VW-21", "상태줄 항목"); f.set("memory", false); try await t.apply(f, "상태줄 적용"); t.check(t.status != was && !t.status.contains("MB"), "상태줄: \(t.status)"); let n = t.overlayShapes; f = try await t.open(form: "VW-22", "부호 종류별 표시"); f.set("object", true); try await t.apply(f, "부호 종류 적용"); await t.sleep(200); await t.settle(); t.check(t.overlayShapes > n, "표시 \(n)→\(t.overlayShapes)"); t.shot("654")
        }
    }
}
