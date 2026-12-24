# 燼夜墓城 Ashen Realm

俯視角暗黑奇幻動作 RPG，Godot 4.8（Metal）製作，模型以 [sculta](https://github.com/wrong-nebula/sculta) 產生。

    godot --path .          # 遊玩（第一次先執行 godot --headless --import）
    tests/run.sh            # 自動測試：單元測試＋三個 seed 完整通關模擬，平行執行

操作：左鍵移動／攻擊／拾取，右鍵按住旋風斬，WASD 移動，1–4 技能，空白鍵閃避，Q 藥水，E 拾取，I 行囊，K 技能樹，Esc 選單。

| 工具 | 用途 |
|---|---|
| `tools/build_assets.sh [名稱…]` | 由 `tools/assets/*.sculta` 重建 GLB 並烘焙 AO |
| `godot --script res://tools/char_sheet.gd -- hero brute` | 角色多姿勢檢視圖 |
| `godot --script res://tools/ui_shots.gd` | 介面截圖 |
| `godot -- --bot --shots --secs=20` | 自動遊玩並截圖 |
| `godot -- --bot --bench --secs=7` | 30 敵群戰效能量測 |

效能數據見 `reports/performance.md`，進度見 `TASKS.md`。

## 打包 macOS App

需要 Godot 4.8 的 export templates。

```sh
mkdir -p build && godot --headless --export-release macOS build/AshenRealm.app
```

產出為 ad-hoc 簽章、未公證，只適合在自己的 Mac 上執行。
