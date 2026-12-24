# Ashen Realm — 暗黑風 3D ARPG 開發清單

## 1. 專案目標

開發原創暗黑奇幻 3D ARPG，先交付高品質、可完整遊玩的垂直切片（Vertical Slice），再逐步擴充內容。不複製既有遊戲的角色、地圖、介面、美術或其他專有資產。

- 平台：macOS ARM64（Mac mini M4，16 GB RAM）
- 引擎：Godot 4，Forward+，優先使用原生 Metal（依實際版本與裝置驗證）
- 程式語言：GDScript；依 Profiling 結果導入 C++ GDExtension
- 資產管線：Blender Python、程序化生成及有合法使用權的資產
- 模式：離線單人
- 效能目標：1920×1080、60 FPS，平均 Frame Time 16.67 ms 以內
- 第一版規模：六種技能、三種敵人、一個多階段 Boss、約 10 分鐘的地城、至少 30 名敵人參與戰鬥

上述數值為驗收目標，並非已驗證的效能成果。

## 2. 任務執行順序

| 優先級 | 階段 | 交付成果 | 主要依賴 |
|---|---|---|---|
| P0 | 基礎架構與可玩原型 | 可移動、可執行的 3D 場景 | 無 |
| P1 | 核心戰鬥 | 可完成即時戰鬥 | P0 |
| P2 | 美術與渲染 | 高品質戰鬥場景 | P0、P1；美術規範可提前 |
| P3 | 地城與遊戲循環 | 完整地城 Vertical Slice | P1、P2 |
| P4 | 完整遊戲系統 | 角色成長與存檔 | P3 |
| P5 | 品質與效能 | macOS Release Build | P0–P4；測試及 Profiling 自 P0 起持續執行 |

## P0 — 基礎架構與可玩原型

- [x] P0-01：檢查 Godot、Blender、Git、編譯工具環境（Godot 4.8、Git 可用；沒有 Blender）
- [x] P0-02：建立 Godot 專案及 Git Repository
- [x] P0-03：建立模組化目錄與資料驅動架構
- [x] P0-04：建立 Forward+ / Metal 渲染測試場景
- [x] P0-05：建立 3D 等距視角攝影機與平滑跟隨
- [x] P0-06：實作 WASD 與滑鼠點擊移動
- [x] P0-07：實作角色碰撞與地形導航
- [x] P0-08：建立第一個暗黑風測試房間
- [x] P0-09：建立啟動、截圖、測試自動化腳本

**驗收條件：**遊戲能在 macOS ARM64 啟動，角色可以自由移動，攝影機正常跟隨；保存可重現的啟動命令及測試截圖。

## P1 — 核心戰鬥系統

- [x] P1-01：建立 Entity、Health、Damage 系統
- [x] P1-02：實作近戰普通攻擊
- [x] P1-03：實作 Hitbox / Hurtbox 判定
- [x] P1-04：實作角色戰鬥狀態機
- [x] P1-05：實作敵人追蹤、攻擊與死亡
- [x] P1-06：實作閃避、衝刺與無敵時間
- [x] P1-07：建立技能、冷卻及資源消耗框架
- [x] P1-08：完成六種原創主動技能
- [x] P1-09：完成三種敵人職能：近戰、遠攻、重裝
- [x] P1-10：加入擊退、受擊停頓、震動、傷害數字
- [x] P1-11：建立敵人生成與群體戰鬥機制

**驗收條件：**角色能使用六種技能對抗至少 30 名敵人，攻擊、受擊、冷卻與死亡正確運作。

## P2 — 高品質美術與渲染

- [ ] P2-01：建立原創暗黑奇幻美術規範（建議在 P0 同步開始）（沒有獨立的規範文件）
- [x] P2-02：建立 Blender Python 資產生成管線（改用 sculta，不含 Blender）
- [x] P2-03：製作主角 3D 模型與骨架
- [x] P2-04：製作怪物模型與骨架
- [x] P2-05：實作 Idle、Walk、Run、Attack、Death 動畫
- [x] P2-06：建立石材、金屬、皮革等 PBR 材質
- [x] P2-07：建立哥德式建築與地城模組
- [x] P2-08：加入動態陰影、環境光遮蔽與體積霧（陰影與體積霧完成；SSAO 太耗時，改用烘焙頂點 AO）
- [ ] P2-09：建立火焰、冰霜、閃電及魔法 GPU 粒子（火焰、冰霜、神聖粒子完成；沒有閃電）
- [x] P2-10：加入地表火焰、碎片與戰鬥環境特效
- [x] P2-11：建立自動截圖與 AI 視覺品質審查流程
- [ ] P2-12：替換所有主要畫面中的占位模型（角色與場景為正式模型；掉落物、敵方投射物與隕石仍是基本幾何體）

**驗收條件：**完成具有一致原創美術風格的高品質戰鬥場景；主要角色、場景與特效沒有占位素材。保存代表性遊戲截圖並驗證可讀性、材質、光影、動畫及效能。

## P3 — 地城與核心遊戲循環

- [x] P3-01：建立 Seed-based 地城生成器
- [ ] P3-02：建立房間、走廊與門的組合規則（房間與走廊完成；沒有可開關的門）
- [x] P3-03：生成敵人、寶箱與探索事件
- [x] P3-04：實作多階段地城 Boss
- [x] P3-05：建立道具與裝備資料模型
- [x] P3-06：實作隨機掉寶與裝備稀有度
- [x] P3-07：實作隨機裝備詞綴
- [x] P3-08：實作背包、拾取與裝備替換
- [x] P3-09：實作裝備屬性對戰鬥的影響
- [x] P3-10：建立死亡、重生與地城完成機制

**驗收條件：**玩家可完成約 10 分鐘的地城探索、戰鬥、拾寶、裝備強化及 Boss 挑戰；同一 Seed 可重現地城。

## P4 — 完整遊戲系統

- [x] P4-01：建立經驗值與角色等級
- [x] P4-02：建立能力值與屬性計算系統
- [x] P4-03：實作原創技能樹
- [x] P4-04：實作被動技能與技能升級
- [x] P4-05：設計原創暗黑奇幻風格 HUD
- [x] P4-06：建立背包、角色及技能介面
- [ ] P4-07：建立地圖與小地圖（有小地圖；沒有全地圖）
- [x] P4-08：建立主選單與遊戲設定
- [x] P4-09：實作存檔與讀檔
- [x] P4-10：建立資料版本與存檔相容機制

**驗收條件：**具備完整的單人角色成長循環；重新啟動後可繼續遊玩，保留等級、技能與裝備。

## P5 — 效能與品質最佳化

- [x] P5-01：建立固定的效能 Benchmark 場景
- [x] P5-02：測量 CPU、GPU Frame Time、FPS 與記憶體
- [ ] P5-03：實作 Frustum Culling、LOD 與遮蔽最佳化（視錐剔除與 LOD 完成；未做遮蔽剔除）
- [x] P5-04：最佳化大量敵人的 AI 更新與導航
- [ ] P5-05：使用 Object Pool 管理粒子、投射物及敵人（只有粒子與血跡使用池；投射物與敵人未使用）
- [x] P5-06：最佳化 Shader、材質與 Draw Call
- [x] P5-07：依 Profiling 結果決定是否導入 C++ GDExtension（GPU 為瓶頸，邏輯約 0.4 ms，不需要 C++）
- [x] P5-08：建立戰鬥、裝備、存檔自動化測試
- [ ] P5-09：建立 Git CI Build 與 Regression Test（只有本機 tests/run.sh，沒有 CI）
- [x] P5-10：輸出 macOS ARM64 Release Build（ad-hoc 簽章、未公證；M1 實機可開啟；打包版未量測有視窗時的 FPS）

**驗收條件：**在 Mac mini M4 上實測 1080p／60 FPS 目標，記錄平均 FPS、Frame Time 分布、記憶體用量、設定及測試場景。關鍵遊戲流程通過測試，無已知阻斷性錯誤。

## 3. 美術方向

- 原創暗黑奇幻世界觀、寫實中世紀與哥德式建築。
- PBR 寫實材質、動態光影、體積霧、環境細節。
- 高品質角色骨架動畫及明確的攻擊前兆、受擊回饋。
- 清楚的戰鬥辨識度優先於過量粒子與後處理效果。
- 使用原創模型、程序化生成素材，或經授權的資產；記錄資產來源及授權。
- P0 可使用占位素材，但 P2 驗收時替換所有主要占位模型。

## 4. 建議 Multi-Agent 分工

| Agent | 職責 |
|---|---|
| Director / Architect | 任務排程、介面契約、架構與整合 |
| Graphics | Metal、Shader、PBR、GPU 粒子 |
| Gameplay | 角色、戰鬥、技能、怪物 AI |
| Technical Artist | Blender、模型、材質、動畫 |
| Level Designer | 地城生成、Boss、遊戲平衡 |
| UI | HUD、背包、角色及技能樹 |
| Visual Critic | 實際截圖分析、美術品質審查 |
| QA & Performance | 自動測試、Profiling、Regression |

可用 Subagents 時，僅將互不衝突的工作平行化，由 Director 負責整合及驗收；若無法使用 Subagents，依序執行即可。

## 5. 建議專案結構

```text
AshenRealm/
├── AGENTS.md
├── CLAUDE.md
├── TASKS.md
├── ARCHITECTURE.md
├── GAME_DESIGN.md
├── ART_DIRECTION.md
├── project.godot
├── src/
│   ├── core/
│   ├── character/
│   ├── combat/
│   ├── skills/
│   ├── ai/
│   ├── dungeon/
│   ├── inventory/
│   ├── progression/
│   ├── rendering/
│   └── ui/
├── assets/
│   ├── models/
│   ├── materials/
│   ├── textures/
│   ├── animations/
│   └── vfx/
├── scenes/
├── shaders/
├── data/
├── tools/
│   ├── blender/
│   ├── screenshot/
│   └── benchmark/
├── tests/
└── reports/
    ├── screenshots/
    ├── performance/
    └── test_results/
```

## 6. Claude Code 自主開發閉環

1. 讀取任務清單，選擇依賴已滿足的最高優先級未完成任務。
2. 定義實作範圍與驗收條件。
3. 實作功能及所需原創資產。
4. Build、Launch，執行測試、截圖及必要的 Profiling。
5. 以實際遊戲截圖檢查畫質，確認戰鬥辨識度及介面。
6. 若驗收失敗，修正並重新測試。
7. 驗收通過後更新 TASKS.md，保存測試證據並 Git Commit。
8. 繼續下一項任務；若遇到阻礙，記錄原因及替代方案。

### Definition of Done

- 功能已實作且可執行，不只是文件或 pseudocode。
- 相應測試通過，或如實記錄無法執行的驗證。
- 相關視覺功能提供實際遊戲截圖。
- 沒有新增已知阻斷性錯誤。
- 更新任務狀態及測試記錄，並建立 Git Commit。
- 沒有未經授權的專有素材。

## 7. 開發里程碑

| 里程碑 | 完成範圍 | 交付成果 |
|---|---|---|
| M1 | P0 | 可操作的 3D 原型 |
| M2 | P1 | 可玩的即時戰鬥 |
| M3 | P2 | 高品質視覺展示 |
| M4 | P3 | 完整地城 Vertical Slice |
| M5 | P4 | 完整角色成長循環 |
| M6 | P5 | 可發行的測試版本 |

優先完成 M1–M3，再擴充地圖、職業與劇情。所有里程碑依實際驗收結果決定，不承諾固定完成日期。

## 8. Claude Code Master Prompt

```text
Read CLAUDE.md, AGENTS.md and TASKS.md when available.
If the project documents do not exist, initialize them during P0.

Start implementing the highest-priority unfinished task whose
dependencies are satisfied. Continue autonomously toward the
acceptance criteria in TASKS.md.

Development rules:

1. Respect task dependencies and priority order.
2. Implement working features, not just documentation or pseudocode.
3. Keep the game runnable after every milestone.
4. Build, launch, test and capture screenshots.
5. Evaluate visual quality using actual screenshots.
6. Fix runtime errors, gameplay defects and visual problems.
7. Measure CPU, GPU frame time and memory usage.
8. Update TASKS.md only after verifying acceptance criteria.
9. Create a Git commit for every validated milestone.
10. Use specialized subagents for independent tasks when available.
11. Do not copy proprietary game assets or existing game designs.
12. Do not stop at a primitive prototype.
13. If blocked, document the blocker and continue with independent tasks.
14. Never fabricate test, screenshot or performance results.
15. Request approval when required; do not bypass permissions.

The final deliverable is a polished, playable, original dark fantasy
3D ARPG vertical slice running natively on Apple Silicon.

Begin with P0 now.
```
