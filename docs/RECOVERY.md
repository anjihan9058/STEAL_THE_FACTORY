# 장애 대응과 되돌리기

원칙은 세 가지입니다. 먼저 **새 일을 막고**, 기록을 보존하고, 기록에 있는 것만 다시 처리합니다.
원장에 없는 보상을 추측해서 주지 않고, 정상 재산을 한꺼번에 초기화하지 않습니다.

스위치를 바꾸는 방법은 [OWNER_SETUP.md](OWNER_SETUP.md) 6번에 있습니다.

## 저장되는 기록

| 키 | 저장소 | 내용 | 지워지는 때 |
|---|---|---|---|
| `u:<userId>` | `stf_live` | 프로필, 적용한 보상 표식, 영수증, 임대 | 지우지 않음 |
| `round:<jobId>:<판번호>` | `stf_live` | 확정된 한 판의 지급 목록 | 모든 사람이 받은 뒤 자동 삭제 |
| `trade:<거래ID>` | `stf_live` | 거래의 단 하나의 결정 | 지우지 않음 |
| `flags` | `stf_live_ops` | 운영 스위치 | 지우지 않음 |

Creator Dashboard의 Configurations > Data stores manager에서 값과 이전 버전을 볼 수 있습니다.
([Data Stores Manager](https://create.roblox.com/docs/cloud-services/data-stores/data-stores-manager))

## 상황별 순서

**저장 실패가 늘어난다** (`save_error` 지표, 화면의 "저장 확인 중")
1. `EconomyReadOnly=true`. 소비, 제작, 결제가 멈추고 보던 화면은 유지됩니다.
2. Roblox 상태 페이지를 확인합니다. 서버는 1, 2, 4, 8초 간격으로 스스로 다시 시도하고, 임대를 지키지 못하면 경제 동작을 얼립니다.
3. 회복되면 `EconomyReadOnly=false`. 얼었던 사람은 다음 성공 저장 때 저절로 풀립니다.

**보상을 못 받았다는 신고**
1. 그 사람 프로필의 `roundRefs`와 `appliedRewards`, 그리고 `round:…` 기록을 비교합니다.
2. 기록이 있고 표식이 없으면 다시 접속하게 하세요. 접속할 때 기록을 찾아 같은 보상 ID로 한 번만 지급합니다.
3. 기록이 없으면 서버가 결과를 확정하기 전에 멈춘 판입니다. 지급할 근거가 없으므로 안내만 합니다.

**같은 보상이 두 번 지급된 것 같다**
1. `appliedRewards`의 보상 ID와 분석의 `reward_committed`를 먼저 보존합니다.
2. 관련 기능만 끕니다. 거래면 `TradeEnabled=false`, 이벤트면 `EventsEnabled=false`.
3. 원인을 찾기 전에 개체를 지우지 않습니다.

**거래가 끝나지 않는다** (`trade` 지표의 `stuck`, 120초 이상)
1. `TradeEnabled=false`. 새 거래만 막히고 결정된 거래의 마무리는 계속됩니다.
2. `trade:<ID>`의 `state`를 봅니다. `intent`는 아직 취소할 수 있고, `commit`은 반드시 완료해야 합니다.
3. 두 사람이 접속하면 각자의 서버가 기록을 읽고 자기 몫을 한 번만 적용합니다. 손으로 개체를 복사하지 마세요.

**결제했는데 이용권이 없다**
1. 영수증은 `NotProcessedYet`로 남아 Roblox가 다시 보냅니다. 다시 접속하게 하세요.
2. `receipt` 지표가 `unknown_product`면 `ServerConfig.Skus`나 `RetiredProducts`에 상품 ID가 빠진 것입니다.
3. `StoreEnabled=false`로 새 구매만 멈춥니다. 이미 결제된 영수증은 계속 처리됩니다.
4. 결제 화면이나 비밀번호 사진을 달라고 하지 않습니다.

**프로필을 열 수 없다는 화면**
손상되었거나 더 새로운 스키마입니다. 게임은 그 데이터를 덮어쓰지 않고 관전만 허용합니다.
Data Stores Manager에서 이전 버전과 비교한 뒤, 필요할 때만 그 키 하나를 되돌립니다.

## 점검

1. `MaintenanceUtc=in:30`. 시작 10분 전에 알림이 나오고, 2분 전에 새 거래가 멈추고, 시각이 되면 새 판이 열리지 않습니다.
2. 진행 중인 판과 지급이 끝난 뒤 새 버전을 올리고 서버를 다시 시작합니다.
3. `MaintenanceUtc=0`.

## 되돌리기 체크리스트

- [ ] 되돌리려는 버전의 `ProfileSchema.Version`이 지금 저장된 값(현재 **3**)과 같거나 큰가. 작으면 그 버전은 프로필을 열지 못합니다.
- [ ] 작다면 코드를 되돌리는 대신 `EconomyReadOnly=true`로 두고 수정 버전을 올립니다.
- [ ] 되돌릴 커밋에서 `./test.sh`가 모두 통과하는가.
- [ ] `ServerConfig.Skus`와 `RetiredProducts`에 지금까지 판 모든 상품 ID가 있는가.
- [ ] `TradeEnabled=false`로 두고 `commit` 상태의 거래가 모두 끝났는가.
- [ ] 검수 경험에 먼저 올려 접속, 한 판, 저장, 재접속을 확인했는가.
- [ ] 라이브에 올린 뒤 서버를 다시 시작하고, 30분 동안 `save_error`와 `receipt`를 보았는가.
- [ ] 스위치를 원래 값으로 돌렸는가.
