# json-server — 구매함을 노트북 서버에도

앱의 **설정 › json-server › 구매함을 서버에도 저장**을 켜면, 구매함 기록이 이 폴더의 `db.json` 에도 저장된다.
처음에는 꺼져 있다. 꺼져 있으면 앱은 서버에 한 번도 닿지 않고, 기록은 지금처럼 기기에만 있다.

## 실행

```powershell
cd server; npm i; npm run mock    # json-server 0.17.4, --watch db.json --port 3000
# 또는 저장소 맨 위에서: npx json-server@0.17.4 --watch server/db.json --port 3000
```

폰을 USB 로 노트북에 꽂고, 폰의 `localhost:3000` 을 노트북으로 잇는다.

```powershell
adb reverse tcp:3000 tcp:3000
```

앱의 서버 주소 처음 값이 `http://localhost:3000` 이라 따로 고칠 것이 없다.
에뮬레이터는 `http://10.0.2.2:3000` 을 쓴다.
앱은 이 두 주소에만 http 를 허락한다 (`android/app/src/main/res/xml/network_security_config.xml`).

## 주고받는 것

| 요청 | 언제 |
|---|---|
| `GET /purchases` | 켤 때 · 앱을 열 때 · 「지금 맞추기」 |
| `POST /purchases` | 서버에 없는 상품을 구매함에 넣었을 때 |
| `PATCH /purchases/:id` | 수량 · 구매가 · 보관 장소 · 메모를 고쳤을 때 |
| `DELETE /purchases/:id` | 구매함에서 뺐을 때 |

한 줄의 필드는 `kitId` · `status` · `quantity` · `purchasePrice` · `storage` · `note` · `boughtAt`(산 날) · `updatedAt` 이다.
상품 이름 · 사진 · 정가는 넣지 않는다. 앱이 `kitId` 로 Gunpula 데이터에서 찾는다.

두 쪽 기록이 다르면 `updatedAt` 이 늦은 쪽이 이긴다. 시각이 같으면 기기 쪽이 이긴다.
규칙은 `lib/logic/purchase_merge.dart`, 서버와 주고받는 코드는 `lib/data/purchase_repository.dart` 에 있다.
