# 소유자가 직접 해야 하는 일

계정 권한이 필요해 대신 하지 않은 작업입니다. 위에서부터 순서대로 하면 됩니다.
비밀번호나 세션 쿠키는 누구에게도, 채팅에도 보내지 마세요. 이 프로젝트의 어떤 단계도 그것을 요구하지 않습니다.
메뉴 이름은 2026년 12월 공식 문서 기준이며 바뀔 수 있습니다.

## 1. Studio에서 먼저 열어 보기 (등록 불필요)

1. `StealTheFactory.rbxlx`를 Studio에서 엽니다.
2. 재생을 누릅니다. 공개하지 않은 장소라 저장은 임시 메모리를 쓰고, 출력 창에 그 사실이 경고로 나옵니다. 정상입니다.
3. [tests/studio/README.md](../tests/studio/README.md)의 점검을 합니다. 실제 Studio 점검은 아직 아무도 하지 않았습니다.

기존 장소에 합치려면 README의 "기존 프로젝트에 넣기"를 따르세요.

## 2. 개발, 검수, 라이브 경험 나누기

1. 경험을 **둘 이상** 만듭니다. 하나는 검수(stage), 하나는 라이브입니다. 개발은 Studio에서 합니다.
2. 두 경험을 같은 계정이나 같은 그룹이 소유하게 합니다. 사운드와 메시 사용 권한이 소유자를 따라갑니다.
3. 각 장소의 Place ID를 `src/server/ServerConfig.luau`의 `Places.stage`와 `Places.live`에 적습니다.

```lua
ServerConfig.Places = {
	stage = { 1234567890 },
	live = { 2345678901 },
}
```

적지 않은 공개 장소는 라이브로 동작합니다. 그래서 검수 장소를 적기 전에는 그곳에 QA 화면이 나오지 않습니다.
저장소 이름은 `stf_dev`, `stf_stage`, `stf_live`로 나뉘어 서로 섞이지 않습니다.

4. 두 장소의 **최대 플레이어를 8명**으로 정합니다. 코드가 8석까지만 배정하므로 더 크게 두면 남는 사람이 대기 화면에 머뭅니다.
5. 지원 기기는 컴퓨터, 휴대전화, 태블릿, 콘솔(패드)을 켭니다. VR은 만들지 않았으니 끕니다.
6. 검수 경험에서만 Studio의 File > Experience Settings > Security에서 **Enable Studio Access to API Services**를 켭니다.
   라이브에서는 켜지 마세요. Studio가 실제 저장 데이터를 건드리게 됩니다. ([Data stores](https://create.roblox.com/docs/cloud-services/data-stores))

## 3. 효과음 10개 올리기

파일은 `art/exports/audio/*.wav`입니다. 코드로 합성한 원본이라 외부 권리가 없습니다.

1. Creator Dashboard나 Studio의 Asset Manager에서 WAV 10개를 올립니다. wav, mp3, ogg, flac을 지원하고 20MB·7분 미만이면 됩니다.
2. 새 오디오는 기본이 비공개입니다. 검수와 라이브 경험에 **사용 권한**을 줍니다. ([Audio assets](https://create.roblox.com/docs/audio/assets))
3. `src/shared/AssetManifest.luau`의 해당 줄을 등록한 숫자와 `status = "verified"`로 바꿉니다.
4. 실제 클라이언트 한 대로 들어가 출력 창에 권한 오류가 없는지 봅니다.

올리지 않아도 게임은 동작합니다. 소리 대신 자막만 나옵니다.

## 4. 메시로 바꾸기 (선택)

기본 모델은 파트로 만들어 바로 보입니다. 메시로 바꾸면 파트 수가 줄어듭니다.

1. `lune run tools/build/export_models build/models.json`, `python3 tools/blender/build_all.py`를 실행합니다.
   완성된 FBX 묶음은 프로젝트 라이브러리의 `StealTheFactory_meshes.zip`에도 있습니다.
2. Studio Importer로 `TEST_cube_4stud.fbx`부터 가져옵니다. 크기가 정확히 **4×4×4**가 될 때까지 Scale Unit을 맞춥니다.
   `Set Pivot to Scene Origin`과 `Use Imported Pivot`은 켠 채로 두고 `Merge Meshes`는 끕니다. ([Importer](https://create.roblox.com/docs/studio/importer))
3. 같은 설정으로 `F057_01_model.fbx` 같은 **전체 파일**을 가져옵니다.
4. 가져온 Model의 이름을 `F57`처럼 도감 ID로 바꾸고 `ReplicatedStorage/STFImported/producer/F57`에 둡니다.
   파일 이름과 ID의 대응은 `art/exports/mesh/<묶음>/names_<묶음>.csv`에 있습니다.
   폴더 이름은 `producer`, `product`, `body`, `weapon`, `landmark`, `decor`입니다.
5. `AssetManifest.Models`에 한 줄을 추가합니다.

```lua
AssetManifest.Models = {
	["producer/F57"] = { id = "F57", source = "internal", author = "project", license = "original",
		file = "art/exports/mesh/producers/F057_01_model.fbx", assetId = 등록한숫자, status = "verified", fallback = "procedural" },
}
```

**환경 모델 16개는 CC0 버전부터 쓰세요.** `art/exports/mesh/kit`에 있고, 위의 1–4번을 똑같이 따릅니다.

- `Shed01_02_model.fbx` → `STFImported/landmark/Shed01`. `Cover01`, `Desk01`, `Kiosk01`, `Node1`–`Node3`, `Practice01`도 `landmark`입니다.
- `stage_1_02_model.fbx` → `STFImported/decor/stage_1`. `stage_8`까지 같습니다.
- 대장 줄은 `AssetManifest.luau`에 이미 있습니다. 그 모델의 `assetId`에 숫자를 넣고 `status`를 `"verified"`로 바꾸면 됩니다.
  승인한 팩은 게임의 제작 정보 화면에 자동으로 표시됩니다.

모델이 없거나 승인이 빠지면 자동으로 원래 파트 모델을 씁니다. 변이 생산자는 색을 부위별로 바꿔야 해서 항상 파트 모델을 씁니다.

## 5. 상품 8개 만들기

등록표는 [PRODUCTS.csv](PRODUCTS.csv), 아이콘은 `art/exports/store`(512×512)입니다. **경험마다 따로** 만들어야 합니다.

1. 패스 6개(P01–P06): Creations > 경험 선택 > Monetization > Passes > Create pass. ([패스](https://create.roblox.com/docs/production/monetization/passes))
2. 개발자 상품 2개(D01, D02): 같은 곳의 Developer Products > Create developer product. ([개발자 상품](https://create.roblox.com/docs/production/monetization/developer-products))
3. 썸네일에 마우스를 올려 ⋯ > Copy Asset ID로 숫자를 복사합니다.
4. `ServerConfig.Skus.stage`와 `ServerConfig.Skus.live`에 적습니다. 두 경험의 숫자는 서로 다릅니다.
5. 검수 경험에서 `StoreEnabled`를 켜고 다음을 확인합니다. 그 뒤에만 라이브에서 켭니다.
   - 가격이 화면에 플랫폼 값 그대로 나온다.
   - 구매 창을 닫으면 아무것도 지급되지 않는다.
   - D01을 사면 이용권이 1장 늘고, 나갔다 들어와도 1장이다.

Studio에서는 `dev` 환경이라 항상 모의 상점이 뜹니다. 실제 Robux는 쓰이지 않습니다.
검수에서의 실제 구매는 직접 승인한 범위에서만 하세요.

판매를 그만둔 개발자 상품은 `ServerConfig.RetiredProducts`에 `[상품ID] = "D01"`로 남겨야 늦게 온 영수증도 처리됩니다.

## 6. 운영 스위치

서버는 1분마다 `stf_live_ops` 저장소의 `flags` 항목을 읽습니다. 켜고 끄는 도구는 다음과 같습니다.

```sh
# 현재 값 보기
STF_OPEN_CLOUD_KEY=... lune run tools/ops/flags <유니버스ID> live
# 거래를 끈다 (--yes를 빼면 바뀔 내용만 보여 줍니다)
STF_OPEN_CLOUD_KEY=... lune run tools/ops/flags <유니버스ID> live TradeEnabled=false --yes
```

키는 Creator Dashboard의 API Keys에서 만듭니다. 저장소를 `stf_live_ops` **하나로 제한**하고
`universe-datastores.objects`의 `read`, `create`, `update`만 줍니다. 접속 IP와 만료일도 정하세요.
키를 저장소나 채팅에 적지 마세요. 더 쓰지 않으면 지웁니다.

이 도구는 로컬의 모의 서버로만 시험했습니다. 처음에는 검수 경험에서 써 보세요.

| 스위치 | 처음 값 | 언제 바꾸나 |
|---|---|---|
| `TradeEnabled` | 꺼짐 | 검수에서 두 사람 거래와 강제 종료 복구를 확인한 뒤 |
| `StoreEnabled` | 꺼짐 | 5번을 마친 뒤 |
| `CentralEnabled`, `BotsEnabled`, `EventsEnabled`, `ArenaEnabled` | 켜짐 | 해당 기능에 문제가 생겼을 때 끕니다 |
| `EconomyReadOnly` | 꺼짐 | 저장 장애 때 켜면 소비와 결제가 멈춥니다 |
| `GoalSeconds` | 10 | 8초 실험. 서버 단위 실험은 `ServerConfig.Experiments` |
| `MaintenanceUtc` | 0 | 점검. `MaintenanceUtc=in:30`이면 30분 뒤 |

## 7. 공개 전

1. 이름, 설명, 썸네일을 넣습니다. 문구와 장면은 [STORE_COPY.md](STORE_COPY.md)에 있습니다.
2. Creator Dashboard > 경험 > Publish settings > Content ratings에서 설문에 답합니다. 등급이 없으면 플레이가 제한됩니다.
   ([Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings))

   답할 때 필요한 사실입니다.
   - 폼 배트와 장난감 무기로 사람과 로봇을 밀어냅니다. 피와 절단은 없고, 쓰러지면 폭죽과 함께 3초 뒤 돌아옵니다.
   - 확률 추첨은 무료이며 Robux나 Robux로 바꾼 재화를 쓰지 않습니다. 확률은 도감에 공개합니다.
   - 무료로 얻은 생산자끼리 교환할 수 있습니다. 산 물건은 교환할 수 없습니다. 기본은 꺼져 있습니다.
   - 자유 그림이나 자유 글 입력, 생성형 AI, 외부 링크는 없습니다. 채팅은 Roblox 기본 채팅입니다.
3. 공개 자격을 확인합니다. 연령 확인과 전체 연령 공개 조건은
   [Publish](https://create.roblox.com/docs/production/publishing/publish-experiences-and-places)에 있습니다.
4. 거래를 켜기 전에 [유료 확률형 아이템과 거래](https://create.roblox.com/docs/production/monetization/paid-random-items) 정책을 다시 읽습니다.
5. 비공개 서버를 팔거나 켤 경우, 그곳은 연습 서버로 동작해 아무것도 저장하지 않습니다. 설명에 적어 두세요.
6. 광고는 자동으로 집행하지 않습니다. 총액을 정한 뒤 직접 하세요.

## 8. 개인정보 삭제 요청

프로필 키는 `u:<userId>`이고 소유자 태그를 붙여 저장합니다. 요청이 오면
[RTBF 안내](https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten)에 따라 처리합니다.
월간 랭킹은 `stf_live_rank_…` 순위 저장소에 userId로 남으므로 함께 지웁니다.
