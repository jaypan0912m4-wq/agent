# 霓虹競技場 FPS

Roblox 玩家對戰射擊遊戲：八把浮誇武器、狂暴模式、衝刺加二段跳。5 分鐘一場，先拿到 25 殺獲勝；人不夠時由機器人補到 8 人。

## 操作

| 按鍵 | 動作 |
| --- | --- |
| 左鍵 | 開火（彩虹雷射要按住蓄力） |
| 1–8、E | 換武器（見下表）、下一把 |
| R | 裝彈 |
| Shift | 衝刺 |
| 空中再按 Space | 二段跳 |
| Q | 能量滿時進入狂暴（無限子彈、射速兩倍） |
| P / M | 特效強度（含不晃動）/ 音樂開關 |

## 武器

| 鍵 | 名稱 | 特色 |
| --- | --- | --- |
| 1 | 雷神機槍 | 連射閃電 |
| 2 | 火龍霰彈槍 | 近距離噴火 |
| 3 | 黑洞砲 | 把人吸過去再爆炸 |
| 4 | 彩虹毀滅雷射 | 蓄力後貫穿 |
| 5 | 極凍霜槍 | 連射冰晶，連中 7 發把人凍住 1.3 秒 |
| 6 | 流星火箭筒 | 範圍爆炸；往腳下打可以火箭跳，不會傷到自己 |
| 7 | 彈跳電鋸 | 鋸片最多彈 6 次，會穿過人 |
| 8 | 天罰衛星砲 | 標記一點，0.9 秒後光柱從天而降；躲在屋頂下可以擋住 |

## 檔案

- `src/shared/Config.luau`：所有可調的數字（傷害、射速、彈匣、比賽時間、機器人強度）
- `src/shared/State.luau`、`src/shared/Trigger.luau`：回合、狂暴、排名，以及一把槍能不能開火；伺服器和客戶端共用同一份規則
- `src/server`：傷害、分數、重生、機器人，全部由伺服器決定
- `src/client`：輸入、移動、槍的動作、特效、聲音、畫面
- `studio/01-arena.luau`：在 Studio 裡執行一次就會蓋好 340×340 的場地和燈光。可以重複執行：只會換掉自己蓋的零件，手動新增或改過的都會保留（第一次執行會刪掉範本的 `Baseplate`、`SpawnLocation`）
- `tools/deploy.mjs`、`tools/studio.mjs`：把 `src` 寫進開著的 Roblox Studio（需先在 Studio 開啟 MCP 伺服器）

```bash
node tools/deploy.mjs src steps.json
```

```bash
node tools/studio.mjs steps.json
```

- `tests`：不開 Studio 就能跑真正的伺服器、客戶端和 HUD（需要 [Luau](https://github.com/luau-lang/luau/releases)）

```bash
node tests/run.mjs
```

也可以用 [Rojo](https://rojo.space) 搭配 `default.project.json` 同步程式，場地仍要另外執行上面的場地檔。
