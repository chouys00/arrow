# 風弦 Windstring

夜間靶場的單人射擊構築 Demo。每關五支箭，打滿分數就能繼續。前兩關過關後，選一項獎勵改變後續的氣球池、箭筒或計分。

## 試玩

- **Windows**　執行 `build/windows/Windstring.exe`。
- **Chrome**　從專案目錄執行 `python -m http.server 8765 --bind 127.0.0.1 --directory build/web`，再開啟 [本機試玩頁](http://127.0.0.1:8765/)。
- **操作**　W／S 或 ↑／↓ 移動，滑鼠向右瞄準，左鍵射擊。按 1–5 或點下方箭筒選箭。Enter 可按下已聚焦的選項。
- **瞄準提示**　氣球持續往上移動。距離越遠，瞄準點要留在氣球上方越多。金球 20 分，爆裂球能帶動附近的球。標記球讓同一箭後續破裂的球各多 5 分。

## 重建

使用 Godot 4.7.1 標準版。先從 Godot 編輯器安裝同版匯出範本，或沿用本機已有範本。以下命令從專案根目錄執行。

```powershell
New-Item -ItemType Directory -Force build/windows,build/web | Out-Null
godot --headless --editor --path . --import
godot --headless --path . --script res://tests/verify.gd
godot --headless --path . --export-release "Windows Desktop" build/windows/Windstring.exe
godot --headless --path . --export-release Web build/web/index.html
Copy-Item assets/OFL.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/windows/
Copy-Item assets/OFL.txt,assets/Godot-LICENSE.txt,assets/Godot-COPYRIGHT.txt build/web/
```

編輯器試玩可開啟 `project.godot` 後按 F6 執行 `main.tscn`，或按 F5 執行專案。需要重現同一場次時，執行 `godot --path . -- --seed 1`。

## 驗收紀錄

- 自動測試通過最後一箭達標、五箭落空、目標耗盡、重開、氣球繞回、快速箭碰撞、連鎖去重及固定場次重現。
- 場次 1 的兩種構築都以 40／60／80 分通關。一組選氣球池與特殊箭，另一組使用普通箭搭配兩種符文，第三關取得 10 分符文加成。
- Windows 與網頁正式匯出成功。Windows 執行檔以無視窗模式載入固定場次並正常結束。執行環境回報無法讀取 Windows 根憑證存放區，本機測試與匯出仍成功。
- Chrome 實際確認標題畫面、選箭、射擊、命中後加分與補位、箭用盡、失敗結算和重開。檢查了文字、氣球符號、對比、遊戲區邊界與箭筒選取狀態。
- 第 2 版計畫驗收時，修正射擊取用的座標，並讓匯出略過先前的打包產物。重跑 Godot 規則與場景測試，兩版重新匯出成功。
- 新版 Chrome 匯出版以鍵鼠自動操作固定場次，第三關 80／80 分、總分 170。另驗證五箭落空、勝敗後重開、按住移動鍵切出分頁再返回，以及縮放後選箭並命中。已檢查 960×540 與 844×390 的靶場和獎勵畫面。
- 新版 Windows 執行檔以 960×540 和 OpenGL 正常啟動。Godot 場景測試通過勝敗、重開和模擬焦點切換。Windows 匯出版的實際視窗操作，以及三位首次接觸的玩家試玩，仍待驗收。

字型採用 Noto Sans TC，授權見 `assets/OFL.txt`。
