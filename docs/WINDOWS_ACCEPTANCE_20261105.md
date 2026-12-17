# Windows 自主驗收（2026-11-05，歷史紀錄）

> 本頁是三關版首次驗收的歷史證據，不代表目前六關整合版狀態。目前狀態見 [下一步交接](NEXT_TASK_HANDOFF.md)；同期的後續結果見 [雙平台追蹤](DUAL_PLATFORM_ACCEPTANCE_20261105.md)。

來源版本：`8f77d64`。工作區：`D:\project\arrow`。本次未修改遊戲程式。

結論：部分通過，A4 仍維持 `CONCERNS`，不可據此放行全部平台驗收。

## 建置與自動驗證

- Godot `4.7.1.stable.official.a13da4feb`，Compatibility，NVIDIA GeForce RTX 3060 Ti / OpenGL 3.3。
- `godot --headless --path . --script res://tests/verify.gd`：`Verification failures: 0`。兩種固定場次構築均得到 `[40, 60, 80]`。
- 本機範本原本位於 `D:\Chouys\Godot\4.7.1\editor_data\templates`，版本檔為 `4.7.1.stable`。將既有 Windows x86_64 範本複製到 Godot 預期的 `editor_data\export_templates\4.7.1.stable` 後，Windows 正式匯出成功。
- 產物：`build/windows/Windstring.exe`（118132600 bytes），附三份授權文字。build 依現行規則不納入 Git。
- 正式版執行紀錄位於 `build/windows/runtime*.log`；兩份 stderr 紀錄均無內容。

## 實際視窗操作

| 場景 | 結果與限制 |
|---|---|
| 正常速度 960×540 啟動 | 正常顯示靶場、字型、氣球、箭筒；射擊扣箭正常。未取得此速度的通關證據。 |
| 固定場次 1、960×540、`--time-scale 0.1` | 使用真實視窗滑鼠輸入。第一關 30 分，選爆裂箭；第二關 60 分，選穿透箭；第三關 70/80 分、總分 160，最後一箭後正確失敗。金球 +20、普通球 +10、補位、獎勵換關、特殊箭配裝、箭用盡與失敗重開皆有實際操作。穿透箭這次未命中，不能作為穿透效果通過證據。 |
| 正常速度 844×390 啟動 | 標題提示、靶場與五格箭筒完整可讀，畫面左右留黑邊。以滑鼠選第三格箭，選取狀態正確；刻意向左側空白處射五箭，0 分失敗，點重開後恢復第一關、0 分、五箭。 |

慢速模式是為了降低截圖與輸入工具延遲對瞄準的影響；不能取代正常速度下的完整通關驗收。第三關未通關是本次操作結果，未發現可歸因於程式的故障。

截圖證據：

- [第三關 70/80、總分 160 的失敗結算](evidence/windows-20261105/third-level-loss.jpg)
- [正常速度小視窗五箭落空結算](evidence/windows-20261105/normal-small-loss.jpg)

## 尚待取得的證據

- 正常速度下 Windows 三關通關，以及勝利後重開。
- 按住移動鍵切出視窗、在外部放開後切回，確認不持續移動或誤射。目前 Computer Use API 只有按鍵點按，沒有按住／放開操作；本次不標通過。
- 同一場次動態縮放後選箭並命中；此次只確認兩種啟動尺寸與小視窗選箭、落空射擊。嘗試拖曳視窗邊緣未取得尺寸變更證據。
- 三位首次接觸玩家的試玩及後續決定仍待真人驗收。
