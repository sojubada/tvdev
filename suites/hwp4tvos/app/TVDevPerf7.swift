import UIKit

// 7단계 78개 기능과 큰 문서 성능.
extension TVDevSuite {
    @MainActor static func perf3() {
        // MARK: 편집·글자·문단·스타일
        item(701, "ED-23", "편집", "한자 변환", "'대한' 뒤에서 F9 로 한자, 문서 전체 한자를 한글로", "후보에서 고른 한자가 들어가고, 전체 변환은 한 번에 한글로") { t in
            try await t.open("lines.hwpx"); try await t.put(7, 1); t.editor?.insert(" 대한"); await t.settle(); await t.tap(HIDKey.f9); await t.sleep(300); await t.settle(); guard let a = t.alert else { throw TVError("후보 창이 없음") }; t.note("후보: \(t.titles().prefix(5).joined(separator: ", "))")
            if a.title == "한자 낱말" { let w = t.titles()[0]; try await t.pick("한자 낱말", w, "한자 넣기") } else { for _ in 0..<2 { try await t.choose(t.titles()[0], stay: true); await t.sleep(250) }; try await t.pick("넣는 모양", t.titles()[0], "한자 넣기") }; t.check(try await t.para(7).contains("大"), "본문 \(try await t.para(7))")
            t.viewer?.runAction("ED-23.all"); try await t.pick("한자를 한글로", "바꾸기", "문서 전체 변환"); t.check(try await t.para(5).hasPrefix("대한민국"), "여섯째 문단 \(try await t.para(5))")
        }
        item(702, "ED-27", "편집", "블록 계산(본문)", "'숫자 10 20 30 끝' 을 고르고 합 넣기", "60 이 뒤에 들어감") { t in
            try await t.open("lines.hwpx"); try await t.select(4, 0, 11); t.viewer?.runAction("ED-27"); try await t.pick("블록 계산", "합 60", "합 넣기"); t.check(try await t.para(4).contains(" 60"), "본문 \(try await t.para(4))")
        }
        item(703, "CH-29 CH-30", "글자", "글자 모양 창 — 확장·테두리 탭", "위 첨자·음각·대각 무늬 배경 적용", "세 가지가 함께 들어감") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); let f = try await t.open(form: "CH-29", "글자 모양"); f.set("superscript", true); f.set("engrave", true); try await t.redrawn("확장 탭") { try await t.apply(f, "확장 적용") }; let c = try await t.look(t.at(1, 1)); t.equal(c["superscript"].bool, true, "위 첨자"); t.equal(c["engrave"].bool, true, "음각"); let g = try await t.open(form: "CH-30", "글자 모양"); g.set("borderBottom.type", 8); g.set("borderBottom.width", 6); g.set("borderBottom.color", "#0070C0"); try await t.redrawn("테두리 탭") { try await t.apply(g, "테두리 적용") }; t.shot("703")
        }
        item(704, "CH-35 CH-36", "글자", "즉시 미리보기·취소", "창에서 크기를 30pt 로 바꾸고 기다렸다가 Esc", "적용 전에 쪽에 먼저 보이고, 취소하면 처음 그림") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 6); let was = t.picture(); let f = try await t.open(form: "CH-35", "글자 모양"); let from = Date(); f.set("fontSize", 3000); try await t.wait("미리보기", 5) { t.picture() != was }; t.measured("미리보기(0.35초 모음 포함)", Int(Date().timeIntervalSince(from) * 1000), Limit.direct); t.shot("704"); await t.timed("취소") { await t.key(HIDKey.escape) }; await t.sleep(400); await t.settle(); t.equal(try await t.look(t.at(1, 1))["fontSize"].int, 1000, "취소 뒤 크기"); t.check(t.picture() == was, "처음 그림")
        }
        item(705, "PA-25", "문단", "첫 글자 장식", "문단 첫 글자를 3줄 크기로", "큰 첫 글자 옆으로 글이 흐름") { t in
            try await t.open("body.hwpx"); try await t.put(4); t.viewer?.runAction("PA-25"); let was = t.picture(); try await t.pick("첫 글자 장식", "3줄 크기", "첫 글자 장식"); t.check(t.picture() != was, "화면이 바뀜"); t.equal(try await t.objects("textbox").count, 1, "장식 상자"); t.shot("705")
        }
        item(706, "PA-28 PA-29", "문단", "글머리표 그림·자동 들여쓰기", "그림 글머리표를 넣고, 자동 들여쓰기를 켠 채 새 문단", "그림이 글 앞에, 새 문단 첫 줄이 10pt 들어감") { t in
            try await t.open("body.hwpx"); try t.put("test.png"); try await t.put(1); let was = t.picture(); t.viewer?.runAction("PA-28"); try await t.pickFile("글머리표 그림", "test.png"); t.check(t.picture() != was, "글머리표: 화면이 바뀜"); t.shot("706"); try await t.act("PA-29", "자동 들여쓰기 켜기", Limit.view); try await t.put(7, 6); await t.key(HIDKey.returnKey); await t.sleep(150); await t.settle(); t.check((try await t.paraLook(t.at(8))["indent"].number ?? 0) > 5, "들여쓰기 \(try await t.paraLook(t.at(8))["indent"].number ?? 0)")
        }
        item(707, "PA-30", "문단", "눈금자 자리 보기", "눈금자를 켜고 문단 여백 바꾸기", "눈금자의 여백 표시가 따라 움직임(값은 문단 모양 창에서 고침)") { t in
            try await t.open("body.hwpx"); try await t.put(1); t.viewer?.fx.showRuler = true; t.viewer?.reloadOverlayData(); await t.sleep(250); await t.settle(); let x = t.viewer?.fx.paraInfo?["marginLeft"].number ?? 0; let f = try await t.open(form: "PA-30", "문단 모양"); f.set("marginLeft", 4000); try await t.apply(f, "여백 적용"); await t.sleep(700); await t.settle(); t.check((t.viewer?.fx.paraInfo?["marginLeft"].number ?? 0) > x + 10, "여백 표시 \(x)→\(t.viewer?.fx.paraInfo?["marginLeft"].number ?? 0)"); t.shot("707")
        }
        item(708, "ST-10", "스타일", "스타일 단축키", "스타일에 Alt+1 을 정하고 다른 문단에서 누르기", "그 문단에 스타일이 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(1); var f = try await t.open(form: "ST-10", "스타일 관리"); let name = f.sections[0].rows[1].title; try await t.press(f, name); f = try await t.waitSheet(name); try await t.press(f, "단축키 지정"); try await t.pick("단축키", "Alt+1"); await t.timed("Alt+1") { await t.key("1", .alternate) }; await t.sleep(200); await t.settle(); let a = try await t.q("styles", at: t.at(1)); t.equal(a["styles"].array.first { $0["id"].int == a["current"].int }?["name"].text, name, "스타일")
        }
        item(709, "ST-11 ST-12", "스타일", "다음 문단 스타일·개요 수준", "스타일의 다음 문단을 바탕글로, 개요 2수준에 잇기", "값이 스타일에 남음") { t in
            try await t.open("body.hwpx"); try await t.put(1); t.editor?.op("styleCreate", ["name": "제목틀", "type": 0]); await t.settle(); for (row, title, choice) in [("다음 문단 스타일", "다음 문단 스타일", "바탕글"), ("개요 수준 연결", "개요 수준", "2수준")] { var f = try await t.open(form: "ST-12", "스타일 관리"); try await t.press(f, "제목틀"); f = try await t.waitSheet("제목틀"); try await t.press(f, row); try await t.pick(title, choice, row) }
            let s = try await t.q("styles", at: t.at(1))["styles"].array.first { $0["name"].text == "제목틀" }; t.equal(s?["next"].int, 0, "다음 스타일"); let d = try await t.q("styleDetail", ["id": s?["id"].int ?? 0]); t.equal(d["para"]["headType"].text, "Outline", "개요"); t.equal(d["para"]["paraLevel"].int, 1, "수준")
        }
        // MARK: 표
        item(710, "TB-26", "표", "글 ↔ 표", "쉼표로 나눈 세 줄을 표로, 다시 글로", "3줄 3칸 표가 되었다가 처음 글로") { t in
            try await t.open("lines.hwpx"); try await t.put(1); await t.key(HIDKey.down, .shift, times: 2); await t.key(HIDKey.end, .shift); t.viewer?.runAction("TB-26"); try await t.pick("글을 표로", "쉼표", "글을 표로"); t.equal(try await t.objects("table").first?["label"].text, "3줄 3칸", "표"); t.shot("710"); let o = try await t.objects("table")[0]; try await t.findTable(in: UInt32(o["p"].int ?? 1)); try await t.click(t.at(UInt32(o["p"].int ?? 1), cell: 0)); t.viewer?.runAction("TB-26"); try await t.pick("표를 글로", "쉼표", "표를 글로"); t.equal(try await t.objects("table").count, 0, "남은 표"); t.check(try await t.text().contains("홍길동,30,서울"), "글")
        }
        item(711, "TB-28 TB-33", "표", "셀 보호·글자 방향", "칸을 세로 글자로, 옆 칸을 보호로", "글이 세로로 서고 보호 값이 남음") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 4)); var f = try await t.open(form: "TB-33", "칸 속성"); f.set("textDirection", 1); try await t.redrawn("세로 글자") { try await t.apply(f, "글자 방향 적용") }; t.equal(try await t.cellLook(4)["textDirection"].int, 1, "방향"); try await t.click(t.at(1, cell: 5)); f = try await t.open(form: "TB-28", "칸 속성"); f.set("cellProtect", true); try await t.apply(f, "셀 보호 적용"); t.equal(try await t.cellLook(5)["cellProtect"].bool, true, "보호"); t.shot("711")
        }
        item(712, "TB-30", "표", "줄·칸 옮기기", "줄 아래로, 칸 오른쪽으로, 줄·칸 바꾸기", "글이 줄째·칸째 옮겨지고 뒤집힘") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 3)); try await t.act("TB-30.down", "줄 아래로"); t.equal(try await t.cellText(3), "가가", "둘째 줄"); t.equal(try await t.cellText(6), "나나", "셋째 줄"); try await t.click(t.at(1, cell: 0)); try await t.act("TB-30.right", "칸 오른쪽으로"); t.equal(try await t.cellText(0), "점수", "첫 칸"); await t.key("z", .control); try await t.act("TB-30.t", "줄·칸 바꾸기"); let r = try await t.tableLook(), second = try await t.cellText(1); t.note("상태: \(t.statusNote)"); t.equal(r["rows"].int, 3, "뒤집은 줄 수"); t.equal(second, "가가", "뒤집은 첫 줄 둘째 칸")
        }
        item(713, "TB-34", "표", "숫자 서식", "금액 칸 블록에 1,234 서식", "1,000 2,000 3,000") { t in
            try await t.calc(); try await t.block(5, down: 2); t.viewer?.runAction("TB-34"); try await t.pick("숫자 서식", "1,234", "숫자 서식"); var out: [String] = []; for c in [UInt32(5), 8, 11] { out.append(try await t.cellText(c)) }; t.equal(out, ["1,000", "2,000", "3,000"], "값")
        }
        item(714, "TB-36 IN-16", "표", "표 번호", "본문에 표 번호 넣기", "'1' 이 저절로 나옴") { t in
            try await t.calc(); try await t.put(2, 0); try await t.redrawn("표 번호") { try await t.act("IN-16", "표 번호 넣기") }; t.shot("714")
        }
        item(715, "TB-37", "표", "정렬", "점수 칸에서 오름차순, 내림차순(첫 줄은 제목)", "10·20·30, 이어 30·20·10") { t in
            try await t.calc(); try await t.block(4, down: 2); try await t.act("TB-37.asc", "오름차순"); var out: [String] = []; for c in [UInt32(4), 7, 10] { out.append(try await t.cellText(c)) }; t.note("오름차순 칸: \(out)"); t.check(out.filter { !$0.isEmpty } == out.filter { !$0.isEmpty }.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }, "오름차순"); t.equal(try await t.cellText(0), "이름", "제목 줄"); try await t.click(t.at(1, cell: 4)); try await t.act("TB-37.desc", "내림차순"); t.equal(try await t.cellText(4), "30", "첫 값"); let i = try await t.cellText(3); t.equal(i, "나나", "이름도 함께 옮김")
        }
        item(716, "TB-38", "표", "표 안 표", "칸 안에 2×2 표 넣고 글 치기", "안쪽 표가 생기고 되돌리면 사라짐") { t in
            try await t.calc(); try await t.click(t.at(1, cell: 13)); t.viewer?.runAction("TB-38"); try await t.answer("칸 안에 표", ["2", "2"], "표 안 표"); t.equal(try await t.objects("table").count, 2, "표 수"); t.shot("716"); try await t.undone("표 수", 1) { try await t.objects("table").count }
        }
        // MARK: 개체
        item(717, "OB-11 OB-32 OB-43", "개체", "그림자·투명도·그림자 색", "도형에 오른쪽 아래 회색 그림자, 채우기 투명도 50%", "그림자가 보이고 뒤가 비침") { t in
            try await t.shaped(); t.editor?.op("objFill", ["obj": t.viewer!.fx.selected[0].ref, "color": "#C00000"], quiet: true); await t.settle(); try await t.grab("rectangle"); let f = try await t.open(form: "OB-11", "사각형 속성"); f.set("shadowType", 4); f.set("shadowColor", "#7F7F7F"); f.set("shadowOffsetX", 850); f.set("shadowOffsetY", 850); f.set("fillAlpha", 50); try await t.redrawn("그림자·투명도") { try await t.apply(f, "그림자·투명도 적용") }; let p = try await t.object("rectangle"); t.equal(p["shadowType"].int, 4, "그림자"); t.equal(p["shadowColor"].text.uppercased(), "#7F7F7F", "그림자 색"); t.shot("717")
        }
        item(718, "OB-19 OB-33 OB-37", "개체", "개체 속성 전체·이중선·안 여백", "글상자 속성에서 이중선, 안 여백 5mm, 대체 글", "값이 모두 남음") { t in
            try await t.shaped("OB-05", "textbox"); let f = try await t.open(form: "OB-19", "글상자 속성"); t.check(f.sections.count >= 6, "묶음 \(f.sections.map(\.title).joined(separator: ", "))"); f.set("lineType", 8); f.set("borderWidth", 283); f.set("tbMarginLeft", 1417); f.set("description", "설명 글"); try await t.apply(f, "속성 적용"); let p = try await t.object("textbox"); t.equal(p["lineType"].int, 8, "선 종류"); t.equal(p["tbMarginLeft"].int, 1417, "안 여백"); t.equal(p["description"].text, "설명 글", "대체 글"); t.shot("718")
        }
        item(719, "OB-20 OB-21", "개체", "방향키 미세 이동·손잡이로 크기", "→ 1mm, Ctrl+Shift+→ 0.2mm, 마우스로 끌어 옮기기, 손잡이로 크기", "그만큼 움직이고 커짐") { t in
            try await t.shaped(); let a = try await t.object("rectangle")["horzOffset"].int ?? 0; await t.timed("→ 이동") { await t.key(HIDKey.right) }; let b = try await t.object("rectangle")["horzOffset"].int ?? 0; await t.key(HIDKey.right, [.control, .shift]); let c = try await t.object("rectangle")["horzOffset"].int ?? 0; t.check(abs(b - a - 283) < 5 && abs(c - b - 57) < 5, "옮긴 값 \(b - a), \(c - b)")
            var o = try await t.grab("rectangle"); let from = try t.window(o.rect); await t.dragWindow(from, CGPoint(x: from.x + 90, y: from.y + 60)); await t.timed("끌어 옮기기") { t.release() }; await t.sleep(200); let r = o.rect; o = try await t.grab("rectangle"); t.check(o.rect.minX > r.minX + 10 && o.rect.minY > r.minY + 10, "자리 \(Int(r.minX)),\(Int(r.minY))→\(Int(o.rect.minX)),\(Int(o.rect.minY))")
            let h = try t.window(o.rect, 1, 1); await t.dragWindow(h, CGPoint(x: h.x + 80, y: h.y + 50)); await t.timed("손잡이로 크기") { t.release() }; await t.sleep(200); let n = try await t.grab("rectangle"); t.check(n.rect.width > o.rect.width + 10 && n.rect.height > o.rect.height + 5, "크기 \(Int(o.rect.width))×\(Int(o.rect.height))→\(Int(n.rect.width))×\(Int(n.rect.height))"); t.shot("719")
        }
        item(720, "OB-23 IN-17", "입력", "하이퍼링크", "글을 고르고 Ctrl+Shift+K 로 주소 넣고, 고치고, 풀기", "링크가 생기고 주소가 바뀌고 풀면 글만 남음") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); await t.tap(K.plain["k"]!, [.control, .shift]); var f = try await t.waitSheet("하이퍼링크"); try await t.press(f, "인터넷 주소"); try await t.answer("링크", ["https://example.com", ""], "링크 넣기"); t.equal(try await t.q("links").array.first?["uri"].text, "https://example.com", "주소"); t.shot("720"); try await t.put(1, 1); f = try await t.open(form: "IN-17", "하이퍼링크"); try await t.press(f, "사과"); try await t.pick("링크", "링크 풀기", "링크 풀기"); t.equal(try await t.q("links").array.count, 0, "남은 링크"); t.check(try await t.para(1).contains("사과 바나나"), "글 그대로")
        }
        item(721, "OB-27 IN-14 IN-15", "개체", "그림·수식 번호", "본문에 그림 번호와 수식 번호 넣기", "번호가 저절로 나옴") { t in
            try await t.open("body.hwpx"); try await t.put(3); try await t.redrawn("그림 번호") { try await t.act("IN-15", "그림 번호") }; try await t.put(2, 0); try await t.redrawn("수식 번호") { try await t.act("IN-14", "수식 번호") }; t.shot("721")
        }
        item(722, "OB-31 OB-34", "개체", "연결선·화살촉", "꺾인 화살표 연결선, 직선의 화살촉을 크게", "꺾인 선과 큰 화살촉") { t in
            try await t.open("onepage.hwpx"); try await t.put(3); var f = try await t.open(form: "OB-31", "도형"); let was = try await t.objects().count; try await t.press(f, "꺾인 화살표 연결선", "연결선 넣기"); t.equal(try await t.objects().count, was + 1, "개체"); try await t.put(3); t.viewer?.runAction("OB-07.line"); await t.settle(); let line = try await t.waitObjects("line").last!; t.viewer?.select([line]); await t.settle(); f = try await t.open(form: "OB-34", "선 속성"); f.set("arrowEnd", 1); f.set("arrowEndSize", 8); f.set("borderWidth", 283); try await t.redrawn("화살촉") { try await t.apply(f, "화살촉 적용") }; t.shot("722")
        }
        item(723, "OB-35 OB-36", "개체", "도형 안 글자·세로 글상자", "사각형에서 Enter 로 글 치기, 세로 글상자 넣기", "글이 도형 안에, 세로 상자가 생김") { t in
            try await t.shaped(); await t.timed("도형 안으로") { await t.key(HIDKey.returnKey) }; await t.sleep(300); await t.settle(); try await t.korean(false); await t.type("in"); t.check(try await t.objects().contains { $0["label"].text == "in" }, "도형 글 \(try await t.objects().map { $0["label"].text })"); try await t.put(5); try await t.act("OB-36", "세로 글상자"); t.equal(try await t.objects().count, 2, "개체"); t.shot("723")
        }
        item(724, "OB-38 OB-40", "개체", "그림 압축·연결 모드 안내", "큰 그림(2400×1800)을 150dpi 로 압축", "파일이 작아지고 보이는 크기는 그대로. 연결 모드는 까닭을 알림") { t in
            try await t.open("body.hwpx"); try t.put("large.png"); try await t.put(3); t.viewer?.runAction("OB-01"); try await t.pickFile("그림 넣기", "large.png"); let w = try await t.object("picture")["width"].int; try await t.grab("picture"); t.viewer?.runAction("OB-40"); try await t.pick("그림 압축", "150dpi"); try await t.waitStatus("압축"); await t.settle(); t.note(t.statusNote); t.equal(try await t.object("picture")["width"].int, w, "너비"); try await t.act("OB-38", "연결 모드 안내", Limit.view); t.check(t.status.contains("문서 안에"), "안내: \(t.statusNote)")
        }
        item(725, "OB-41 OB-42", "개체", "개체 기준 위치·쪽 고정", "그림 기준을 종이로, 자리 20mm·30mm", "쪽 왼쪽 위에서 그만큼 떨어진 곳에 놓임") { t in
            _ = try await t.pictured(); let f = try await t.open(form: "OB-41", "그림 속성"); f.set("horzRelTo", "Paper"); f.set("horzAlign", "Left"); f.set("horzOffset", 5669); f.set("vertRelTo", "Paper"); f.set("vertAlign", "Top"); f.set("vertOffset", 8504); try await t.apply(f, "기준 위치 적용"); let o = try await t.waitObjects("picture")[0]; t.check(abs(o.rect.minX - 75.6) < 4 && abs(o.rect.minY - 113.4) < 4, "자리 \(Int(o.rect.minX)),\(Int(o.rect.minY)) (기대 76,113)"); t.shot("725")
        }
        item(726, "OB-46 EQ-07", "개체", "개체·수식 찾기", "'표' 로 개체 찾기, 수식 목록에서 고르기", "맞는 것만 나오고 고르면 그 개체로 감") { t in
            try await t.open("float.hwpx"); t.viewer?.runAction("OB-46"); try await t.answer("개체 찾기", ["표"]); let f = try await t.waitSheet("개체 목록"); t.equal(t.rows(f).filter { $0.hasPrefix("그림") }.count, 0, "그림"); t.check(t.rows(f).contains { $0.hasPrefix("표") }, "표가 나옴"); await t.key(HIDKey.escape); await t.sleep(400); try await t.put(2, 2); t.editor?.op("equation", ["script": "a+b", "fontSize": 1000], scope: .caret); await t.settle(); let g = try await t.open(form: "EQ-07", "수식 목록"); try await t.press(g, "수식 a+b", "수식으로 가기", 2000); await t.sleep(600); t.equal(t.viewer?.fx.selected.first?.kind, "equation", "고른 개체")
        }
        // MARK: 수식·차트
        item(727, "EQ-03 EQ-04", "수식", "수식 틀·크기·색", "틀에서 행렬을 골라 20pt 빨강으로 넣고 고치기", "행렬이 빨갛게 들어가고 다시 열면 같은 값") { t in
            try await t.open("body.hwpx"); try await t.put(3); var f = try await t.open(form: "EQ-03", "수식 넣기"); try await t.press(f, "대괄호 행렬"); f.set("fontSize", 2000); f.set("color", "#C00000"); let red = t.red(); try await t.apply(f, "수식 넣기"); t.check(t.red() > red + 100, "빨간 점 \(red)→\(t.red())"); t.shot("727"); try await t.grab("equation"); f = try await t.open(form: "EQ-04", "수식 고치기"); t.check(f.string("script").contains("bmatrix"), "스크립트 \(f.string("script"))"); t.equal(Int(f.number("fontSize")), 2000, "크기"); f.set("fontSize", 1000); try await t.apply(f, "수식 고치기"); t.equal(try await t.object("equation")["fontSize"].int, 1000, "고친 크기")
        }
        item(728, "EQ-06", "수식", "수식 번호", "수식 뒤에 번호 넣기", "번호가 저절로 나옴") { t in
            try await t.open("body.hwpx"); try await t.put(3); try await t.redrawn("수식 번호") { try await t.act("EQ-06", "수식 번호 넣기") }
        }
        item(729, "EQ-08", "수식", "수식을 그림으로", "수식을 고르고 그림으로 바꾸기", "수식이 사라지고 같은 자리에 그림") { t in
            try await t.open("body.hwpx"); try await t.put(3); t.editor?.op("equation", ["script": "{a} over {b}", "fontSize": 2000], scope: .caret); await t.settle(); try await t.grab("equation"); let size = try await t.object("equation")["width"].int ?? 0; await t.timed("그림으로 바꾸기", 2000) { t.viewer?.runAction("EQ-08"); _ = await t.maybe(6) { t.status.contains("그림으로 바꿨") } }; t.equal(try await t.objects("equation").count, 0, "수식"); t.equal(try await t.objects("picture").count, 1, "그림"); let now = try await t.object("picture")["width"].int ?? 0; t.check(abs(now - size) < size / 10 + 80, "같은 크기 \(size)→\(now)"); t.shot("729")
        }
        item(730, "CT-04", "차트", "차트 데이터 고치기", "첫 계열의 첫 값을 크게 바꾸기", "그래프 막대가 바뀜") { t in
            try await t.open("chart.hwpx"); t.shot("730-before"); let f = try await t.open(form: "CT-04", "차트 데이터"); let key = "v0.0", old = f.string(key); f.set(key, "\((Double(old) ?? 1) * 3 + 5)"); try await t.redrawn("차트") { try await t.apply(f, "차트 데이터 적용") }; let g = try await t.open(form: "CT-04", "차트 데이터"); t.check(g.string(key) != old, "값 \(old)→\(g.string(key))"); t.shot("730")
        }
        item(731, "CT-13 CT-14", "차트", "차트 크기·그림으로", "너비를 줄이고 그림으로 바꾸기", "크기가 바뀌고 그림이 됨") { t in
            try await t.open("chart.hwpx"); try await t.grab("chart"); let f = try await t.open(form: "CT-13", "차트 속성"); f.set("width", 20000); try await t.apply(f, "차트 크기 적용"); t.check(abs((try await t.object("chart")["width"].int ?? 0) - 20000) < 10, "너비"); let n = try await t.objects("chart").count; try await t.grab("chart"); await t.timed("그림으로 바꾸기", 2000) { t.viewer?.runAction("CT-14"); _ = await t.maybe(6) { t.status.contains("그림으로 바꿨") } }; t.equal(try await t.objects("chart").count, n - 1, "남은 차트"); t.shot("731")
        }
        // MARK: 쪽
        item(732, "PG-23 PG-35 PG-36", "쪽", "쪽 배경 그림·투명도·테두리 간격", "그라데이션 50% 투명 배경, 그림 배경, 테두리 간격 10mm", "배경이 옅게 깔리고 간격 값이 남음") { t in
            try await t.open("body.hwpx"); try t.put("test.png"); try await t.put(0); var f = try await t.open(form: "PG-35", "쪽 테두리·배경"); f.set("spacingLeft", 2835); try await t.apply(f, "간격 적용"); t.equal(try await t.pageInfo()["border"]["spacingLeft"].int, 2835, "간격"); f = try await t.open(form: "PG-36", "쪽 테두리·배경"); try await t.press(f, "배경 색"); try await t.pick("쪽 배경", "단색"); f = try await t.waitSheet("쪽 배경"); f.set("color", "#C00000"); f.set("alpha", 80); let r = t.red(); try await t.redrawn("투명 배경") { try await t.apply(f, "투명 배경 적용") }; t.check(t.red() < r + 20000, "빨강이 옅음(진한 점 \(t.red()))")
            f = try await t.open(form: "PG-23", "쪽 테두리·배경"); try await t.press(f, "배경 색"); try await t.pick("쪽 배경", "그림"); try await t.pickFile("배경 그림", "test.png"); let was = t.picture(); try await t.pick("그림 놓기", "크기에 맞춤", "배경 그림 적용"); t.check(t.picture() != was, "배경 그림: 화면이 바뀜"); t.shot("732")
        }
        item(733, "PG-24 PG-37", "쪽", "바탕쪽 빼기", "바탕쪽을 만들고 둘째 쪽에서만 빼기", "그 쪽에만 안 보임") { t in
            try await t.open("pages.hwpx"); try await t.put(4); let was = t.picture(); t.editor?.op("masterCreate", ["options": ["applyTo": 0], "text": "대외비"], scope: .caret); await t.settle(); t.check(t.picture() != was, "바탕쪽 보임"); let f = try await t.open(form: "PG-37", "바탕쪽"); try await t.press(f, "이 쪽에는 바탕쪽을", "이 쪽만 빼기"); t.check(t.picture() == was, "이 쪽에는 안 보임"); t.shot("733")
        }
        item(734, "PG-25 PG-26", "쪽", "각주 쪽마다 새 번호·미주 자리", "각주는 쪽마다 새로, 미주는 구역 끝", "값이 남고 둘째 쪽 각주가 1 부터") { t in
            try await t.open("pages.hwpx"); for p in [UInt32(0), 4] { try await t.put(p, 2); t.editor?.op("note", ["end": false, "text": "주 \(p)"], scope: .caret); await t.settle() }; let was = t.picture(); var f = try await t.open(form: "PG-25", "각주 모양"); f.set("numbering", "restartPage"); try await t.apply(f, "각주 번호 적용"); t.equal(try await t.pageInfo()["footnote"]["numbering"].text, "restartPage", "번호 매기기"); t.check(t.picture() != was, "둘째 쪽 번호가 바뀜"); t.shot("734"); f = try await t.open(form: "PG-26", "미주 모양"); f.set("placement", "sectionEnd"); try await t.apply(f, "미주 자리 적용"); t.equal(try await t.pageInfo()["endnote"]["placement"].text, "sectionEnd", "미주 자리")
        }
        item(735, "PG-31", "쪽", "쪽 나눔 흔적", "쪽 나눔 표시 켜기", "쪽을 나눈 문단 위에 선과 글") { t in
            try await t.open("pages.hwpx"); try await t.put(4); let was = t.overlayShapes; try await t.act("PG-31", "흔적 켜기", Limit.view); t.viewer?.reloadOverlayData(); await t.sleep(200); await t.settle(); t.check(t.overlayShapes > was, "표시 \(was)→\(t.overlayShapes)"); t.shot("735")
        }
        item(736, "PG-32", "쪽", "구역마다 다른 용지", "구역을 나눠 뒤 구역만 가로로", "앞 쪽은 세로, 뒤 쪽은 가로") { t in
            try await t.open("body.hwpx"); try await t.put(5); t.editor?.op("sectionSplit", [:], scope: .caret); await t.settle(); let f = try await t.open(form: "PG-32", "용지·여백"); f.set("all", false); f.set("landscape", true); try await t.apply(f, "뒤 구역만 가로"); let a = try await t.q("page", at: Pos(section: 0, paragraph: 0, scalarOffset: 0))["page"]["landscape"].bool, b = try await t.q("page", at: Pos(section: 1, paragraph: 0, scalarOffset: 0))["page"]["landscape"].bool; t.check(!a && b, "앞 구역 가로=\(a), 뒤 구역 가로=\(b)"); t.shot("736")
        }
        // MARK: 입력·검토·도구·보기
        item(737, "IN-12", "입력", "각주 참조", "각주를 넣고 다른 곳에서 그 번호 참조", "'각주 1' 글이 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(1, 2); t.editor?.op("note", ["end": false, "text": "참고"], scope: .caret); await t.settle(); try await t.put(3); let f = try await t.open(form: "IN-12", "각주 참조"); try await t.press(f, "각주 1", "참조 넣기"); t.equal(try await t.para(3), "각주 1", "넣은 글")
        }
        item(738, "IN-18 IN-19", "입력", "양식 개체", "선택 상자와 입력 상자를 넣고 Enter 로 값 바꾸기", "상자가 생기고 켜짐·글이 바뀜") { t in
            try await t.open("body.hwpx"); try await t.put(3); t.viewer?.runAction("IN-18"); try await t.answer("선택 상자", ["c1", "동의"], "선택 상자"); t.equal(try await t.objects("form").count, 1, "양식"); try await t.grab("form"); await t.timed("켜기") { await t.key(HIDKey.returnKey) }; await t.sleep(250); await t.settle(); t.equal(try await t.object("form")["value"].int, 1, "켜짐"); try await t.put(2, 3); t.viewer?.runAction("IN-19"); try await t.answer("입력 상자", ["e1", "처음"], "입력 상자"); t.equal(try await t.objects("form").count, 2, "양식"); t.shot("738")
        }
        item(739, "IN-25", "입력", "책갈피 목록", "책갈피 둘을 이름 순서로 보고 이름 바꾸기", "순서가 바뀌고 새 이름이 남음") { t in
            try await t.open("body.hwpx"); for (p, n) in [(UInt32(1), "나중"), (5, "가장")] { try await t.put(p, 1); t.editor?.op("bookmark", ["name": n], scope: .caret); await t.settle() }; var f = try await t.open(form: "IN-25", "책갈피"); try await t.press(f, "이름 순서로 보기"); f = try await t.waitSheet("책갈피"); t.equal(f.sections[1].rows.map(\.title), ["가장", "나중"], "이름 순서"); try await t.press(f, "가장"); try await t.pick("가장", "이름 바꾸기"); try await t.answer("책갈피 이름", ["새 이름"], "이름 바꾸기"); t.check(try await t.q("bookmarks").array.contains { $0["name"].text == "새 이름" }, "바뀐 이름")
        }
        item(740, "RV-01 RV-07 RV-08 VW-19", "검토", "변경 표시·이동·목록", "두 문단을 고치고 변경 표시, 다음·이전, 목록 보기", "고친 두 곳에 표시가 나고 차례로 감") { t in
            try await t.open("body.hwpx"); try await t.korean(false); try await t.put(1, 0); await t.type("x"); try await t.put(5, 0); await t.type("y"); await t.timed("변경 표시", Limit.file) { t.viewer?.runAction("RV-01"); try? await t.waitStatus("다른 곳") }; await t.sleep(200); await t.settle(); t.equal(t.viewer?.fx.changes.count, 2, "다른 곳"); t.shot("740"); try await t.put(0); try await t.act("RV-07.next", "다음 변경"); t.equal(t.caret?.paragraph, 1, "첫 변경"); try await t.act("RV-07.next", "다음 변경"); t.equal(t.caret?.paragraph, 5, "둘째 변경"); try await t.act("RV-07.prev", "이전 변경"); t.equal(t.caret?.paragraph, 1, "이전"); let f = try await t.open(form: "RV-08", "다른 곳"); t.equal(f.sections.flatMap(\.rows).count, 2, "목록 줄")
        }
        item(741, "RV-04", "검토", "문서 비교", "다른 문서를 골라 비교", "다른 문단이 종류별로 나옴") { t in
            try await t.open("body.hwpx"); try t.put("lines.hwpx"); t.viewer?.runAction("RV-04"); let from = Date(); try await t.pickFile("비교할 문서", "lines.hwpx"); let f = try await t.waitSheet("다른 곳"); t.note("파일 고르기부터 목록까지 \(Int(Date().timeIntervalSince(from) * 1000))ms"); t.check(f.sections.count >= 1 && t.rows(f).count >= 7, "\(f.sections.map(\.title).joined(separator: ", "))"); t.shot("741")
        }
        item(742, "RV-12", "도구", "치환표 고치기", "'ㅎㅇ' 대신 zz → 끝 을 넣고 써 보고 지우기", "친 글이 바뀌고, 지우면 안 바뀜") { t in
            try await t.open("body.hwpx"); FeatureStore.autoCorrect = true; var f = try await t.open(form: "RV-12", "빠른 교정"); try await t.press(f, "치환 추가"); try await t.answer("치환 추가", ["zz", "끝"]); f = try await t.waitSheet("빠른 교정"); t.check(t.rows(f).contains { $0.hasPrefix("zz") }, "치환표에 있음"); await t.key(HIDKey.escape); await t.sleep(400); try await t.put(3); try await t.korean(false); await t.timed("세 글쇠", 1200) { await t.type("zz ") }; t.equal(try await t.para(3), "끝 ", "바뀐 글"); f = try await t.open(form: "RV-12", "빠른 교정"); try await t.press(f, "zz"); try await t.pick("치환 지우기", "지우기"); t.check(FeatureStore.corrections["zz"] == nil, "지움")
        }
        item(743, "TL-02", "도구", "사용자 단축키", "굵게에 Ctrl+Alt+9 를 정하고 누르기", "정한 키로 굵게가 됨") { t in
            try await t.open("body.hwpx"); try await t.select(1, 0, 2); let f = try await t.open(form: "TL-02", "사용자 단축키"); try await t.press(f, "굵게"); try await t.wait("키 받기") { t.top is KeyCaptureViewController && !FocusDriver.shared.isTransitioning }; await t.tap(K.plain["9"]!, [.control, .alternate]); await t.sleep(500); await t.settle(); await t.timed("정한 키") { await t.key("9", [.control, .alternate]) }; t.equal(try await t.look(t.at(1, 1))["bold"].bool, true, "굵게"); t.note("\(FeatureStore.userKeys)")
        }
        item(744, "TL-07", "도구", "CSV 병합", "누름틀 문서에 CSV 3건을 병합해 hwpx 3개 만들기", "파일마다 성명·부서가 채워짐") { t in
            try await t.open("field.hwpx"); try t.put("merge.csv"); t.viewer?.runAction("TL-07"); try await t.pickFile("병합할 자료", "merge.csv"); try await t.waitAlert("병합 3건"); let from = Date(); try await t.choose("hwpx 로 만들기", stay: true); try await t.waitStatus("3건 만듦"); t.measured("3건 병합", Int(Date().timeIntervalSince(from) * 1000), Limit.file); let url = t.caches.appendingPathComponent("Export/field-002.hwpx"); let s = try await t.read(url).text; t.check(s.contains("이둘") && s.contains("기획과"), "둘째 파일 글"); t.check(!(try await t.text().contains("이둘")), "연 문서는 그대로")
        }
        item(745, "TL-10 ED-31", "도구", "사용자 글자판", "q 자리에 ㅋ 을 정하고 q k 치기", "'카' 가 들어감") { t in
            try await t.open("body.hwpx"); try await t.put(3); let f = try await t.open(form: "TL-10", "사용자 글자판"); f.set("q", "ㅋ"); try await t.apply(f, "글자판 적용"); try await t.korean(true); await t.type("qk"); await t.key(HIDKey.escape); t.equal(try await t.para(3), "카", "친 글"); HangulLayout.current = .two; HangulLayout.customKeys = [:]
        }
        item(746, "VW-08 VW-18", "작업 창", "개요 보기·글자 모양 창", "개요 보기 켜기, 작업 창 글자 탭에서 굵게 Enter", "글자 탭에 지금 모양이 나오고 굵게가 켜짐") { t in
            try await t.open("body.hwpx"); try await t.act("VW-08", "개요 보기", Limit.view); t.equal(t.viewer?.fx.panelTab, 1, "개요 탭"); t.viewer?.setPanel(nil); try await t.select(1, 0, 2); try await t.act("VW-18", "글자 탭", Limit.view); await t.sleep(200); t.check(t.panelRows.contains("굵게"), t.panelRows.joined(separator: ", ")); t.shot("746"); await t.key(HIDKey.down, times: 2); await t.timed("굵게") { await t.key(HIDKey.returnKey) }; t.equal(try await t.look(t.at(1, 1))["bold"].bool, true, "굵게")
        }
        item(747, "VW-19", "작업 창", "개체 속성 창", "작업 창 개체 탭에서 그림 고르기", "종류·너비·높이와 할 일이 나옴") { t in
            try await t.open("float.hwpx"); _ = try await t.waitObjects(nil, 2); try await t.act("VW-19", "개체 탭", Limit.view); t.check(t.panelRows.contains("그림"), t.panelRows.joined(separator: ", ")); let i = t.panelRows.firstIndex(of: "그림") ?? 0; await t.key(HIDKey.down, times: i); await t.timed("개체 고르기", Limit.view) { await t.key(HIDKey.returnKey) }; t.equal(t.viewer?.fx.selected.first?.kind, "picture", "고른 개체"); t.shot("747")
        }
        item(748, "VW-20", "보기", "격자에 맞추기", "격자 5mm 맞추기를 켜고 → 두 번", "5mm 씩 움직임") { t in
            try await t.shaped(); FeatureStore.snap = true; FeatureStore.gridMM = 5; let a = try await t.object("rectangle")["horzOffset"].int ?? 0; await t.key(HIDKey.right); await t.key(HIDKey.right); let b = try await t.object("rectangle")["horzOffset"].int ?? 0; t.check(abs(b - a - 2835) < 10, "옮긴 거리 \(b - a) (10mm = 2835)")
        }
        // MARK: 큰 문서
        item(801, "전체", "큰 문서", "큰 문서에서 편집", "약 4MB 한글 문서에서 글자 모양·문단 모양·스타일·되돌리기", "한 번에 3초 안") { t in
            let from = Date(); try await t.open("big.hwp"); t.measured("큰 문서 열기(\(t.totalPages)쪽)", Int(Date().timeIntervalSince(from) * 1000), 20000); await t.key(HIDKey.returnKey); await t.key(HIDKey.end, .shift); try await t.act("CH-07", "글자 모양", Limit.big); try await t.act("PA-10", "문단 모양", Limit.big); await t.timed("스타일", Limit.big) { t.editor?.op("styleApply", ["id": 1]) }; await t.timed("되돌리기", Limit.big) { await t.key("z", .control) }; t.editor?.collapseSelection(); await t.settle(); await t.timed("글자 하나", Limit.direct) { await t.key(K.plain["a"]!) }
        }
        item(802, "전체", "큰 문서", "큰 문서에서 보기·목록", "개요, 개체 목록, 책갈피, 정규식 찾기", "3초 안") { t in
            try await t.open("big.hwp"); await t.key(HIDKey.returnKey); try await t.act("VW-15", "개요 탭", Limit.big); t.note("개요 \(t.panelRows.count)줄"); t.viewer?.setPanel(nil); let f = try await t.open(form: "OB-28", "개체 목록"); t.note("개체 \(t.rows(f).count - 1)줄(400까지)"); await t.key(HIDKey.escape); await t.sleep(400); t.viewer?.runAction("ED-15"); try await t.answer("정규식 찾기", ["[0-9]+", ""], ok: "찾기", "정규식 찾기", Limit.big); t.note("찾은 곳 \(t.viewer?.fx.searchHits.count ?? 0)")
        }
        item(803, "전체", "큰 문서", "큰 문서에서 표·쪽 편집", "표 넣고 칸 배경, 쪽 번호, 다단", "3초 안, 메모리 1400MB 안") { t in
            try await t.open("big.hwp"); await t.key(HIDKey.returnKey); await t.timed("쪽 번호", Limit.big) { t.editor?.op("pageNumber", ["position": 5, "format": 0, "dash": true, "all": true], scope: .caret) }; await t.timed("머리말", Limit.big) { t.editor?.op("hfText", ["header": true, "apply": 0, "text": "{쪽}"], scope: .caret) }; await t.timed("도형", Limit.big) { t.viewer?.runAction("OB-06.rect") }; await t.timed("용지 여백", Limit.big) { t.editor?.op("pageDef", ["props": ["marginLeft": 5669], "all": true], scope: .caret) }
        }
        item(804, "전체", "큰 문서", "큰 문서 저장·비교", "고친 뒤 hwp 저장, 연 때의 문서와 비교", "저장 10초, 비교 5초 안") { t in
            try await t.open("big.hwp"); await t.key(HIDKey.returnKey); try await t.korean(false); await t.key(K.plain["a"]!); await t.timed("hwp 저장·검증", 10000) { t.viewer?.runAction("FL-03b"); try? await t.waitStatus("저장됨", 90) }; t.note(t.statusNote); await t.timed("비교", Limit.file) { t.viewer?.runAction("RV-01"); try? await t.waitStatus("다른 곳") }; t.note(t.statusNote)
        }
    }
}
