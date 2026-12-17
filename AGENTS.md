# 風弦專案規則

本專案會在多台裝置上開發。每次開始專案任務前，先用 `git status --short --branch` 確認目前分支與未提交的改動，再執行 `git fetch origin`。工作區乾淨且目前分支已設定追蹤分支時，執行 `git pull --ff-only` 並確認同步結果，再開始任務。若工作區有未提交的改動、分支未設定追蹤分支，或無法快轉更新，先回報狀況並保留本機改動。

使用臺灣繁體中文撰寫專案文件及玩家介面。遊戲規則集中在 Godot 專案內，Windows 與網頁共用。開發時維持 Godot 4.7.1、GDScript 及 Compatibility 渲染模式，並分別驗證兩種匯出。發布、上傳、推送和付費須另取得授權。

- 需求以 [專案規格](docs/PROJECT_SPEC.md) 為準。
- 階段與驗收見 [開發 Roadmap](docs/PROJECT_ROADMAP.md)。
- 目前進度以 [下一步交接](docs/NEXT_TASK_HANDOFF.md) 為準；[階段狀態](docs/STAGE_STATE.yaml) 只記錄計畫階段與形式放行狀態。
- 技術與設計取捨見 [決策紀錄](docs/DECISIONS.md)。
- 從 [下一步交接](docs/NEXT_TASK_HANDOFF.md) 查閱未完成項目。
