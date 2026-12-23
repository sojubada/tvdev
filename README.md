# tvdev — 애플TV 앱 개발·시험 환경

맥이나 Xcode 없이 애플TV 앱을 빌드하고, 시뮬레이터에 설치·실행해 리모컨 조작까지 시험합니다.

| 단계 | 어디서 | 하는 일 |
|---|---|---|
| 사전 점검 | 리눅스 작업 공간 | Swift 문법, tvOS에 없는 API, 막힌 저장 경로, 워크플로 검사 |
| 시뮬레이터 시험 | GitHub `macos-15`, Xcode 16.4 | 빌드 → 설치 → 실행 → 리모컨 시나리오 → 화면·로그·크래시·메모리 점검표 |
| 실기기용 빌드 | 같은 러너 | `.tipa` 생성, 서명, 플랫폼·최소 OS(16.6 이하)·권한 검사 |
| 실기기 설치 | Apple TV + TrollStore | 릴리즈 주소로 설치 |

## 명령

    python3 tools/tvdev.py doctor                      # 환경 점검
    python3 tools/tvdev.py new 앱이름 --dest sample    # 새 앱 뼈대
    python3 tools/tvdev.py check 폴더                  # 올리기 전 점검
    python3 tools/tvdev.py run tvlab --repo 소유자/저장소   # 러너에서 빌드·시험하고 결과 받기
    python3 tools/tvdev.py inspect 파일.tipa           # 설치 파일 검사

GitHub의 Actions → tvdev → Run workflow 로도 실행됩니다. `release`를 켤 때만 공개 릴리즈가 만들어집니다.

## 앱 등록

`apps/이름.json` 하나면 됩니다. `repo`를 쓰면 다른 공개 저장소의 앱을 그 저장소를 고치지 않고 시험합니다.

## 시험 시나리오

`scenarios/*.json`에 한 줄이 한 단계입니다.
`press`(up/down/left/right/select/menu/playPause/home) · `times` · `hold` · `waitFor` · `gone` · `focus`(`*`는 아무 곳)
· `shot`(화면 저장) · `background`(초) · `relaunch` · `random`(무작위 입력 횟수) · `state`(`exited`) · `wait` · `timeout`

## 한계

- 시뮬레이터는 TrollStore 권한, JIT, 메모리 강제 종료, 실제 블루투스, GPU 성능을 재현하지 않습니다. 실기기 확인이 필요합니다.
- 기준은 tvOS 16.6 호환입니다. 시뮬레이터 기본값은 16.4이고, `runtime`에 `latest`를 넣으면 러너의 최신 tvOS로 시험합니다.
- 설치 파일의 최소 OS가 16.6보다 높으면 검사가 실패합니다.
- 엔진(.a)을 쓰는 앱은 `prebuild/`에 시뮬레이터용 빌드 스크립트가 있어야 합니다. 한 번 빌드하면 캐시를 다시 씁니다.
