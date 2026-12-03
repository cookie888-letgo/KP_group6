# 成员一交付说明 & 小组接口契约

游戏名：**The Clockwork Vault**（发条金库）
一句话玩法：拿到上锁宝库里的 **Sunstone（太阳石）**，带回入口大厅；火把烧完、血量归零或超时就输。

---

## 一、我（成员一）负责什么

对照分工表，我主负责三块、协助两块：

| 分工表任务 | 我的角色 | 对应文件 |
|---|---|---|
| Prolog 游戏开发 | 主负责 | `game/` 下全部 7 个 `.pl` |
| 知识库构建 | 主负责 | `game/knowledge_base.pl` |
| 游戏交互界面 | 主负责 | `game/interface.pl` |
| 游戏整体设计 | 参与 | 本文档 + 游戏规则 |
| 代码集成 | 协助 | 下面的接口契约 |
| 游戏测试 | 协助 | 自测赢/输各一局 |
| Report 技术内容 | 参与 | 第五节"评分点对照"可直接抄进报告 |

**其他成员**：PDDL 建模 / Pyperplan 调用 / 计划执行验证（成员二），动态规划 / 多敌人协作（成员三），测试用例与记录 / report 汇总 / transcript / PPT / 打包（成员四）。我只预留接口，不写他们的文件。

---

## 二、怎么跑（全在 D 盘）

- SWI-Prolog 11.0.1 便携版装在 `D:\Tools\swipl`，**没有运行安装程序、C 盘没有写入**。
- `D:\Tools\swipl\bin` 已加入用户 PATH，新开终端直接敲 `swipl` 即可。
- 双击 `run.bat`（自动查找 swipl，别人机器上无需改路径），或在项目根目录执行：

```
swipl -q -g "start,halt" clockwork_vault.pl
```

- `start.` 固定随机种子（保证 transcript 的获胜流程可复现）；`start_random.` 用当前时间做种子，每局不一样。
- 命令是自然语言，不用写 Prolog 语法：`go north` / `n` / `take key` / `drop gem` / `use potion` / `inventory` / `map` / `look` / `help` / `quit`。
- 程序会**回显玩家输入的每一行命令**，所以把输出重定向到文件就能得到"带命令 + 带响应"的完整运行记录。根目录的 `demo_transcript.txt` 是我跑的一局示例，成员四做正式 `transcript.txt` 时可以直接参考格式。

---

## 三、目录与架构决策

按参考架构保留 `game/` 下 7 个文件名不改，因为分工表和成员三的集成都按这套名字来，改了会对不上。做的"更简洁"是**技术层面**：

1. **不用 Prolog 的 module（模块）系统**。一旦分模块，动态事实就得写成 `kb:at(...)` 这种带前缀的形式，成员三的 `state_converter.pl` 读 KB 会很痛苦。现在 7 个文件共用一个命名空间，谁都能直接读。
2. **动态事实只在 `knowledge_base.pl` 里声明一次**，别的文件不许自己 `assert`，一律通过 `kb_*` 接口读写。
3. **星型加载**：只有 `game/main.pl` 加载其余 6 个文件，文件之间互不 `consult`。加载顺序固定为
   `world → knowledge_base → inventory → player → game_rules → interface`。
4. `main.pl` 用 `prolog_load_context(directory, ...)` 拼路径，**不依赖当前工作目录**，换台电脑、换个盘符都能跑（作业明确要求可移植）。
5. 根目录的 `clockwork_vault.pl` 就是作业要的 "game name.pl"，它只加载 `game/main.pl`。

```
clockwork_vault.pl        <- 作业要求的 game name.pl / start. 入口
run.bat                   <- 一键启动（自动找 swipl）
INTEGRATION.md            <- 本文件
成员一二统一裁决-回合与敌人动作.md  <- 小组规则裁决（v2 依据）
game/
  main.pl                 入口及主循环（start/0）
  knowledge_base.pl       知识库：动态事实 + 对外接口
  world.pl                地图及环境（坐标算术、随机事件）
  player.pl               玩家行为
  inventory.pl            背包系统（列表 + 负重算术）
  game_rules.pl           胜负规则、计分、敌人回合
  interface.pl            命令解析、地图绘制、状态栏
planning/   ← 成员二（尚未创建）
adversary/  ← 成员三（尚未创建）
tests/ docs/ ← 成员四（尚未创建）
```

---

## 三·五、v2 规则裁决（成员一 / 成员二，2026-12-03）

> 依据根目录 `成员一二统一裁决-回合与敌人动作.md`。**这是小组唯一硬规则，不得各改各的。**

**总纲：1 个玩家回合 = 玩家 1 个成功推进世界的动作 = 联合计划执行 1 个 PDDL 动作。**
顺序不变：玩家动作 → `check_outcome` → 敌人 1 步 → `check_outcome`。

| 问题 | 裁决 | 成员一改在哪 |
|---|---|---|
| 小偷 3 步夺宝、玩家第 4 回合才拿到宝 | 敌人**永远进不了 vault**（`move` 加 `\+ locked(To,_)`：**目标上锁一律禁入，与敌人是否持有 key 无关**）；`take` 禁止拿 sunstone / key；判负改成「敌人持 sunstone **且已离开 vault**」才算 "got away" | `knowledge_base.pl` 两处 + `game_rules.pl` 一处 |
| 规划 attack 后同房间遭遇扣两次血 | **钩子成功接管时不再调用 `resolve_encounters`** —— 世界里每件事都来自 plan 里的显式动作；钩子缺失/失败/抛错、回退内置敌人时才保留遭遇 | `game_rules.pl` 的 `adversary_turn/0` |
| 撞墙 / 捡空气等无效操作让敌人白走一步 | 主循环改按 `turn_count` 是否 +1 判定，不再靠命令白名单 | `main.pl` 的 `game_loop/0` |
| 联合计划每回合执行几步 | **1 步**（不是每个敌人各 1 步、更不是整条 plan 一次跑完） | 引擎级硬保证：`knowledge_base.pl` 的 1 步预算 |

**为什么必须是 1 步**：固定种子赢局要 6 个玩家动作，而小偷从 shrine 到 vault 只要 2 步移动 + 1 次 take = 3 个动作；整条 plan 一次跑完 → 第 1 回合就判负，作业要求的"transcript 必须展示赢局"直接不可能。而且成员三的「计划失效 / 动态重规划」依赖"执行期间世界会变"，一次跑完就没有失效可检测。

**v3 适用范围注明**：「敌人禁入 vault」只作用于 `api_*`（PDDL 规划动作）路径，且是**绝对禁入**（与 key 无关，不是「敌人没钥匙」）；`builtin_adversary_tick` 直接调 `kb_move`，**内置随机敌人仍可能走进 vault**（实测 200 次里 30 次）。这是刻意保留的兜底基线，不影响「太阳石只准玩家取得」，报告里别写成「任何敌人都进不了 vault」。

**v3 回退修正**：钩子先执行了 1 个规划动作、随后失败/抛错时，不再回退内置敌人（否则同一回合重复驱动）。判据是 `enemy_actions_left < enemy_action_budget`。三种场景的验收见 `verify_member3.pl` [4] 组。

**双敌配合场景（v3 按成员三退回意见调整）：`Hold the corridor, then switch to hunt`（驻守 → 转追击）** —— **保留 A**，敌人不抢宝。
- **阶段 A**（玩家未持 sunstone）：联合 goal `(and (guarded vault) (blocked library))`。**顺序**：`chaser` 先 `cellar → library` **驻守**回程必经点，`thief` 再 `shrine → passage` **驻守**宝库外（或先去 crypt 取 gem，一个合法且能在 transcript 里验证的 `take`）。**统一写「驻守」**：敌人站在房间里**仍允许玩家通行**，不阻挡移动、也不自动触发同房间遭遇（钩子成功时一切来自 plan 的显式动作）。**把 `move(chaser,cellar,library)` 产生的 `blocked(library)` 写成 `move(thief,shrine,passage)`（驻守宝库外）的前置依赖**，两个敌人的动作在同一条联合计划里交错 —— 老师问"哪里体现协作"就指这一行。⚠️ 旧稿让小偷从 passage 直冲 vault 是错的：vault 对 `api_*` 绝对禁入，该动作恒非法。
- **阶段 B**（玩家取得 sunstone，或 turn ≥ 4）：`kb_set_role(thief, chaser)`。**v3.1 时间线定案**：标准 6 步赢局第 6 回合先判赢、当回合无敌人动作，阶段 B 只有第 4、5 两次敌人行动，从驻守位出发不够双点驻守。故**标准路线只演示单线追击一条回程**（goal 收窄为 `(chasing entrance)` 或 `(blocked library)`）；`(and (blocked library) (blocked gallery))` 双点驻守**移到更长的演示路线**（玩家绕路、多给敌人回合），不作为标准 transcript 验收项。
- 阶段 A 里若规划器仍产出 `move(...,vault)`（**恒非法，`api_*` 绝对禁入，与 key 无关**）→ `fallback.pl` 降级为 `wait` / 改抢 gem，这是「非法动作备用策略 + 计划失效检测」的可复现实例。
- **开局那份默认 `problem.pddl` 必须单独交一份**（动态生成也要附默认版，是硬提交文件）。
- **攻击冷却（v3 全队口径）**：上一回合只要有任一敌人 `attack` 生效，本回合所有 `attack` 都被引擎拒绝 —— 见 `attack_cooldown_mode(team)` + `attack_event/2`。**v3.1 新增公开查询** `kb_attack_ready(-Ready)` / `kb_attack_cooldown_mode(-Mode)`，成员三生成动态 problem.pddl 时直接读，判据与 `legal_action(attack)` 同源。**冷却只约束 `api_*` 规划攻击**；内置回退的 `resolve_encounters` 同房间遭遇不写 `attack_event`，不受限制。`kb_snapshot/1` 仍是 9 参数。成员二请在 `domain.pddl` 同步加前置。要换口径改一个词：`team` / `per_enemy` / `none`。

**成员一这次只动 3 个文件的几处接口语义**，不改静态世界、不改游戏规则文案、不改内置输赢结果：
- `game/knowledge_base.pl`：`legal_action(move)` 加 `\+ locked(To,_)`（绝对禁入）；`legal_action(take)` 改查 `player_only_item/1`（`sunstone` + `key`）；新增 1 步动作预算与 `kb_enemy_actions_left/1`；**v3.1** 再加公开只读 `kb_attack_ready/1` + `kb_attack_cooldown_mode/1`。
- `game/game_rules.pl`：`adversary_turn/0` 分两路；`lose_condition` 的 sunstone 条件加「已离开 vault」。
- `game/main.pl`：敌人回合判据改成比较 `kb_turn(T0)/kb_turn(T1)`。

**验收状态（v3）**：内置版 `demo_transcript.txt` 与改动前**规范化换行后逐字节一致**（固定种子赢局，Turn 6 `YOU WIN`，得分 176）；`verify_member3.pl` 两套 **60 项断言全 PASS**（内置 37 + 集成 23，含回退三场景、全队冷却、v3.1 四项定案、端到端）。`kb_snapshot/1` 形状仍是 9 参数，成员二已写好的状态转换代码不用改一条。

---

## 四、给成员二 / 成员三的接口（重要）

他们的代码要读我的世界状态、还要把敌人动作写回来。**请只用下面这组谓词**，不要直接碰 `at/2`、`hp/1` 这些内部事实。

### 4.1 只读：`kb_*`（`state_converter.pl` 用）

| 谓词 | 返回 | 说明 |
|---|---|---|
| `kb_snapshot(-State)` | `kb(Turn,Room,Inv,HP,Torch,Status,Items,Advs,Visited)` | **推荐**：一次拿全，直接转 PDDL 状态 |
| `kb_player_room(-R)` / `kb_adversary_room(+A,-R)` | 房间 id | 玩家 / 敌人位置 |
| `kb_item_room(+I,-Where)` | 房间 id / `held` / `none` | 物品在哪（含是否在玩家背包） |
| `kb_inventory(-List)` | 玩家背包列表 | |
| `kb_at(-Thing,-Room)` / `kb_room(-R)` / `kb_connection(-A,-Dir,-B)` | | 遍历整个世界用 |
| `kb_adversary(-A)` / `kb_adversary_role(+A,-Role)` / `kb_carried(+A,-I)` | | 敌人清单、当前角色（thief/chaser）、手上赃物 |
| `kb_turn/1` `kb_hp/1` `kb_torch/1` `kb_status/1` `kb_visited/1` `kb_max_turns/1` | | 回合、资源、状态、已探明房间 |
| `kb_enemy_actions_left(-N)` | 0 或 1 | 本回合联合计划还剩几个动作额度（v2 新增） |
| `kb_attack_ready(-Ready)` | `true` / `false` | **v3.1 新增**：本回合全队能否规划攻击（只反映冷却这一项，判据与 `legal_action(attack)` 同源）。生成动态 problem.pddl 时直接读 |
| `kb_attack_cooldown_mode(-Mode)` | `team`/`per_enemy`/`none` | **v3.1 新增**：当前生效的冷却口径 |

房间 id：`entrance gallery armory library vault crypt cellar passage shrine`（3×3 网格）。
物品 id：`key torch potion gem scroll sunstone`。敌人 id：`thief` / `chaser`。

### 4.2 写入：`api_*`（`action_executor.pl` 用）

```
api_validate_action(+Action, -Result)   % Result = ok | illegal(Action)，只读不改世界
api_execute_action(+Action, -Result)    % 先校验，合法才执行
```

动作格式（成员二把 PDDL 动作映射成这些 term 即可）：

| 动作 | 含义 | 合法条件 |
|---|---|---|
| `move(Adv, From, To)` | 敌人移动一格 | 敌人在 From、From/To 相邻，**且 To 不是上锁房间**（`api_*` **绝对禁入**，与敌人是否持有 key 无关） |
| `take(Adv, Item, Room)` | 敌人拿走地上物品 | 敌人与物品同房间，**且 Item 不能是 `sunstone` / `key`**（`player_only_item/1`，玩家专属） |
| `drop(Adv, Item, Room)` | 敌人放下物品 | 物品在敌人手上 |
| `attack(Adv, Room)` | 敌人攻击玩家 | 敌人与玩家同房间 |
| `wait(Adv)` | 原地等待 | 敌人存在 |

**v2 / v3 四条新增约束（务必看）**：
1. 每个玩家回合**最多执行 1 个** `api_execute_action` 动作；第 2 个起返回 `illegal(action_budget_used)`，世界不变。额度在每个玩家有效动作后自动补满，不用你们自己计数。
2. `move(..., vault)` 恒为 `illegal(...)`（**仅 `api_*` 路径**，且**与 key 无关**；内置随机敌人绕过此检查）—— 这正是裁决给你们留的「非法动作 / 无解备用策略」触发点，`fallback.pl` 要能降级为 `wait` 或重规划。domain 里请把 vault 从敌人可达房间**排除**，别写成「有 key 就能进」。
3. `take(..., sunstone, ...)` 与 **`take(..., key, ...)` 恒为 `illegal(...)`**（v3.1 保护钥匙：key 是进 vault 的唯一凭证，被抢走会卡关）。「敌人带宝离开 vault 才判负」只作防御性兜底。
4. **v3 攻击冷却（全队口径）**：上一回合只要有任一敌人 `attack` 生效，本回合所有 `attack(Adv,Room)` 都返回 `illegal(...)`；连续两回合不能打，隔一回合可以。由引擎校验，成员二请在 `domain.pddl` 同步加前置。**v3.1**：用 `kb_attack_ready/1` 可在生成 plan 前先查；**冷却只管 `api_*` 规划攻击，内置同房间遭遇不受限**。
5. **v3.1 钥匙保护**：`key` 玩家专属，敌人恒不可取。成员二**不需要为此改任何东西**（只是少一个可抢物品）。

这正好对应作业 20 分的"动作合法性验证"：我这边提供**底层世界合法性**，成员二在其上做**计划层验证 + 非法动作/无解的备用策略**，两层不冲突。

### 4.3 接管敌人回合（钩子）

`game_rules.pl` 的 `adversary_turn/0` 是**两路**的：

- **钩子成功接管**（定义了 `pddl_adversary_tick/0` 且本回合成功执行）：只跑 plan 里的显式动作，**引擎不再自动追加伤害或同房间遭遇**。所以 plan 里一次 `attack` 只扣一次血，transcript 里也不会出现两条措辞不同的伤害行。世界里发生的每一件事都能在 plan 里找到对应动作。
- **钩子缺失 / 失败 / 抛错、且本回合还没有规划动作生效**：回退到我内置的随机敌人 + `resolve_encounters/0`（内置演示路径行为与改动前完全一致，也保住"钩子挂了游戏还能跑"这条底线）。
- **v3 例外**：钩子**先执行了 1 个规划动作、随后才失败/抛错**时，动作已生效，本回合**不再回退**（否则同一回合既有 plan 动作又有内置动作）。判据是引擎动作预算 `enemy_actions_left < enemy_action_budget`。

所以成员二/三**不用改我的任何文件**，只要在他们的模块里定义 `pddl_adversary_tick/0`、每次只执行联合计划的 **1 个动作**并按 4.2 写回即可。另外 `adversary_role/2` 是动态事实，成员三做阶段 B 的角色切换时，调用 `kb_set_role/2` 就能改。

### 4.4 集成时的加载顺序（成员三）

```
:- ensure_loaded('game/main.pl').        % 我的世界 + 接口
:- ensure_loaded('planning/...').        % 成员二
:- ensure_loaded('adversary/...').       % 成员三（定义 pddl_adversary_tick/0）
```
之后照常 `start.`。

---

## 五、评分点对照（写 Report 技术内容时可直接用）

作业 30 分的 Prolog & KB，逐条落到：

| 作业要求 | 实现位置 |
|---|---|
| 动态事实并正确管理 | `knowledge_base.pl`：`at/2 inventory/1 hp/1 torch_fuel/1 turn_count/1 game_status/1 visited/1 adversary_role/2 carried_by/2 enemy_actions_left/1 attack_event/2`，全部 `retractall` + `assertz` 初始化，集中在一个文件 |
| 赢/输规则 | `game_rules.pl`：`win_condition/0`（带 Sunstone 回 entrance）、`lose_condition/1`（血量 / 火把 / 超时 / 敌人持宝离开 vault 四种） |
| 复杂背包（列表） | `inventory.pl`：`select/3 memberchk/2 length/2 sum_list/2 findall/3`；4 格 + 负重 6 双重限制，Sunstone 重 3 迫使玩家取舍 |
| 随机性 / 不确定性 | `world.pl` 环境事件（落石/燃料/异象）、`game_rules.pl` 敌人随机游荡与 60% 追击、遭遇伤害随机、`start_random/0` 换种子 |
| 算术函数 | `world.pl` 坐标算连通、曼哈顿距离；`player.pl` 火把消耗；`inventory.pl` 负重；`game_rules.pl` 计分公式；`interface.pl` 地图行号 `Y is 4-Y0` |
| 界面 | `interface.pl`：自然语言命令、ASCII 3×3 地图（只显示探明房间）、每回合状态栏、房间描述/出口/物品/危险提示 |
| `start/0` 打印命令 | `main.pl` 的 `start/0` 调用 `print_commands/0` |

游戏内文本全部英文（课程/report/transcript 都是英文，同时避开 Windows 终端中文编码坑）；代码注释是中文，方便小组自己看懂。

---

## 三·六、v3.1 定案（成员一，2026-12-03）：回应《给成员一｜12.03 v3 复测与待确认事项》

成员三复测 36 项全通过后留下 4 个"待确认项"。**成员一逐条定死如下，不再留待确认**，这是小组唯一口径：

| # | 成员三的问题 | 成员一定案（唯一口径） |
|---|---|---|
| 1 | 三份文档还把协作依赖写成「小偷从 passage 直冲 vault」；实测**持钥匙也进不了 vault** | **禁入 vault 是绝对规则**：`legal_action(move)` 用 `\+ locked(To,_)`，目标房间上锁就一律禁入，**与敌人是否持有 key 无关**。协作例子统一为 `move(chaser,cellar,library)` → `move(thief,shrine,passage)` **驻守**，阶段 A 按「禁入宝库」处理，**所有可执行规划动作里不再出现 `move(...,vault)`**，也不写「有钥匙即可进」 |
| 2 | 想要一个公开只读查询，读「本回合全队能不能攻击」 | 新增 `kb_attack_ready(-Ready)`（`true`/`false`）与 `kb_attack_cooldown_mode(-Mode)`。判据与 `legal_action(attack)` **同源**；`true` **只表示本回合不会因冷却被拒**，攻击仍须满足同房间、每回合 1 步额度等其它条件。`kb_snapshot/1` **仍是 9 参数**，成员二状态转换代码一行不用改。**冷却只约束 `api_*` 规划攻击**；内置回退的 `resolve_encounters` 同房间遭遇不写 `attack_event`，**不受冷却限制** |
| 3 | 玩家先去 gallery 拿火把，追兵可趁两回合取走 key，玩家进不了 vault 卡关；建议 A 方案保护钥匙 | **定 A 方案：保护钥匙**。`key` 与 `sunstone` 同列 `player_only_item/1`，`api_*` 路径敌人恒不可取。理由：key 是进 vault 的唯一凭证，被抢走玩家没有任何夺回机制 → 死锁。引擎层已保护，但**成员二仍须在 PDDL domain 排除敌人 `take(key)` 动作**，否则规划器会产出注定被引擎拒绝的动作、白耗每回合唯一 1 步（与 attack 冷却前置同理）；玩家拿 key 走 `player.pl`、不经 `legal_action`，**内置赢局路线完全不受影响** |
| 4 | 标准路线阶段 B 只剩第 4、5 两次敌人行动，从驻守位出发不够同时驻守 library + gallery | **标准 6 步赢局路线只演示「单线追击一条回程」**（阶段 B goal 收窄为 `(chasing entrance)` 或 `(blocked library)` 一条）。`(and (blocked library) (blocked gallery))` **双点驻守移到更长的演示路线**（玩家绕路、多给敌人回合），不作为标准 transcript 的验收项。第 6 回合主循环先判赢、当回合无敌人动作，这一条不变 |

**成员一最终规则汇总（v3.1，勿再各改各的）**：
1. 一个玩家回合 = 联合计划 1 个动作；敌人回合数 = 玩家有效动作数（`turn_count` 是否 +1 判定）。
2. `api_*` 路径：上锁房间（vault）**绝对禁入**；`sunstone` 与 `key` **玩家专属**、敌人恒不可取；`take` **只能取定义过的游戏物品**（玩家/敌人不可被取，v3.2）；每回合至多 1 步；全队攻击冷却（上一回合任一敌人 attack 生效，本回合所有 attack 非法，隔一回合恢复）。
3. 钩子成功不叠加内置遭遇；钩子「先执行 1 个规划动作、随后失败/抛错」不回退内置。
4. 内置随机敌人是兜底基线，绕过上面所有 `api_*` 校验（仍可能进 vault、同房间遭遇照常扣血），**不受冷却限制**。
5. 标准路线阶段 B 单线追击；双点驻守属更长演示路线。

**算法没换、结果没变**：仍是 `api_*` 校验 + `pddl_adversary_tick` 钩子 + 内置随机敌人两路驱动；静态世界、计分公式、内置输赢结果一律未动。代码只改 `game/knowledge_base.pl` 一个文件（`player_only_item/1` 加 `key`、`legal_action(take)` 改查它并加 `item_start` 校验（v3.2）、新增 2 个只读查询、注释定性为绝对禁入）。内置版仍 `Turn 6 / 176 分`，`demo_transcript.txt` 逐字节一致；`verify_member3.pl` 扩到 **60 项断言全 PASS**（内置 37 + 集成 23，新增 [6]/[7] 组专测本轮 4 项）。

---

## 六、其他成员

- 成员二：`planning/` 下 PDDL domain / problem、`planner_runner.pl` 调 Pyperplan、`plan_parser.pl`、`action_validator.pl`、`action_executor.pl`、`fallback.pl`；**每次 tick 只执行 1 个动作**；domain 里把 vault 从敌人可达房间**排除**（绝对禁入，不是 key 前置）、`attack` 加**全队**冷却前置（与引擎一致）；problem.pddl 含两个敌人 + 联合 goal；**单独交一份开局默认 problem.pddl**。
- 成员三：`adversary/` 下状态转换、动态规划、阶段 B 用 `kb_set_role/2` 切角色、计划失效检测、多敌人协作，**统一接入正式敌人回合入口 `pddl_adversary_tick/0`**；每回合按局势重写 problem.pddl（生成时调 `kb_attack_ready/1` 决定是否把 `attack` 写进 plan）。**标准路线阶段 B 只演示单线追击，双点驻守用更长演示路线**。
- 成员四：`tests/`、`docs/`（report.pdf / transcript.txt / presentation.pptx / README.md），以及最终 ZIP 打包，命名 `JC4002-[CS|AI|BMIS]-Group-[组号].zip`。正式 transcript 必须是**集成后带双敌 plan 的赢局**，`demo_transcript.txt` 只作格式参考，不可直接交付。
