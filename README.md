# 風弦 Windstring

夜間靶場的單人射擊構築 Demo，一輪十二關。每關五支箭，門檻依序為 130／170／220／230／240／260／260／270／290／310／320／330 分。過關三選一為混合卡池（29 張）：三流派（爆破／標記／巨箭）氣球卡＋每流派 6 張能力卡（普通／連動／稀有／代價）＋8 張中立卡，金球降為中立卡「金球袋」。能力卡有前提鎖與權重傾斜，風勢滿格額外三選一保證稀有。箭矢符文仍關閉。第 12 關達標直接結算。線上版：https://chouys00.github.io/arrow/

球種在開場及補位當下依基礎權重抽選：普通球權重 6，氣球卡依序加 1／0.7／0.5／0.35／0.25（首選約占 14%，單流派上限 5 次）。無總球數限制與陣風：氣球飄出頂部後從同一道下方循環回來（同一顆同球種），射破後補新球隨機抽種類。每種特殊球有場上最大數量（初始爆裂／標記／巨箭各 2、金球 2），氣球卡每次選取該種上限 +1，上限增加明示於卡片文案；達上限的種類抽選權重歸零。卡池設計與模擬係數見 [卡池設計](docs/CARD_POOL_DESIGN.md)，模擬工具為 `tests/sim.gd`。

目前狀態、已驗證項目與下一步以 [下一步交接](docs/NEXT_TASK_HANDOFF.md) 為準；本頁下方驗收紀錄多為歷史版本，不代表目前結論。

## 試玩

- **Windows**　執行 `build/windows/Windstring.exe`。`build/` 不納入 Git；若本機沒有產物，先依下方「重建」匯出。
- **Chrome**　從專案目錄執行 `python -m http.server 8765 --bind 127.0.0.1 --directory build/web`，再開啟 [本機試玩頁](http://127.0.0.1:8765/)。
- **操作**　W／S 或 ↑／↓ 上下移動，在靶場內按左鍵或空白鍵向右平射。按 1–6 或點下方箭筒選箭。Enter 可按下已聚焦的選項。
- **射擊提示**　箭會穿過沿途的氣球，飛到靶場右緣約需 4.3 秒。先移到氣球將經過的高度，抓準時機讓一箭連中 3～4 顆。兩次射擊至少間隔 1 秒，可以有多支箭同時在場。金球 30 分、標記球 15 分、巨箭球 10 分、爆裂球 8 分。爆裂球會引爆半徑 118px 內的球，標記球讓同一箭後續破裂的球各多 5 分，巨箭球讓這一箭立刻變大、判定變寬。

## 重建

使用 Godot 4.7.1 標準版。先從 Godot 編輯器安裝同版匯出範本，或沿用本機已有範本。以下命令從專案根目錄執行。

```powershell
New-Item -ItemType Directory -Force build/windows,build/web | Out-Null
godot --headless --editor --path . --import
godot --headless --path . --script res://tests/verify.gd
godot --headless --path . --script res://tests/verify_scene.gd
godot --headless --path . --export-release "Windows Desktop" build/windows/Windstring.exe
godot --headless --path . --export-release Web build/web/index.html
Copy-Item assets/jf-openhuninn-LICENSE.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/windows/
Copy-Item assets/jf-openhuninn-LICENSE.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/web/
```

編輯器試玩可開啟 `project.godot` 後按 F6 執行 `main.tscn`，或按 F5 執行專案。需要重現同一場次時，執行 `godot --path . -- --seed 1`。

## 驗收紀錄

目前版本（`75d4328`）於 2026-12-16 在雲端 Linux 以 Godot 4.7.1 驗證：匯入成功、規則測試 0 失敗、場景測試在虛擬螢幕下 0 失敗（Linux headless 下場景測試有 1 項環境相關失敗，見交接文件）。2026-12-17 基本箭模擬顯示舊門檻遠低於基本箭輸出，已改用基本箭期望值校準門檻並重新啟用三選一，詳見 [六關平衡紀錄](docs/BALANCE_SIX_LEVELS.md)。

以下為歷史紀錄，對應舊規則／舊產物，不作為目前版本通過證據：

- 2026-11-06 整合版當時規則與場景測試均為 0 失敗，Windows 和網頁版曾重新匯出並以 Godot 載入封包執行場景測試；產物未納入 Git，須以目前提交重建重驗。
- 六關平衡調整期間曾完成三輪、合計 2,400 場自動模擬；該數據對應舊氣球密度與符文流程，不能沿用為目前整合版結論。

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

字型採用 jf open 粉圓（subset：遊戲用字＋Big5 常用字），授權見 `assets/jf-openhuninn-LICENSE.txt`。素材與字體以 `.b64` 文字檔存放，建置前先執行 `sh tools/decode_assets.sh` 解碼。

## 自主驗收工具

Windows 可用 `build/windows/Windstring.exe -- --seed 1 --acceptance-log <專案目錄>/build/windows/telemetry.jsonl` 啟用唯讀診斷。未傳參數時不寫入診斷紀錄；場次與診斷參數可並用，不會調整規則或時間倍率。

匯出 Web 後，執行 `node tests/prepare-web-acceptance.cjs` 產生額外驗收入口，再執行 `node tests/serve-web.cjs`。一般試玩使用 `http://127.0.0.1:8765/`；驗收入口使用 `http://127.0.0.1:8765/acceptance.html`，固定場次 1 並輸出 `ACCEPTANCE` console 訊息、提供 Canvas 外的離焦按鈕。

封包場景檢查須從匯出目錄執行，避免來源目錄覆蓋封包檔案檢查：

```powershell
Push-Location build/windows
godot --headless --path . --main-pack ./Windstring.exe --script $(Resolve-Path ../../tests/verify_scene.gd) -- --packed
Pop-Location
Push-Location build/web
godot --headless --path . --main-pack ./index.pck --script $(Resolve-Path ../../tests/verify_scene.gd) -- --packed
Pop-Location
```

以上驗證使用 Godot 讀取實際封包內的場景，不能代替真實視窗或首次玩家驗收。完成建置與檢查後，可執行 `node tests/record-artifacts.cjs` 保存來源／產物雜湊與測試紀錄；續接時使用 `node tests/check-artifacts.cjs` 核對現有檔案與已記錄證據是否一致。重新建置後必須取得相應驗收證據，不能只更新雜湊就宣稱通過。
