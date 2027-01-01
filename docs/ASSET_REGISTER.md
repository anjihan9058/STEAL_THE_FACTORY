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
| 직접 만든 자산 | 228개 (100%) |
| CC0 외부 팩 | **0개 (0%)**. 제작 목표는 반복 자산의 60–75%였습니다 |
| Roblox에 올린 자산 | 0개. 모든 `assetId`가 0이고 상태는 `pending` |
| 외부 모델의 스크립트, 플러그인, 원격 의존성 | 0개 |
| 글꼴 | Roblox 내장 글꼴 |
| 아이콘 | `src/client/Ui/Glyph.luau`에 직접 그린 비트맵 |

CC0 팩을 쓰지 못한 이유: 2027-01-02에 접속을 허용하고 다시 시도했지만 원본 파일을 받지 못했습니다.
- Quaternius: 팩 페이지 세 곳의 CC0 표시는 확인했습니다. 파일은 Google Drive에 있고 "Quota exceeded"로 내려받기가 거절됩니다.
- Kenney, Poly Pizza: 사이트가 자동 접속을 거절합니다(403).

원본 파일과 동봉된 이용조건을 확인할 수 없었습니다. 확인하지 못한 파일은 넣지 않는 것이 기획서의 원칙이라 전부 직접 만들었습니다.

## 외부 팩을 추가할 때

1. 원본 압축 파일을 `art/source/<팩이름>/`에 두고 SHA-256, 내려받은 날짜, 제작자, 배포 페이지 주소를 기록합니다.
2. 배포 페이지의 조건과 압축 파일 안의 조건을 `art/licenses/<팩이름>.txt`에 그대로 보관합니다. 둘이 다르면 쓰지 않습니다.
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
