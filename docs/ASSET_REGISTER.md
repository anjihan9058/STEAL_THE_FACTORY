# 자산 대장 안내

대장의 원본은 [art/licenses/asset_register.csv](../art/licenses/asset_register.csv)입니다. 한 줄에 자산 하나이고
모델 217개, 효과음 10개, 색상표 1장으로 모두 228줄입니다. 다음 명령으로 다시 만듭니다.

```sh
lune run tools/build/export_models build/models.json
python3 tools/blender/build_all.py
python3 tools/audio/make_sounds.py
lune run tools/catalog/registers
```

## 현재 상태

| 항목 | 값 |
|---|---|
| 직접 만든 자산 | 212개 |
| CC0 팩으로 조립한 자산 | 16개. Quaternius, Ultimate Modular Sci-Fi Pack |
| 반복 환경 모듈 중 CC0 비율 | 준비된 파일 기준 **24개 중 16개(67%)**. 제작 목표는 60–75%입니다 |
| 지금 게임 화면에 나오는 CC0 | **0개**. 소유자가 올려 승인하기 전에는 직접 만든 모델이 나옵니다 |
| Roblox에 올린 자산 | 0개. 모든 `assetId`가 0이고 상태는 `pending` |
| 외부 모델의 스크립트, 플러그인, 원격 의존성 | 0개 |
| 글꼴 | Roblox 내장 글꼴 |
| 아이콘 | `src/client/Ui/Glyph.luau`에 직접 그린 비트맵 |

## CC0로 조립한 환경 모델

| 게임 모델 | 쓴 모듈 |
|---|---|
| `Shed01` 공장 외벽 | 창 벽, 이중문 벽, 기둥 |
| `Cover01` 엄폐물, `Desk01` 연구대, `Kiosk01` 상점 단말 | 긴 상자, 용기, 소형 컴퓨터 |
| `Node1`–`Node3` 거점, `Practice01` 연습대 | 원형 받침, 상자, 선반, 전송기 |
| `stage_1`–`stage_8` 공장 단계 장식 | 용기, 환기구, 기둥, 창 벽, 포드, 받침, 전송기 |

- 모듈 이름은 `art/exports/mesh/kit/report_kit.csv`, 조건의 원문은 [quaternius_scifi.txt](../art/licenses/quaternius_scifi.txt)에 있습니다.
- 색은 게임 팔레트로 바꾸고, 크기를 맞추고, 2,500 삼각형 안으로 줄였습니다. 움직이는 부분과 멀리서 보이는 단순 모델은 직접 만든 것입니다.
- 비율은 `lune run tools/catalog/registers`가 `AssetManifest`에서 계산합니다. 셈에 넣은 24개는 그 파일의 `REPEATED`에 적혀 있습니다.
  기획서가 독자 제작으로 정한 크레인, 레버, 레일과 캐릭터, 수집용 장식은 뺐습니다.
- 대장의 `archiveHash`는 원본 파일들의 해시 목록(`SHA256SUMS`)의 SHA-256입니다.

쓰지 않은 팩: 같은 제작자의 Ultimate Monsters는 동봉된 조건 파일의 제목이 다른 팩의 것이어서 뺐습니다.
Kenney와 Poly Pizza는 사이트가 자동 접속을 거절해 받지 않았습니다.

## 외부 팩을 추가할 때

1. 원본 파일을 `art/source/<팩이름>/`에 두고 SHA-256, 내려받은 날짜, 제작자, 배포 페이지 주소를 기록합니다.
2. 배포 페이지의 조건과 동봉된 조건을 `art/licenses/<팩이름>.txt`에 그대로 보관합니다. 둘이 다르면 쓰지 않습니다.
3. 상표, 실제 인물, 다른 작품의 캐릭터를 떠올리게 하는 모델은 뺍니다.
4. Blender에서 팔레트를 통일하고 `art/processed`에 저장한 뒤 내보냅니다. 이름은 `F057_02_body.fbx`처럼 ID·버전·부위입니다.
5. `AssetManifest.Models`에 `source`, `author`, `license`를 적습니다. 검토 전 `pending`, 승인 `verified`, 불명확하면 `blocked`입니다.
   `verified`이고 `assetId`가 0보다 클 때만 게임이 불러옵니다.
6. 게임 안 크레딧 화면은 외부 자산이 있으면 `AssetManifest`의 내용을 자동으로 표시합니다.

## 대체 모델

모든 모델은 `src/assets`에 수치로 적혀 있고, 외부 모델이 없거나 승인되지 않으면 그대로 쓰입니다.
대장의 `fallback` 칸이 각 모델을 만드는 함수입니다.

| 묶음 | 수 | 위치 | 삼각형 최댓값 / 목표 |
|---|---:|---|---|
| 생산자 | 67 | `src/assets/Producers/*` | 일반 2,500 이하, 대표 5,604 / 7,000 |
| 하늘에 뜨는 본체 | 4 | `Giants`, `Orbs`, `Whales` | 5,552 / 7,000 |
| 생산물 | 67 | `Products.luau` | 492 / 500 |
| 무기 | 22 | `WeaponModels.luau` | 1,384 / 2,500 |
| 구조물 | 16 | `Landmarks.luau` | 크레인 5,260 / 7,000, 보스 3,524 / 12,000 |
| 장식 | 41 | `Decor.luau` | 2,428 / 2,500 |

단계별 삼각형 수는 `art/exports/mesh/<묶음>/report_<묶음>.csv`에 있습니다.
