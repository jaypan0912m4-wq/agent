# 霓虹競技場 FPS

Roblox 玩家對戰射擊遊戲：四把浮誇武器、狂暴模式、衝刺加二段跳。5 分鐘一場，先拿到 25 殺獲勝；人不夠時由機器人補到 5 人。

## 操作

| 按鍵 | 動作 |
| --- | --- |
| 左鍵 | 開火（彩虹雷射要按住蓄力） |
| 1 / 2 / 3 / 4、E | 雷神機槍 / 火龍霰彈槍 / 黑洞砲 / 彩虹毀滅雷射、下一把 |
| R | 裝彈 |
| Shift | 衝刺 |
| 空中再按 Space | 二段跳 |
| Q | 能量滿時進入狂暴（無限子彈、射速兩倍） |
| P / M | 特效強度（含不晃動）/ 音樂開關 |

## 檔案

- `src/shared/Config.luau`：所有可調的數字（傷害、射速、彈匣、比賽時間、機器人強度）
- `src/shared/Theme.luau`：所有固定的顏色和字型，改一個地方，用到它的地方都會跟著變
- `src/server`：傷害、分數、重生、機器人，全部由伺服器決定
- `src/client`：輸入、移動、槍的動作、特效、聲音、畫面
- `studio/01-arena.luau`：先把 `src` 放進 Studio，再執行一次就會蓋好場地和燈光（會刪掉舊的 `Arena`、`Baseplate`、`SpawnLocation`）；改了主題裡的場地顏色也要重新執行
- `tools/deploy.mjs`、`tools/studio.mjs`：把 `src` 寫進開著的 Roblox Studio（需先在 Studio 開啟 MCP 伺服器）

```bash
node tools/deploy.mjs src steps.json
```

```bash
node tools/studio.mjs steps.json
```

也可以用 [Rojo](https://rojo.space) 搭配 `default.project.json` 同步程式，場地仍要另外執行上面的場地檔。
