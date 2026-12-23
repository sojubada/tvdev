#!/usr/bin/env python3
"""시험 문서를 만든다: fixtures.py 출력폴더. 글과 문단 순서는 app/ 의 시험 코드가 그대로 쓴다.

바탕은 rhwp(MIT) samples/누름틀-2024.hwpx 이고, 본문(section0.xml)만 새로 쓴다.
"""
import os, re, struct, sys, zipfile, zlib
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
_id = [1000]
def nid():
    _id[0] += 1
    return _id[0]

def png(w=120, h=80, rgb=(40, 120, 200)):
    raw = b"".join(b"\0" + bytes(rgb) * w for _ in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")

def p(text="", *, char=0, para=0, brk=False, extra="", head=""):
    t = f"<hp:t>{escape(text)}</hp:t>" if text else "<hp:t/>"
    return (f'<hp:p id="{nid()}" paraPrIDRef="{para}" styleIDRef="0" pageBreak="{int(brk)}" columnBreak="0" merged="0">{head}'
            f'<hp:run charPrIDRef="{char}">{extra}{t}</hp:run><hp:linesegarray></hp:linesegarray></hp:p>')

SZ = '<hp:sz width="{w}" widthRelTo="ABSOLUTE" height="{h}" heightRelTo="ABSOLUTE" protect="0"/>'
def pos(inline):
    return (f'<hp:pos treatAsChar="{int(inline)}" affectLSpacing="0" flowWithText="1" allowOverlap="0" holdAnchorAndSO="0" '
            'vertRelTo="PARA" horzRelTo="COLUMN" vertAlign="TOP" horzAlign="LEFT" vertOffset="0" horzOffset="0"/>')

def table(rows, *, inline=True, width=42000, height=2400):
    """rows = 칸 내용의 2차원 목록. 칸 내용은 글, 또는 문단 xml 목록."""
    nc = len(rows[0]); cw = width // nc
    x = (f'<hp:tbl id="{nid()}" zOrder="0" numberingType="TABLE" textWrap="TOP_AND_BOTTOM" textFlow="BOTH_SIDES" lock="0" '
         f'dropcapstyle="None" pageBreak="CELL" repeatHeader="0" rowCnt="{len(rows)}" colCnt="{nc}" cellSpacing="0" borderFillIDRef="3" noAdjust="0">'
         + SZ.format(w=cw * nc, h=height * len(rows)) + pos(inline)
         + '<hp:outMargin left="141" right="141" top="141" bottom="141"/><hp:inMargin left="510" right="510" top="141" bottom="141"/>')
    for r, row in enumerate(rows):
        x += "<hp:tr>"
        for c, cell in enumerate(row):
            body = "".join(cell) if isinstance(cell, list) else p(cell)
            x += (f'<hp:tc name="" header="0" hasMargin="0" protect="0" editable="0" dirty="0" borderFillIDRef="3">'
                  '<hp:subList id="" textDirection="HORIZONTAL" lineWrap="BREAK" vertAlign="CENTER" linkListIDRef="0" linkListNextIDRef="0" '
                  f'textWidth="0" textHeight="0" hasTextRef="0" hasNumRef="0">{body}</hp:subList><hp:cellAddr colAddr="{c}" rowAddr="{r}"/>'
                  f'<hp:cellSpan colSpan="1" rowSpan="1"/><hp:cellSz width="{cw}" height="{height}"/>'
                  '<hp:cellMargin left="510" right="510" top="141" bottom="141"/></hp:tc>')
        x += "</hp:tr>"
    return x + "</hp:tbl>"

def picture(*, inline, w=24000, h=16000):
    return (f'<hp:pic id="{nid()}" zOrder="1" numberingType="PICTURE" textWrap="TOP_AND_BOTTOM" textFlow="BOTH_SIDES" lock="0" dropcapstyle="None" '
            f'href="" groupLevel="0" instid="{nid()}" reverse="0"><hp:offset x="0" y="0"/><hp:orgSz width="{w}" height="{h}"/><hp:curSz width="{w}" height="{h}"/>'
            f'<hp:flip horizontal="0" vertical="0"/><hp:rotationInfo angle="0" centerX="{w//2}" centerY="{h//2}" rotateimage="1"/><hp:renderingInfo>'
            + "".join(f'<hc:{m} e1="1" e2="0" e3="0" e4="0" e5="1" e6="0"/>' for m in ("transMatrix", "scaMatrix", "rotMatrix"))
            + '</hp:renderingInfo><hc:img binaryItemIDRef="image1" bright="0" contrast="0" effect="REAL_PIC" alpha="0"/>'
            f'<hp:imgRect><hc:pt0 x="0" y="0"/><hc:pt1 x="{w}" y="0"/><hc:pt2 x="{w}" y="{h}"/><hc:pt3 x="0" y="{h}"/></hp:imgRect>'
            f'<hp:imgClip left="0" right="{120*75}" top="0" bottom="{80*75}"/><hp:inMargin left="0" right="0" top="0" bottom="0"/>'
            f'<hp:imgDim dimwidth="{120*75}" dimheight="{80*75}"/><hp:effects/>' + SZ.format(w=w, h=h) + pos(inline)
            + '<hp:outMargin left="0" right="0" top="0" bottom="0"/><hp:shapeComment>tvdev</hp:shapeComment></hp:pic>')

def field(name, guide, value):
    fid = nid(); n = len(guide)
    cmd = f"Clickhere:set:{n + 43}:Direction:wstring:{n}:{guide} HelpState:wstring:0:  "
    return (f'<hp:run charPrIDRef="0"><hp:ctrl><hp:fieldBegin id="{fid}" type="CLICK_HERE" name="{name}" editable="1" dirty="1" zorder="-1" fieldid="627272811">'
            f'<hp:parameters cnt="3" name=""><hp:integerParam name="Prop">9</hp:integerParam><hp:stringParam name="Command" xml:space="preserve">{cmd}</hp:stringParam>'
            f'<hp:stringParam name="Direction">{guide}</hp:stringParam></hp:parameters></hp:fieldBegin></hp:ctrl><hp:t>{value}</hp:t>'
            f'<hp:ctrl><hp:fieldEnd beginIDRef="{fid}" fieldid="627272811"/></hp:ctrl><hp:t/></hp:run>')

LONG = ("동해 물과 백두산이 마르고 닳도록 하느님이 보우하사 우리나라 만세 무궁화 삼천리 화려 강산 대한 사람 대한으로 길이 보전하세 "
        "남산 위에 저 소나무 철갑을 두른 듯 바람 서리 불변함은 우리 기상일세 ")
CELL = "칸 안의 긴 글이 여러 줄로 나뉘도록 넉넉하게 적어 둔 시험용 문장입니다 끝"
T33 = [["하나 둘 셋", "사과", ""], [CELL, "abc ABC", "둘째 줄"], ["셋째 줄", "가운데", "마지막 칸"]]
FORM = [["성명", ""], ["주소", ""], ["연락처", ""], ["신청 내용", ""], ["비고", ""]]

def docs():
    yield "body", [p("가나다 ABC abc 123"), p("사과 바나나 사과 포도 사과"), p("가가가"), p(), p(LONG * 4),
                   p("다음 문단입니다 검사용"), p("굵고 빨간 가운데 글", char=7, para=20), p("마지막 문단")]
    yield "pages", [p(f"{i}쪽 첫 문단입니다" if j == 0 else f"{i}쪽 {j + 1}번째 문단", brk=i > 1 and j == 0) for i in range(1, 9) for j in range(4)]
    yield "onepage", [p(f"{i}번째 줄") for i in range(1, 40)]
    yield "flow", [p(f"{i}번째 줄 흐르는 글") for i in range(1, 91)]
    yield "longp", [p("앞 문단"), p(LONG * 22), p("뒤 문단")]
    yield "table", [p("표 위 문단"), p(extra=table(T33)), p("표 아래 문단"), p("본문 끝")]
    yield "tableonly", [p(extra=table(FORM))]
    yield "tablefirst", [p(extra=table([["사과 칸", "둘"], ["셋", "넷"]])), p("사과 바나나 사과 포도 사과"), p("끝 문단")]
    yield "nested", [p("겉 문단"), p(extra=table([["바깥 칸", [p("안쪽 표 앞"), p(extra=table([["속 하나", "속 둘"]], width=16000))]], ["아래", "끝"]])), p("뒤 문단")]
    yield "float", [p("앞 문단"), p("떠 있는 표가 붙은 문단입니다", extra=table([["표 글", "둘"], ["셋", "넷"]], inline=False)),
                    p("가운데 문단"), p("그림이 붙은 문단입니다", extra=picture(inline=False)), p("뒤 문단")]
    yield "picpage", [p("첫 쪽 글"), p(extra=picture(inline=True), brk=True), p("셋째 쪽 글", brk=True)]
    yield "field", [p("누름틀 앞 문단"),
                    f'<hp:p id="{nid()}" paraPrIDRef="0" styleIDRef="0" pageBreak="0" columnBreak="0" merged="0">{field("성명", "이름을 넣으십시오", "홍길동")}<hp:linesegarray></hp:linesegarray></hp:p>',
                    f'<hp:p id="{nid()}" paraPrIDRef="0" styleIDRef="0" pageBreak="0" columnBreak="0" merged="0">{field("부서", "부서를 넣으십시오", "총무과")}<hp:linesegarray></hp:linesegarray></hp:p>',
                    p("필드 밖 문단"), p(extra=table([["칸 하나", ""], ["셋", "넷"]])), p("끝")]

CALC = [["이름", "점수", "금액"], ["나나", "30", "1000"], ["가가", "10", "2000"], ["다다", "20", "3000"], ["합계", "", ""]]
def more():
    """5~7단계(성능평가) 문서."""
    yield "calc", [p("표 위 문단"), p(extra=table(CALC)), p("표 아래 문단"), p("본문 끝")]
    yield "lines", [p("제목 문단"), p("이름,나이,도시"), p("홍길동,30,서울"), p("김철수,25,부산"), p("숫자 10 20 30 끝"), p("大韓民國 만세"), p("전화 010-1234-5678 과 02-333-4444"), p("끝")]

def write_files(out):
    """가져오기·병합·그림 파일."""
    w = lambda n, d: open(f"{out}/{n}", "wb").write(d if isinstance(d, bytes) else d.encode())
    w("test.png", png(400, 300)); w("other.png", png(300, 300, (200, 60, 40))); w("large.png", png(2400, 1800, (90, 160, 90)))
    w("import.txt", "가져온 첫 줄\n둘째 줄 Hello\n셋째 줄\n"); w("import949.txt", "옛 한글 글\n둘째".encode("cp949"))
    w("merge.csv", "성명,부서\n김하나,총무과\n이둘,기획과\n박셋,감사과\n")

def main(out):
    os.makedirs(out, exist_ok=True)
    src = zipfile.ZipFile(f"{HERE}/base/fields.hwpx")
    parts = {n: src.read(n) for n in src.namelist()}
    sec, head, opf = (parts[f"Contents/{n}"].decode() for n in ("section0.xml", "header.xml", "content.hpf"))
    start = sec[:sec.index("<hp:p ")]
    secpr = re.search(r'<hp:run charPrIDRef="0"><hp:secPr.*?</hp:secPr><hp:ctrl><hp:colPr[^>]*/></hp:ctrl></hp:run>', sec, re.S)[0]
    # 테두리가 있는 표, 굵고 빨간 글자, 가운데 정렬 문단을 더한다.
    bf = re.search(r'<hh:borderFill id="1".*?</hh:borderFill>', head, re.S)[0].replace('id="1"', 'id="3"')
    bf = re.sub(r'(<hh:(?:left|right|top|bottom)Border type=)"NONE"', r'\1"SOLID"', bf)
    head = head.replace('<hh:borderFills itemCnt="2">', '<hh:borderFills itemCnt="3">').replace("</hh:borderFills>", bf + "</hh:borderFills>")
    cp = re.search(r'<hh:charPr id="0".*?</hh:charPr>', head, re.S)[0].replace('id="0"', 'id="7"', 1).replace('textColor="#000000"', 'textColor="#FF0000"')
    cp = cp.replace("<hh:underline ", "<hh:bold/><hh:underline ")
    head = head.replace('<hh:charProperties itemCnt="7"', '<hh:charProperties itemCnt="8"').replace("</hh:charProperties>", cp + "</hh:charProperties>")
    pp = re.search(r'<hh:paraPr id="0".*?</hh:paraPr>', head, re.S)[0].replace('id="0"', 'id="20"', 1).replace('horizontal="JUSTIFY"', 'horizontal="CENTER"')
    pp = pp.replace('type="PERCENT" value="160"', 'type="PERCENT" value="200"')
    n = int(re.search(r'<hh:paraProperties itemCnt="(\d+)"', head)[1]); assert n == 20, n
    head = head.replace('<hh:paraProperties itemCnt="20"', '<hh:paraProperties itemCnt="21"').replace("</hh:paraProperties>", pp + "</hh:paraProperties>")
    opf = opf.replace('<opf:item id="section0"', '<opf:item id="image1" href="BinData/image1.png" media-type="image/png" isEmbeded="1"/><opf:item id="section0"')
    write_files(out)
    for name, paras in [*docs(), *more()]:
        first = paras[0].replace('merged="0">', f'merged="0">{secpr}', 1)
        body = start + first + "".join(paras[1:]) + "</hs:sec>"
        files = dict(parts)
        files.update({"Contents/section0.xml": body.encode(), "Contents/header.xml": head.encode(), "Contents/content.hpf": opf.encode(),
                      "BinData/image1.png": png(), "Preview/PrvText.txt": name.encode()})
        with zipfile.ZipFile(f"{out}/{name}.hwpx", "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr(zipfile.ZipInfo("mimetype"), files.pop("mimetype"), zipfile.ZIP_STORED)
            for k, v in files.items():
                z.writestr(k, v)
        print(name, len(body))

if __name__ == "__main__":
    main(sys.argv[1])
