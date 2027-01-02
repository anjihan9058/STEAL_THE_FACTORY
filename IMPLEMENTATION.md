# 구현 대응표

기획서(`STEAL_THE_FACTORY_MASTER.md` v1.0)의 요구사항을 파일과 테스트에 연결한 표입니다. ID는 `R절번호-순번`입니다.
T01–T30 결과와 실측값은 [docs/QA_RESULTS.md](docs/QA_RESULTS.md)에 있습니다.

## 상태 요약

| 구분 | 상태 |
|---|---|
| 게임 기능 01–24절 | 코드와 콘텐츠를 모두 넣었습니다. 빠진 기능은 없습니다 |
| 자동 테스트 | 185개 통과, 실패 0개 (`docs/logs/check.txt`) |
| 실제 Roblox Studio 실행 | 하지 않았습니다. 이 작업 환경에는 Studio가 없습니다. 절차는 [tests/studio/README.md](tests/studio/README.md) |
| 실제 기기 성능(T23의 30분 측정) | 하지 않았습니다. 기록 스크립트를 `tests/studio`에 넣었습니다 |
| 소유자 계정 작업 | [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md). 상품·사운드·메시 ID는 모두 0(미등록)입니다 |
| CC0 외부 에셋 | 반복 환경 모듈 24개 중 16개(67%)의 교체용 파일을 준비했습니다. 소유자가 올리기 전이라 지금 화면에는 직접 만든 모델이 나옵니다 ([자산 대장](docs/ASSET_REGISTER.md)) |

이어서 작업할 때의 다음 순서는 Studio 점검 → 기기 측정 → 상품·사운드 등록입니다. 실패 중인 테스트는 없습니다.

## 실행 구조

서버 규칙은 Roblox를 모르는 `src/server/Kernel.luau`에 모여 있고 시계, 난수, 저장소, 결제, 통신, 캐릭터를 포트로 받습니다.
`src/server/Bootstrap.server.luau`가 실제 Roblox 기능을 포트에 연결합니다. 테스트는 같은 커널과 같은 시작 스크립트를
`tests/harness`의 가상 시간과 모의 엔진에서 돌립니다.

| 층 | 위치 |
|---|---|
| 공용 설정·콘텐츠·수식 | `src/shared` (가격·시간·거리는 `Config.luau` 한 곳) |
| 순수 판정 | `src/server/StateMachines`, `src/server/Domain` |
| 서비스 | `src/server/Services` |
| 저장 | `src/server/Persistence` |
| Roblox 연결과 모의 연결 | `src/server/Adapters` |
| 모델과 지도 | `src/assets` |
| 화면 | `src/client` |

## 요구사항 대응

`play_*`는 실제 시작 스크립트로 서버와 화면을 함께 돌리는 테스트입니다. 테스트 파일은 `tests/unit`과 `tests/integration`에 있습니다.

### 01–04 경험, 지도, 중앙 쟁탈, 보상

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R01-1 | 실제 유저 8명, 빈 자리는 NPC, 중도 참가 | `PlotService`, `BotService`, `Kernel` | rounds T02, T03 |
| R01-2 | 공장에 도착한 재산은 탈취 불가 | `ItemOps`에 타인 이전 경로 없음, 거래만 `TradeService` | trade, network |
| R01-3 | 각자의 10칸 보존, 막타로 가로채기 불가 | `CaptureMachine` | capture T05, "the document example" |
| R01-4 | 성장으로 PvP 능력치 구매 불가 | `CombatService`가 프로필을 읽지 않음 | commerce T27 |
| R01-5 | 무과금으로 전 생산자·조합 접근 | `CraftOps`, `GrowthOps` | progress "growth path", economy T13 |
| R01-6 | 수치는 한 모듈 | `Config.luau`, `Balance.luau` | catalog, economy |
| R01-7 | 첫 90초 안내, 중복 수령 방지 | `Hud/Tutorial`, `NodeService` 연습 레버 | progress T11·"first minute", play_phone |
| R02-1 | 원형 지도, 8부지, 8레일, 제단, 거점, 엄폐물 | `WorldLayout`, `WorldBuilder` | play_world T01 |
| R02-2 | 이동 속도, 충돌, 귀환, 부활 지점 | `MovementService`, `RobloxPlatform`, `CombatService` | combat recall, network "impossible movement" |
| R02-3 | 거점 45° 회전 | `NodeService`, `RobloxWorld` | events "auxiliary nodes" |
| R03-1 | Sleep→Preview→Contest→Resolve→Delivery→Reset | `RoundService` | rounds "sleep", T05, T06 |
| R03-2 | 1초 홀드, 0.5초 무응답 취소, 거리·높이 | `HoldTracker`, `CaptureService`, `Input/HoldController` | capture, network T22 |
| R03-3 | 동시 완료, 2초 보호, 링 이탈 유예 | `CaptureMachine` | capture T04 |
| R03-4 | 서버 정지분 일시 정지 | `CaptureMachine.step` | capture "a server stall" |
| R03-5 | 초당 5회 전송과 즉시 전송, 중도 참가 정보 | `BroadcastService` | network, rounds |
| R04-1 | 유효 참여 판정과 순위 조각 | `CaptureService`, `RewardRules` | rounds "shards" |
| R04-2 | 제작 비용과 귀속 | `CraftOps`, `Config` | economy, progress |
| R04-3 | 새 방 첫 2회 표, 전설 이상 10분 3개 | `PrizeRules`, `RewardService` | catalog T10, events T29 |
| R04-4 | 수령함, 이탈 후 지급, 30초 복귀 | `ItemOps`, `RewardService`, `RoundService` | rounds T14, "a quick return" |
| R04-5 | 확률·속성 도감 공개 | `Screens/Dex`, `World/BoardView` | play_phone |

### 05–07 전투, 독점 방지, NPC

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R05-1 | 배트와 무기 20종, 추첨 50/40/10 | `Catalogs/Weapons`, `CombatService` | combat T08, T09, catalog |
| R05-2 | 면역 2.5초, 밀림 55 상한 | `StatusService` | combat T08 |
| R05-3 | 벽, 안전지대, 조준 보조 8° | `CombatService`, `Input/InputController` | combat T09 |
| R05-4 | 바닥 예고, 피해 숫자 없음 | `Effects/CombatView`, `Effects/Fx` | play_events |
| R06-1 | 왕관, 현상금, 일일 한도 | `CrownService` | events "crowns and bounty" |
| R06-2 | 연패 3·5·10 보조 | `StreakService` | events "losing streak" |
| R06-3 | 고의 탈락, 교대 승리, 반복 송금 기록. 현상금과 거래를 그 두 사람 사이에서만 따로 30분 멈춤. 제재 없음 | `PatternService`, `CrownService` | events "falling on purpose", trade "quick repeated transfers" |
| R06-4 | 계속 밀리는 사람에게 거점과 바위 안내 | `PatternService`, `Hud/Tutorial.lead` | events "falling on purpose", play_world "labelled as an example" |
| R07-1 | NPC 수와 중앙 상한 표 | `BotService`, `Config.Bots` | rounds "robots fill" |
| R07-2 | 성격, 반응, 조준 편차, 경로 | `BotBrain`, `Nav`, `BotBody` | 시뮬레이션 |
| R07-3 | 회수전 8초 | `RoundService`, `CaptureMachine` | rounds T07, capture T07 |
| R07-4 | 교체 시 generation 폐기 | `PlotService`, `Kernel` | rounds T03 |
| R07-5 | BOT 표시와 인원 표기 분리 | `World/ActorView`, `Hud/Hud` | play_* 화면 검사 |

### 08–11 경제, 도감, 성장, 거래

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R08-1 | 통화, 슬롯, 효율, 창고, 재활용, 연구 상점 | `GrowthOps`, `ItemOps`, `Balance` | catalog "price tables", economy |
| R08-2 | 0.001C 정산, 10조 상한, 오프라인 10%·8시간 | `EconomyService`, `Balance` | economy T12, progress T11 |
| R08-3 | 공장 8단계, 환생 10단계, 외관 소모처 | `GrowthOps`, `Decor`, `Cosmetics` | economy "rebirth", play_phone |
| R08-4 | 손실 조작 확인창, 마지막 수익원 보존 | `Screens/Storage`, `Screens/Research`, `ItemOps` | economy "last producer" |
| R08-5 | 돈과 수집 가운데 무엇이 성장을 막는지 1분마다 기록 | `EconomyService.growthWall` | progress "each minute the log says" |
| R09-1 | 생산자 60종과 생산물 60종 | `Catalogs/Producers`(기획서에서 자동 생성), `assets/Producers`, `assets/Products` | catalog T10, models |
| R09-2 | 확률표와 대기 상한 | `PrizeRules` | catalog T10 |
| R10-1 | 별 진화, 변이 8종, 확정 연구 | `CraftOps` | economy T13, "mutation research" |
| R10-2 | 특수 조합 7종과 연출 | `Recipes`, `CraftOps`, `Effects/Special` | economy T13, play_events |
| R11-1 | 1대1 교환 조건, 이중 확인, 5초 검토 | `TradeService`, `Screens/Trade` | trade |
| R11-2 | 거래 저널과 단계별 복구 | `TradeJournal`, `TradeService` | trade T18 (강제 종료 10지점) |

### 12–15 거점, 이벤트, 아레나, 시즌, 화면

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R12-1 | 경제·장비·연구 거점과 한도 | `NodeMachine`, `NodeService` | capture, events |
| R12-2 | 5분 간격 이벤트 6종 | `EventService`, `RoundService` | events T16 |
| R12-3 | 월드 보스 | `BossMachine`, `World/CenterView` | events "raid", play_events |
| R13-1 | 편성, 상성, 결정론적 전투, 보상 | `ArenaSim`, `ArenaService`, `Screens/Arena` | arena T17 |
| R14-1 | 28일 시즌, 일일·주간 목표, 장식 12단계 | `SeasonService`, `GrowthOps`, `Screens/Season` | progress T26 |
| R14-2 | 월간 랭킹 세 부문, 사람만 | `SeasonService`, `Controllers/Rankings` | progress T26 |
| R15-1 | 모바일 가로 HUD, 세로 축소형, 안전 영역 | `Hud/Stage`, `Hud/Hud` | play_phone, play_portrait, play_small |
| R15-2 | 키보드·패드·터치, 탭 시작 옵션 | `Input/*` | play_world T24 |
| R15-3 | 한국어·영어 750여 문구 | `LocaleText`, `src/localization/STF.csv` | text |
| R15-4 | 효과음 10개, 음량 3종, 자막 | `Controllers/SoundController`, `tools/audio` | play_world T25 |
| R15-5 | 흔들림 끄기, 광량, 큰 글자, 색 이외 식별 | `Accessibility/Prefs`, `Screens/Settings`, `Ui/Glyph` | play_small, play_world T24 |

### 16–20 미술, 제작 도구, 서버, 저장, 운영

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R16-1 | 팔레트, 핵심 모델, 67종의 고유 형태와 동작 | `src/assets` | models |
| R16-2 | 시작 카메라, 부지·레일 연출 | `CameraController`, `World/PlotView` | play_phone |
| R16-3 | 첫 안내 동안 하늘에 뜨는 우주 고래와 "전시 예시" 표시 | `World/CenterView.showExample` | play_world "labelled as an example" |
| R17-1 | 자산 대장과 권리 기록 | `AssetManifest`, `art/licenses` | `tools/catalog/registers.luau` |
| R17-2 | Blender 팔레트·원점·LOD·삼각형 보고서·4stud 큐브 | `tools/blender` | `build_all.py`가 내보낸 뒤 다시 불러와 비교 |
| R17-3 | 거리별 단순화, 생산물 48개, 저사양 입자 1/3 | `World/Animator`, `Effects/Products`, `Effects/Fx` | play_world T23(개수만) |
| R17-4 | ID가 없을 때 절차형 대체 | `AssetAdapters` | play_world T25 |
| R17-5 | 검수한 CC0 모듈로 조립한 환경 모델 16개 | `tools/blender/build_kit.py`, `art/source/quaternius_scifi` | play_world T25 "prepared CC0 models" |
| R18-1 | Rojo 구조와 서비스 분리 | `default.project.json` | 빌드 |
| R18-2 | 통신 계약, 속도 제한, 이상값 거절 | `Remotes`, `RateLimiter`, `MovementService` | network |
| R19-1 | 임대, 직렬 큐, 재시도, 스키마(이전 버전 3종은 `tests/fixtures`) | `ProfileStore`, `ProfileSchema` | persistence T19 |
| R19-2 | 라운드 저널과 중복 방지 | `RoundJournal`, `RewardService` | rounds T14 |
| R19-3 | 종료 저장과 예산 | `Kernel.shutdown`, `SessionService` | progress T28 |
| R20-1 | 운영 스위치, 범위 검사, 판 경계 적용 | `FlagService`, `ServerConfig` | rounds, progress |
| R20-2 | 비공개 연습 서버는 저장하지 않음 | `Kernel`, `CommerceService` | commerce "practice servers" |
| R20-3 | 시뮬레이션 2시드 × 1·2·4·8인 × 10,000판 | `tests/simulations` | `docs/simulation/*.csv` |

### 21–26 상점, 유입, 분석, 운영, 인수

| ID | 요구 | 구현 | 테스트 |
|---|---|---|---|
| R21-1 | 외형 상품 8개, 수치 판매 없음 | `Skus`, `CommerceService`, `Screens/Shop`, `Screens/Look` | commerce T27 |
| R21-2 | 영수증 한 번만 적용, 이용권 별도 사용 | `CommerceService` | commerce T20 |
| R21-3 | 가격 추정 표시 없음, 조회 실패 처리 | `RobloxCommerce`, `Screens/Shop` | commerce T21 |
| R21-4 | 라이브에서 모의 결제·QA 차단 | `MockCommerce`, `QaService`, `ServerConfig.environment` | commerce T30 |
| R22-1 | 소개 문구와 장면 목록 | [docs/STORE_COPY.md](docs/STORE_COPY.md) | 해당 없음 |
| R23-1 | 분석 이벤트 표, 개인정보 제외 | `Metrics/AnalyticsService`, `RobloxAnalytics` | network, commerce |
| R23-2 | 서버 단위 실험 | `ServerConfig.Experiments`, `FlagService` | progress |
| R24-1 | 점검 공지와 중단 순서 | `OpsService` | progress "planned maintenance" |
| R24-2 | 28일 주간 강조(홈과 상점 맨 앞) | `Config.Season.Themes`, `Screens/Home`, `Screens/Shop` | play_world "each week of the season" |
| R25 | T01–T30 | [docs/QA_RESULTS.md](docs/QA_RESULTS.md) | |
| R26 | 소유자 작업 분리 | [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md) | |

## 기획서에 답이 없어 정한 것

바꾸고 싶은 항목은 표시한 위치의 값만 고치면 됩니다.

**판정과 보상**
- 승자가 없거나 회수전에 실패하면 순위를 한 칸씩 당깁니다. 사람 1위가 조각 5개, 그다음이 3, 2, 2, 1개입니다.
- 모두 획득에서 k명이 완주하면 나머지는 k+1위부터 시작하고, 가장 높은 사람은 조각 5개입니다.
- 승자는 점령 시간이 짧아도 유효 참여로 봅니다.
- 보조 거점은 첫 홀드부터 12초를 셉니다. 아무도 연결하지 못하면 다시 열립니다.
- 첫 두 판의 추첨은 대기 상한 횟수를 바꾸지 않습니다.
- 전설 이상 10분 3개 제한은 결과를 확정하는 순간에 계산합니다.

**경제**
- 시작품, 연습품, 직접 제조품과 그것으로 진화한 개체는 재활용 연구가루가 0입니다.
- 특수 조합은 표의 1성 재료 세 종을 하나씩 씁니다.
- 잔액은 정수 코인과 1/1000 코인 두 칸에 나눠 저장합니다. 기획서의 `coinsMilli` 한 칸은 10조 C에서 정밀도가 깨집니다.

**전투와 로봇**
- 로봇은 판 시작 2–5초 뒤 출발하고, 사람이 전투장에 들어오기 전에는 반경 20에서 기다립니다.
- 같은 사람을 연속 공격할 때의 −35점은 1초가 지나면 사라집니다.
- 한 번 맞거나 잠겨도 버튼을 누르고 있으면 새 1초를 자동으로 다시 셉니다.
- 거대화는 몸 대신 장갑과 헬멧을 크게 보여 줍니다. 피격 범위는 그대로입니다.
- 보스 광선은 서로 반대 방향인 두 줄이 90°씩 회전합니다.
- 터치와 패드에서 보스 공구는 중앙을 자동으로 겨눕니다.

**운영**
- 시즌 시작 시각은 2027-01-01 00:00 UTC입니다 (`Config.Season.EpochUtc`).
- 등록하지 않은 공개 장소는 라이브로 취급합니다. 설정을 빠뜨려도 테스트 도구가 열리지 않습니다.
- 비공개 연습 서버는 구매를 막고, 들어온 영수증은 처리하지 않고 공개 서버로 미룹니다.
- 거래 차단 목록은 그 서버에 있는 동안만 유지됩니다.
- 키보드 Esc는 Roblox 기본 메뉴도 엽니다. 그래서 Backspace를 뒤로 가기에 추가했습니다.
