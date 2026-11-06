# 風弦 Windstring

夜間靶場的單人射擊構築 Demo，一輪六關。每關五支箭，門檻依序為 30／40／50／55／60／70 分。開局只有普通球。前五關達標後從三種特殊球中選一種加入球池，重選會提高出現率。試玩版暫停箭矢符文。第 6 關達標直接結算。

球種在開場及補位當下抽選：普通球基礎權重 6，特殊球每選一次加 4；場上每有一顆同種球，該種類的有效權重乘以 0.5，再依所有有效權重的比例抽選。射破後會恢復該球種的抽選權重，未加入球池的種類不會出現。各關總球數及在場上限維持不變。2026-11-06 改用此規則後，下方舊版平衡通關率不代表新版結果。

## 試玩

- **Windows**　執行 `build/windows/Windstring-new.exe`（重新匯出的新版）。
- **Chrome**　從專案目錄執行 `python -m http.server 8765 --bind 127.0.0.1 --directory build/web`，再開啟 [本機試玩頁](http://127.0.0.1:8765/)。
- **操作**　W／S 或 ↑／↓ 上下移動，在靶場內按左鍵向右平射。按 1–5 或點下方箭筒選箭。Enter 可按下已聚焦的選項。
- **射擊提示**　箭會穿過沿途的氣球，飛到靶場右緣約需 5.7 秒。先移到氣球將經過的高度，抓準時機讓一箭連中 3～4 顆。兩次射擊至少間隔 1 秒，可以有多支箭同時在場。金球和標記球各 20 分。爆裂球會引爆附近的球，標記球讓同一箭後續破裂的球各多 5 分。

## 重建

使用 Godot 4.7.1 標準版。先從 Godot 編輯器安裝同版匯出範本，或沿用本機已有範本。以下命令從專案根目錄執行。

```powershell
New-Item -ItemType Directory -Force build/windows,build/web | Out-Null
godot --headless --editor --path . --import
godot --headless --path . --script res://tests/verify.gd
godot --headless --path . --script res://tests/verify_scene.gd
godot --headless --path . --export-release "Windows Desktop" build/windows/Windstring.exe
godot --headless --path . --export-release Web build/web/index.html
Copy-Item assets/OFL.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/windows/
Copy-Item assets/OFL.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/web/
```

編輯器試玩可開啟 `project.godot` 後按 F6 執行 `main.tscn`，或按 F5 執行專案。需要重現同一場次時，執行 `godot --path . -- --seed 1`。

## 驗收紀錄

- 整合版的規則與場景測試均為 0 失敗。Windows 和網頁版皆已重新匯出，並以 Godot 載入封包執行場景測試。整合版的平衡模擬結果見[六關平衡紀錄](docs/BALANCE_SIX_LEVELS.md)。

- 六關版已完成三輪、合計 2,400 場自動平衡模擬。最終獨立場次加入 ±16 像素瞄準誤差及每關一次落空，四種構築整輪通關率 97%～99%；這是預判射擊模擬，不能當作真人通關率。詳見 [六關平衡紀錄](docs/BALANCE_SIX_LEVELS.md)。以下三關紀錄為歷史版本。

- 慢速箭與新版整備面板已在桌面 Chrome 試射。固定場次 2 通過前兩關，在第二關選球後選鍍金符文、裝到第 5 格，第三關命中金球得 25 分，結算顯示符文加成 5 分。Godot 同場次規則測試通關，分數為 30／70／85。
- 本機已同步遠端 `a9c435e` 並重新匯出 Windows 與 Web。以下本機自主驗收紀錄及 `docs/evidence/` 對應先前版本，不能作為新版球池、符文整備與慢速箭的驗收證據。舊 Windows 程式執行中，因此新版暫存為 `Windstring-new.exe`。
- 先前版本驗收追蹤見 [雙平台驗收](docs/DUAL_PLATFORM_ACCEPTANCE_20261105.md)：兩版曾取得正常速度三關通關、勝敗重開及動態縮放後命中證據，Chrome 真正分頁切換亦已補驗。三位首次真人試玩依使用者指示改為選做。

- 2026-11-05 於 `D:\project\arrow` 重建 Windows 正式版並執行自主視窗驗收；規則測試 0 失敗，正常速度小視窗選箭、五箭落空與失敗重開通過。慢速模式實際操作至第三關 70/80 分。正常速度通關、按住移動鍵切換視窗與動態縮放命中仍待補驗；詳見 [Windows 本次驗收](docs/WINDOWS_ACCEPTANCE_20261105.md)。

- 自動測試通過最後一箭達標、五箭落空、目標耗盡、重開、氣球繞回、快速箭碰撞、連鎖去重及固定場次重現。
- 舊版獎勵規則下，場次 1 的兩種構築都以 40／60／80 分通關。一組選氣球池與特殊箭，另一組使用普通箭搭配兩種符文，第三關取得 10 分符文加成。
- Windows 與網頁正式匯出成功。Windows 執行檔以無視窗模式載入固定場次並正常結束。執行環境回報無法讀取 Windows 根憑證存放區，本機測試與匯出仍成功。
- Chrome 實際確認標題畫面、選箭、射擊、命中後加分與補位、箭用盡、失敗結算和重開。檢查了文字、氣球符號、對比、遊戲區邊界與箭筒選取狀態。
- 第 2 版計畫驗收時，修正射擊取用的座標，並讓匯出略過先前的打包產物。重跑 Godot 規則與場景測試，兩版重新匯出成功。
- 新版 Chrome 匯出版以鍵鼠自動操作固定場次，第三關 80／80 分、總分 170。另驗證五箭落空、勝敗後重開、按住移動鍵切出分頁再返回，以及縮放後選箭並命中。已檢查 960×540 與 844×390 的靶場和獎勵畫面。
- 新版 Windows 執行檔以 960×540 和 OpenGL 正常啟動。Godot 場景測試通過勝敗、重開和模擬焦點切換。Windows 匯出版的實際視窗操作，以及三位首次接觸的玩家試玩，仍待驗收。

字型採用 Noto Sans TC，授權見 `assets/OFL.txt`。

## 自主驗收工具

Windows 可用 `build/windows/Windstring.exe -- --seed 1 --acceptance-log D:/project/arrow/build/windows/telemetry.jsonl` 啟用唯讀診斷。未傳參數時不寫入診斷紀錄；場次與診斷參數可並用，不會調整規則或時間倍率。

匯出 Web 後，執行 `node tests/prepare-web-acceptance.cjs` 產生額外驗收入口，再執行 `node tests/serve-web.cjs`。一般試玩使用 `http://127.0.0.1:8765/`；驗收入口使用 `http://127.0.0.1:8765/acceptance.html`，固定場次 1 並輸出 `ACCEPTANCE` console 訊息、提供 Canvas 外的離焦按鈕。

封包場景檢查須從匯出目錄執行，避免來源目錄覆蓋封包檔案檢查：

```powershell
Push-Location build/windows
godot --headless --path . --main-pack ./Windstring.exe --script D:/project/arrow/tests/verify_scene.gd -- --packed
Pop-Location
Push-Location build/web
godot --headless --path . --main-pack ./index.pck --script D:/project/arrow/tests/verify_scene.gd -- --packed
Pop-Location
```

以上驗證使用 Godot 讀取實際封包內的場景，不能代替真實視窗或首次玩家驗收。完成建置與檢查後，可執行 `node tests/record-artifacts.cjs` 保存來源／產物雜湊與測試紀錄；續接時使用 `node tests/check-artifacts.cjs` 核對現有檔案與已記錄證據是否一致。重新建置後必須取得相應驗收證據，不能只更新雜湊就宣稱通過。
