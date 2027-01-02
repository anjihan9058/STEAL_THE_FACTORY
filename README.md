# STEAL_THE_FACTORY

Steal the Factory! / 공장을 빼앗아라. 최대 8명이 중앙 레버를 놓고 겨루는 Roblox 개인전입니다.
합산 10초를 버티면 생산자가 내 레일을 타고 날아오고, 밀려나도 모은 칸은 남습니다. 빈자리는 BOT 표시가 있는 연습 로봇이 채웁니다.

기획서는 `STEAL_THE_FACTORY_MASTER.md` v1.0이고, 요구사항별 구현 위치는 [IMPLEMENTATION.md](IMPLEMENTATION.md)에 있습니다.

## 바로 열어 보기

```sh
./build.sh          # Windows: .\build.ps1
```

만들어진 `StealTheFactory.rbxlx`를 Roblox Studio에서 열고 재생하면 됩니다. 계정 설정, API 키, 외부 에셋이 없어도 동작합니다.
공개하지 않은 장소에서는 저장이 임시 메모리에만 남습니다. 공개하려면 [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md)를 따르세요.

Studio에 실시간으로 맞추면서 고치려면 Rojo 플러그인을 설치하고 `rojo serve default.project.json`을 실행합니다.

## 도구

| 도구 | 확인한 버전 | 쓰는 곳 |
|---|---|---|
| Rojo | 7.8.1 | 빌드, 동기화 |
| Lune | 0.11.2 | 테스트, 시뮬레이션, 생성 스크립트 |
| luau-lsp | 1.71.0 | 타입 검사 |
| selene | 0.33.0 | 정적 검사 |
| StyLua | 2.7.0 | 서식 |
| Python 3.13 + `bpy` 5.3.1 | | 메시 내보내기 (선택) |
| Node 22 + three 0.188 + Playwright | | 화면 그림 만들기 (선택) |

위 다섯 개는 `rokit.toml`에 고정했습니다. [Rokit](https://github.com/rojo-rbx/rokit)이 있으면 `rokit install` 한 번으로 설치됩니다.

## 검사

```sh
./test.sh                                     # 타입, 정적 검사, 서식, 빌드, 전체 테스트 (Windows: .\test.ps1)
lune run tests/spec integration/rounds        # 테스트 파일 하나
lune run tests/simulations/run                # 통계 시뮬레이션 8만 판
lune run tools/build/screens phone ko         # 실제 시작 스크립트로 화면을 재생
```

타입 검사는 처음 한 번 Roblox 형식 정의를 내려받습니다. 결과와 실측값은 [docs/QA_RESULTS.md](docs/QA_RESULTS.md)에 있습니다.
테스트는 Roblox를 흉내 낸 환경에서 돕니다. 실제 Studio와 기기에서 할 점검은 [tests/studio/README.md](tests/studio/README.md)에 따로 적었습니다.

## 기존 프로젝트에 넣기

새 장소라면 빌드한 파일을 그대로 쓰면 됩니다. 이미 만든 장소에 합칠 때는 다음 순서를 따르세요.

1. 먼저 장소를 복사해 사본에서 시험합니다.
2. 아래 이름을 이미 쓰고 있는지 봅니다. 같은 이름이 있으면 Rojo가 그 안을 이 저장소의 내용으로 바꿉니다.

   | 위치 | 이름 |
   |---|---|
   | ReplicatedStorage | `Shared`, `Prefabs`, `STFLocalization` |
   | ServerScriptService | `STFServer` |
   | ServerStorage | `STFPrivate` |
   | StarterPlayer.StarterPlayerScripts | `STFClient` |
   | Workspace (실행 중에 생성) | `STF` |

3. 겹치면 `default.project.json`의 왼쪽 이름을 바꾸지 말고 기존 쪽 이름을 바꿉니다. 코드가 위 이름으로 서로를 찾습니다.
4. 사본을 연 Studio에서 `rojo serve`에 연결합니다. 목록에 없는 기존 인스턴스는 그대로 남습니다.
5. 지도는 `Workspace.STF` 안에만 만들어집니다. 같은 이름의 다른 물건이 있으면 지우지 않고 `STF_Original`로 이름만 바꿉니다.
6. 중앙이 (0,0,0)이고 반경 약 150을 씁니다. 기존 지도가 그 자리에 있으면 옮기거나 별도 장소로 나누세요.

함께 바뀌는 설정도 있습니다.

- `Players.CharacterAutoLoads`가 꺼집니다. 저장 데이터를 읽은 뒤 서버가 캐릭터를 부릅니다. 기존 스폰 스크립트와 함께 쓸 수 없습니다.
- `Workspace.StreamingEnabled`가 꺼지고 걷기 속도 18, 점프 높이 7로 고정됩니다.
- `MarketplaceService.ProcessReceipt`는 게임 전체에서 한 곳만 쓸 수 있습니다. 기존 상품이 있으면 `src/server/Services/CommerceService.luau`에 합쳐야 합니다.

## 폴더

| 폴더 | 내용 |
|---|---|
| `src/shared` | 수치(`Config.luau`), 생산자·무기·조합 표, 수식, 문구 |
| `src/server` | 서버 규칙과 저장, 결제, 로봇. `Kernel.luau`가 모두 묶습니다 |
| `src/client` | 화면, 입력, 카메라, 연출 |
| `src/assets` | 생산자 67종, 무기, 지도를 만드는 모델 코드 |
| `tests` | 단위·통합 테스트, 시뮬레이션, Studio용 점검 |
| `tools` | 빌드, 카탈로그 생성, Blender, 효과음, 운영 스위치 |
| `art` | 모델·효과음 원본과 내보낸 파일, 권리 기록 |
| `docs` | 아래 문서 |

값을 바꿀 때는 `src/shared/Config.luau` 한 곳만 고치면 됩니다.

## 문서

- [IMPLEMENTATION.md](IMPLEMENTATION.md): 요구사항, 구현 위치, 테스트 대응표와 직접 정한 규칙
- [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md): 공개 전에 소유자가 할 일
- [docs/QA_RESULTS.md](docs/QA_RESULTS.md): 인수 테스트 T01–T30 결과와 남은 확인
- [docs/RECOVERY.md](docs/RECOVERY.md): 장애 대응과 되돌리기
- [docs/ECONOMY.md](docs/ECONOMY.md): 경제와 시뮬레이션 결과
- [docs/ASSET_REGISTER.md](docs/ASSET_REGISTER.md): 자산 목록과 권리
- [docs/STORE_COPY.md](docs/STORE_COPY.md): 소개 문구와 썸네일 장면

## 남은 제약

- 실제 Roblox Studio와 기기에서는 아직 실행하지 않았습니다. 성능(30FPS 목표)도 측정하지 않았습니다.
- 상품 8개, 효과음 10개의 ID는 비어 있습니다. 등록 전에는 상점 구매가 꺼져 있고 소리 대신 자막이 나옵니다.
- CC0 팩으로 조립한 환경 모델 16개는 파일만 준비되어 있습니다. 소유자가 올려 승인하기 전에는 직접 만든 모델이 나옵니다.
