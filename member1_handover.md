# 成员一 · 工作交接与接口文档

> **我是本组成员一。**
> 按分工表，我主负责：**Prolog 游戏开发、知识库构建、游戏交互界面**；协助：代码集成、游戏测试。
> 本文档写给组内其他成员：说明我交了什么、怎么跑起来、以及你们的代码该怎么接上来。看不懂的地方直接找我。

---

## 一、一句话总结

我交了一个**能独立运行、能赢能输的完整 Prolog 文字冒险游戏**（作业 30 分的 Prolog & KB 部分），并且把你们（成员二/三的 PDDL 敌人）要用的接口全部留好了——**你们不用改我任何一行代码**，只要在你们自己的文件里调用接口或定义钩子即可。

游戏名：**The Clockwork Vault（发条金库）**
玩法：拿到上锁宝库里的 Sunstone（太阳石），带回入口大厅；火把烧完 / 血量归零 / 超时 / 宝石被偷 = 输。

---

## 二、我交了什么

| 文件 | 作用 |
|---|---|
| `clockwork_vault.pl` | 作业要求的 "game name.pl"，`start.` 入口（作业硬性要求） |
| `game/main.pl` | 主循环：读命令 → 执行 → 判胜负 → 敌人回合 |
| `game/knowledge_base.pl` | 知识库：全部动态事实集中在这里，对外提供 `kb_*` / `api_*` 接口 |
| `game/world.pl` | 地图：9 个房间 3×3 网格，连通关系由坐标算术推出，含随机环境事件 |
| `game/player.pl` | 玩家行为：go / take / drop / use |
| `game/inventory.pl` | 背包：列表实现，4 格 + 负重 6 双重限制 |
| `game/game_rules.pl` | 胜负判定、计分公式、敌人回合（含给你们留的钩子） |
| `game/interface.pl` | 界面：命令解析、房间描述、ASCII 地图、状态栏、结局 |
| `demo_transcript.txt` | 我跑的一局示例记录，成员四做正式 transcript 时参考格式 |

---

## 三、怎么跑

```
swipl -q -g "start,halt" clockwork_vault.pl
```

或双击 `run.bat`——它会自动寻找 SWI-Prolog（先查 PATH，再查常见安装位置），你们只要装好 SWI-Prolog（官网安装时让它加入 PATH）就能双击运行，**不用改任何东西**。

- `start.` 用固定随机种子，**每次结果都一样**（方便复现 transcript）；`start_random.` 用当前时间做种子，每局不同。
- 命令是自然语言：`go north` / `n` / `take key` / `drop gem` / `use potion` / `inventory` / `map` / `look` / `help` / `quit`。
- 程序会**回显玩家输入的每一行命令**，把输出重定向到文件就是一份完整 transcript：

```
swipl -q -g "start,halt" clockwork_vault.pl > transcript.txt
```

---

## 四、给你们的核心接口（重点看这里）

### 4.1 只读接口 `kb_*` —— 成员二的 `state_converter.pl` 用

想读世界状态（转成 PDDL 的 problem），**只准调这组**，不要直接碰 `at/2`、`hp/1` 这些内部事实：

```
kb_snapshot(-State)          % 推荐：一次拿全整个世界，直接转 PDDL
kb_player_room(-R)           % 玩家在哪个房间
kb_adversary_room(+A,-R)     % 敌人在哪个房间
kb_item_room(+I,-Where)      % 物品在哪：房间id / held(玩家背包) / none
kb_inventory(-List)          % 玩家背包列表
kb_hp(-H)  kb_torch(-F)  kb_turn(-N)  kb_status(-S)  kb_visited(-L)
kb_room(-R)  kb_connection(-A,-Dir,-B)   % 遍历地图
kb_adversary(-A)  kb_adversary_role(+A,-Role)  kb_carried(+A,-I)
kb_enemy_actions_left(-N)    % v2：本回合联合计划还剩几个动作额度（0 或 1）
kb_attack_ready(-Ready)      % v3.1：本回合全队能否规划攻击 → true / false
kb_attack_cooldown_mode(-M)  % v3.1：当前冷却口径 → team / per_enemy / none
```

房间 id：`entrance gallery armory library vault crypt cellar passage shrine`
物品 id：`key torch potion gem scroll sunstone`
敌人 id：`thief`（偷宝石）`chaser`（攻击玩家）

### 4.2 写入接口 `api_*` —— 成员二的 `action_executor.pl` 用

你们规划出的 PDDL 动作，映射成下面这些 term 交给我，我先校验合法性再执行：

```
api_validate_action(+Action, -Result)   % Result = ok | illegal(Action)
api_execute_action(+Action, -Result)    % 合法才真正改动世界
```

| 动作 | 含义 |
|---|---|
| `move(敌人, 从, 到)` | 敌人移动一格（必须相邻） |
| `take(敌人, 物品, 房间)` | 敌人拿走地上物品（同房间才合法；`sunstone` / `key` 玩家专属，恒非法） |
| `drop(敌人, 物品, 房间)` | 敌人放下手上的物品 |
| `attack(敌人, 房间)` | 敌人攻击玩家（与玩家同房间才合法） |
| `wait(敌人)` | 原地等待 |

非法动作返回 `illegal(Action)` 且**世界不会被改动**——这层是底层合法性，你们在计划层再做一层验证，两层正好对应作业的"动作合法性验证"要求。

**v2 / v3 裁决后新增的四条约束（2026-12-03，务必看）**：

1. **每回合最多 1 个动作**：一个玩家回合，联合计划只执行 1 个 `api_execute_action`；第 2 个起返回 `illegal(action_budget_used)`，世界不变。额度在每个玩家有效动作后自动补满，你们不用自己计数。
2. **`move(..., vault)` 恒为非法（仅 `api_*` 路径）**：这是**绝对禁入** —— `legal_action(move)` 用 `\+ locked(To,_)`，目标房间上锁就一律拒绝，**与敌人是否持有 key 无关**（不是「没钥匙才进不去」）。你的 `domain.pddl` 请把 vault 从敌人可达房间**排除**，别写成「有 key 就能进」。这正是 `fallback.pl` 的「非法动作 / 无解备用策略」触发点。**注意（v3）**：内置随机敌人 `builtin_adversary_tick` 直接调 `kb_move`、不经过 `legal_action`，仍可能走进 vault（实测 200 次里 30 次）；报告里别写成「任何敌人都进不了 vault」。
3. **`take(..., sunstone, ...)` 与 `take(..., key, ...)` 恒为非法**（v3.1）：`player_only_item/1` 把两件列为玩家专属。太阳石是任务目标；**钥匙是进 vault 的唯一凭证，被抢走玩家没有任何夺回机制会直接卡关**，故按成员三建议的 A 方案保护。玩家拿 key 走 `player.pl`、不经 `legal_action`，内置赢局不受影响；引擎层已保护，但**成员二须在 PDDL domain 排除敌人 `take(key)` 动作**（避免规划器产出恒非法动作、白耗步数）。（v3.2 补充）`legal_action(take)` 另加 `item_start(I,_)` 前置，只能拾取定义过的游戏物品——成员三实测 `take(chaser,player,entrance)` 曾返回 ok 且让玩家从地图消失，现已修复：该动作恒非法、玩家不消失、合法取 gem 不受影响。「敌人持宝离开 vault 才判负」只作防御兜底。**保留现状 A**：敌人不抢宝，双敌演示走「驻守 + 目标切换 + 计划失效重规划」。
4. **v3 攻击冷却（全队口径，引擎校验）**：上一回合只要有任一敌人 `attack` 生效，本回合所有 `attack(A,R)` 都返回 `illegal(...)`；连续两回合不能打、隔一回合可以。见 `attack_cooldown_mode(team)` + `attack_event/2`。成员二请在 `domain.pddl` 同步加前置，避免规划器白耗每回合唯一那 1 步。要换口径改一个词：`team` / `per_enemy` / `none`。**v3.1 新增公开查询** `kb_attack_ready(-Ready)` / `kb_attack_cooldown_mode(-Mode)`：成员三生成动态 problem.pddl 时直接读，判据与 `legal_action(attack)` 同源；`true` 只表示不会因冷却被拒，仍须满足同房间、动作额度等条件。**冷却只约束 `api_*` 规划攻击**；内置回退的 `resolve_encounters` 同房间遭遇不写 `attack_event`，**不受冷却限制**。

> `kb_snapshot/1` 的形状仍是 9 个参数，你们已写好的状态转换代码**一行都不用改**。v3.1 的两个冷却查询是**独立谓词**，没有往快照里塞新字段，就是为了保证这一点。

### 4.3 接管敌人回合的钩子 —— 成员二/三都看这里

`game_rules.pl` 的 `adversary_turn/0` 现在是**两路**的：

1. **钩子成功接管**（你们定义了 `pddl_adversary_tick/0` 且本回合成功执行）：只跑 plan 里的显式动作，**引擎不再自动追加伤害或同房间遭遇**。所以 plan 里一次 `attack` 只扣一次血，transcript 里不会出现两条措辞不同的伤害行 —— 世界里发生的每件事都能在 plan 里找到对应动作，这就是作业要的证据链。
2. **钩子缺失 / 失败 / 抛错、且本回合还没有规划动作生效**：回退到我内置的随机敌人 + `resolve_encounters/0`（内置演示路径行为与改动前完全一致，也保住"钩子挂了游戏还能跑"这条底线）。

> **v3 回退修正（成员三《给成员一-游戏规则与回退修正》第 1 条）**：钩子**先执行了 1 个规划动作、随后才失败/抛错**时，动作已生效，本回合**不再回退**——否则同一回合既跑 plan 动作又跑内置随机敌人（实测：小偷先到 passage 又被移回 shrine、追兵多走一步）。判据复用引擎动作预算：`enemy_actions_left < enemy_action_budget` 即 `planned_action_done/0`。验收分三种场景：动作前失败→允许回退、动作后失败→不回退、动作后抛错→不回退且主循环不崩，见 `verify_member3.pl` 的 [4] 组。

你们的流程：`pddl_adversary_tick/0` 内部 → 调 `kb_snapshot/1` 拿状态 → 交给 Pyperplan/你们的规划 → **每次只把联合计划的 1 个动作**交给 `api_execute_action/2` 写回。就这样，完事。

另外做"角色切换"（成员三阶段 B 的动态目标）时调 `kb_set_role(敌人, 新角色)` 即可，`adversary_role/2` 是动态事实，会实时生效。

### 4.4 集成时的加载顺序（成员三集成时照抄）

```
:- ensure_loaded('game/main.pl').      % 我的世界 + 全部接口
:- ensure_loaded('planning/xxx.pl').   % 成员二
:- ensure_loaded('adversary/xxx.pl').  % 成员三，定义 pddl_adversary_tick/0
```

之后照常 `start.`。所有文件共享一个命名空间（我刻意没用 module，就是为了让你们直接读写方便）。

### 4.5 成员二上手三步（环境 + 怎么用我的东西）

**第一步：装环境（唯一依赖，5 分钟）**
- 装 [SWI-Prolog](https://www.swi-prolog.org/download/stable)：下载 Windows exe，一路下一步（安装时允许加入 PATH）。
- 验证：新开一个 PowerShell，敲 `swipl --version`，能打出 `SWI-Prolog version 11...` 就 OK。
- 你自己那部分要用的 Python / Pyperplan 按你原来的方式装，跟我的 Prolog 部分互不影响——两边只在运行时通过 4.2 的接口交换数据。

**第二步：拿到代码并跑通**
- 把本仓库 Clone（或 Download ZIP 解压）到任意目录。
- 双击 `run.bat`（会自动找 swipl），或命令行：`swipl -q -g "start,halt" clockwork_vault.pl`。
- 先玩一局，熟悉流程：`go north → take key → go east → take sunstone → go west → go south` 会看到 YOU WIN。

**第三步：接我的接口开发**
- 在仓库根目录建你的 `planning/` 文件夹，你的 Prolog 文件按 4.1 调 `kb_*` 读状态、按 4.2 调 `api_*` 写回动作、定义 4.3 的 `pddl_adversary_tick/0` 钩子。
- 测试不用跑完整游戏，可以在 SWI 里单独验证：

```prolog
?- ensure_loaded('game/main.pl').
?- init_kb(1).
?- kb_snapshot(S).          % 看能否拿到世界状态
?- api_execute_action(move(thief,shrine,passage), R).   % 看是否返回 ok
```

- 接口对不上、缺什么谓词，直接群里找我，改起来很快。

---

## 四·六、小组统一裁决：回合、夺宝节奏、双敌配合

> 完整版见仓库里的 `成员一二统一裁决-回合与敌人动作.md`。**这是小组唯一硬规则，不得各改各的。**

**总纲：1 个玩家回合 = 玩家 1 个成功推进世界的动作 = 联合计划执行 1 个 PDDL 动作**（不是每个敌人各 1 步，更不是整条 plan 一次跑完）。顺序：玩家动作 → 判胜负 → 敌人 1 步 → 判胜负。

**为什么是 1 步**：固定种子赢局要 6 个玩家动作，小偷从 shrine 到 vault 只要 2 步移动 + 1 次 take = 3 个动作；整条 plan 一次跑完第 1 回合就判负，作业要的"transcript 必须展示赢局"直接不可能。而且成员三的「计划失效 / 动态重规划」依赖"执行期间世界会变"，一次跑完就没有失效可检测。

| 问题 | 定了什么 |
|---|---|
| 小偷 3 步夺宝 | 敌人永远进不了 vault（**上锁房间绝对禁入，与 key 无关**）；`take` 禁止拿 sunstone / key；判负改成「敌人持 sunstone **且已离开 vault**」才算 "got away" |
| attack 双扣血 | 钩子成功时引擎不追加遭遇，伤害只来自 plan 里显式 `attack`；钩子失败回退内置时才保留遭遇 |
| 撞墙也推进敌人 | 主循环按 `turn_count` 是否 +1 判定，无效操作一律不推进 |

**双敌配合场景（v3 按成员三退回调整）：`Hold the corridor, then switch to hunt`（驻守 → 转追击，保留 A）**
- **阶段 A**（玩家未持 sunstone）：联合 goal `(and (guarded vault) (blocked library))`。**顺序**：`chaser` **先** `cellar → library` **驻守**玩家回 entrance 的必经点；`thief` **再** `shrine → passage` **驻守**宝库外（或先去 crypt 取 gem，一个合法、能在 transcript 里验证的 `take`）。**文案统一写「驻守」**：敌人站在房间里**仍允许玩家通行**，不阻挡移动、也不自动触发同房间遭遇（钩子成功时一切来自 plan 的显式动作）。**把 `blocked(library)` 写成 `move(thief,shrine,passage)`（驻守宝库外）的前置依赖**，两个敌人的动作在同一条联合计划里交错 —— 老师问"哪里体现协作"就指这一行。⚠️ 旧稿让小偷从 passage 直冲 vault 的那一步恒非法（vault 绝对禁入），不能作为可执行动作。
- **阶段 B**（玩家取得 sunstone 或 turn ≥ 4）：`kb_set_role(thief, chaser)`。**v3.1 时间线定案**：标准 6 步赢局第 6 回合先判赢、当回合无敌人动作，阶段 B 只有第 4、5 两次敌人行动，从驻守位出发不够双点驻守。故**标准路线只演示单线追击一条回程**（goal 收窄为 `(chasing entrance)` 或 `(blocked library)`）；`(and (blocked library) (blocked gallery))` 双点驻守**移到更长的演示路线**（玩家绕路、多给敌人回合），不作为标准 transcript 验收项。
- 阶段 A 里若规划器仍产出 `move(...,vault)`（**恒非法，`api_*` 绝对禁入，与 key 无关**）→ `fallback.pl` 降级为 `wait` / 改抢 gem，是「非法动作备用策略 + 计划失效检测」的可复现实例。
- **开局那份默认 `problem.pddl` 必须单独交一份**（动态生成也要附默认版，是硬提交文件）。
- **攻击冷却（v3 全队口径，引擎校验）**：上一回合只要有任一敌人 `attack` 生效，本回合所有 `attack` 都被引擎拒绝。原「同一敌人不能连打」挡不住 thief / chaser **轮流打**，且引擎层原本没有校验。全队口径下 6 回合最多被攻击 3 次、最多 9 点伤害，potion(+4) 兜得住 → 可赢路线成立。成员二请在 `domain.pddl` 同步加前置。
- **时序（v3 修正验算表）**：第 4 回合**玩家先** `take sunstone`，地上已无宝、敌人随后不能拾同一块石头；第 6 回合玩家 `go south` 回 entrance 时，**主循环先 `check_outcome` 判赢**（`main.pl`），当回合 `adversary_turn` 根本不执行 → **该回合没有敌人攻击**。因此阶段 B 实际只有第 4、5 两次敌人行动（v3.1 单线追击定案的依据）。

**这几轮改动只收紧接口语义 / 引擎校验**，不改静态世界、不改计分公式、不改内置输赢结果：内置版 `demo_transcript.txt` 与改动前**规范化换行后逐字节一致**（Turn 6 赢、得分 176），`verify_member3.pl` 两套 **60 项断言全 PASS**（内置 37 + 集成 23，含回退三场景、全队冷却、v3.1 四项定案、端到端）。

---

## 五、你们接下来要做的（不是我的活）

- **成员二**：`planning/` 下 PDDL domain/problem、Pyperplan 调用、计划解析、动作校验与执行（用 4.2 的 `api_*`）；**每次 tick 只执行 1 个动作**；domain 里把 vault 从敌人可达房间**排除**（绝对禁入，不是 key 前置）、**`attack` 加与引擎一致的全队冷却前置**；problem.pddl 含两个敌人 + 联合 goal；**单独交一份开局默认 problem.pddl**。钥匙保护不需你改任何东西。
- **成员三**：`adversary/` 下敌人状态转换、动态规划、阶段 B 用 `kb_set_role/2` 切角色、计划失效检测、多敌人协作，**统一接入正式敌人回合入口 `pddl_adversary_tick/0`**；每回合按局势重写 problem.pddl（生成时调 `kb_attack_ready/1` 决定是否把 `attack` 写进 plan）；**标准路线阶段 B 只演示单线追击，双点驻守用更长演示路线**。
- **成员四**：`tests/`、`docs/`（report / transcript / PPT / README）、最终打包 `JC4002-[CS|AI|BMIS]-Group-[组号].zip`。正式 transcript 必须是**集成后带双敌 plan 的赢局**，`demo_transcript.txt` 只作格式参考，不可直接交付。

---

## 五·五、回应成员三退回意见（2026-12-03）

成员三提的三条，我按原话逐条复现并修好了。**依据不是口头保证，是一份可复现脚本 `verify_member3.pl`**（已放进仓库根目录），clone 后自己跑一遍即可：

```
swipl -q -g "run,halt"      verify_member3.pl   # 内置版（无 PDDL 钩子）
swipl -q -g "run_hook,halt" verify_member3.pl   # 集成版（模拟成员二的钩子）
```

这两条在 PowerShell / CMD / Bash 里都一样。另有端到端（真实 `start` 主循环 + 钩子，Bash/CMD 写法）：

```
printf 'go west\nmap\ngo north\ninventory\ngo south\nquit\n' | swipl -q -g "consult('verify_member3.pl'), install_e2e_hook, start, halt" clockwork_vault.pl
```

| 成员三的原话 | 改动前根因 | 现在的修复 | 实测证据 |
|---|---|---|---|
| 敌人进宝库不用钥匙 | `legal_action(move)` 只查 `connection`，不查 `locked` | `knowledge_base.pl` 加 `\+ locked(To,_)`：**目标上锁一律禁入（与 key 无关）** | 敌人进 vault 的 move → `illegal(...)`；普通房间移动仍 `ok` |
| 一拿到太阳石就判负 | `lose_condition :- kb_carried(_,sunstone),!.` 一碰就输 | 判负改成「持宝**且已离开 vault**」；`take` 加 `I \== sunstone` 双保险 | 强行把宝塞给敌人：仍在 vault → `running`；移到 shrine → `lost` |
| 小偷三步夺宝、玩家来不及拿 | 上面两条 + 没有「每回合动作数」限制 | `enemy_action_budget(1)` 引擎级硬保证：每回合合计 1 步 | 重放旧三步链 `ok / illegal / illegal`，走完仍 `running`；第 2 个动作返回 `illegal(action_budget_used)` |
| 规划攻击后又跑内置同房间攻击，扣两次血 | `adversary_turn` 钩子跑完**无条件**再调 `resolve_encounters` | 钩子成功 → 只跑 plan 的显式动作，**不调** `resolve_encounters`；钩子失败才回退内置 + 遭遇 | 1 次 `attack`：HP 10→7（差 3），输出只有一条 `strikes you`，`lashes out` 0 次 |
| 走错方向也触发敌人 | 主循环用 `\+ info_command(C)` 静态白名单判断 | 改成比较 `kb_turn(T0)/kb_turn(T1)`，仅 `T1 > T0` 才 `adversary_turn` | `go west` 撞墙后 Turn 0、HP 10、钩子 0 次；4 类无效命令 turn 全不变 |

**端到端结论**：2 个有效前进命令 = 2 条伤害行，一一对应；撞墙 / 看地图 / 看背包一个敌人动作都没有。两套验证脚本 **60 项断言全 PASS**（内置版 37 + 集成版 23），另有真实 `start` 主循环的端到端复现；内置版赢局仍是 Turn 6 `YOU WIN`、176 分。

### 两件必须同步 / 必须确认的事

1. **成员二（PDDL 同步）**：引擎层已拦住 `move(...,vault)`，但你们的 `domain.pddl` 仍要把 vault 从敌人可达房间**排除**（**不要**写成「给敌人 key 就能进」—— 引擎是绝对禁入，与 key 无关），否则规划器会持续产出被 `api_execute_action` 拒绝的动作，白耗每回合唯一那 1 步。`attack` 冷却同理。这正是成员三原话点名的「若涉及敌人进门条件，再请成员二同步 PDDL」，见 4.2 / 五。
2. **成员三（演示需求）· 已定案：保留 A**。成员三《给成员一-游戏规则与回退修正》明确「建议保留 A」，因此**不开夺宝通道**：敌人既进不了 `api_*` 的 vault、也拿不到 sunstone，`The thief got away with the Sunstone.` 只作防御兜底；四·六 的双敌场景按 v3 改为「**驻守 + 目标切换 + 计划失效重规划**」。讨论稿 `协作改造清单.md` 已标注「保留 A、B1/B2 不实施」，留作讨论记录，不要照它改代码。

### 回应《给成员一-游戏规则与回退修正》（v3，2026-12-03）

| 退回意见 | 处理 |
|---|---|
| 钩子「动作成功后失败」仍回退内置敌人 | `game_rules.pl` 加 `planned_action_done/0`（判据 `enemy_actions_left < enemy_action_budget`）：动作已生效则不回退；`verify_member3.pl` [4] 组分别测动作前失败 / 动作后失败 / 动作后抛错，全过 |
| 攻击冷却是单敌还是全队 | **确认为全队口径**，并由引擎校验：`attack_cooldown_mode(team)` + `attack_event/2`。原「单敌不能连打」挡不住两敌轮流打；成员二在 `domain.pddl` 同步前置。[5] 组测同敌连打、换敌连打、隔回合可打 |
| 协作示例 / 文案 | 保留 A，改「`chaser` 先到 library、`thief` 再到 passage **驻守**」，统一写「驻守」并注明敌人所在房间**玩家仍可通行** |
| 内置敌人绕过锁库检查 | 裁决稿注明「敌人禁入 vault」**只作用于 `api_*`**；内置随机敌人直接调 `kb_move`、绕过 `legal_action`，属刻意保留的兜底基线，不影响「太阳石只准玩家取得」 |
| 时序 | 验算表修正：第 4 回合玩家先拾取、敌人不能再拾同一块石头；第 6 回合主循环先判赢、当回合无敌人攻击 |

### 回应《给成员一｜12.03 v3 复测与待确认事项》（v3.1 定案，2026-12-03）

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
| 正式敌人回合入口 | 由成员三统一接入 `pddl_adversary_tick/0`，已写进 4.3 / 五 |

> 这次只动 3 个 `.pl` 的几处接口语义：**没换 PDDL 钩子机制、没换内置随机敌人、没换计分公式、没改静态世界**。内置版 `demo_transcript.txt` 与改动前规范化换行后逐字节一致。

---

## 六、已知注意事项

1. `run.bat` 会自动寻找 SWI-Prolog（先查 PATH，再查常见安装位置），你们装好 SWI-Prolog 后双击即可，**不用改路径**；都没找到时它会提示去官网下载。
2. 游戏内文字全英文（课程和报告是英文，也避开终端中文乱码）；代码注释是中文。
3. 我这边已自测：赢局、输局、锁门拦截、背包满/超重、随机种子入口全部通过。你们改了代码后想快速回归，跑一遍赢局流程即可：`go north → take key → go east → take sunstone → go west → go south`。
4. **先测内置版再测集成版**：不加载 `planning/` `adversary/` 时，行为必须与改动前一致（我已用逐字节 diff 验证过）。两套都要能跑，别只测挂了钩子的版本。
5. 有任何接口对不上、或想要我多暴露什么，直接在群里喊我，改起来很快。

—— 成员一
