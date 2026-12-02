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

**不是我的活**：PDDL 建模 / Pyperplan 调用 / 计划执行验证（成员二），动态规划 / 多敌人协作（成员三），测试用例与记录 / report 汇总 / transcript / PPT / 打包（成员四）。我只预留接口，不写他们的文件。

---

## 二、怎么跑（全在 D 盘）

- SWI-Prolog 11.0.1 便携版装在 `D:\Tools\swipl`，**没有运行安装程序、C 盘没有写入**。
- `D:\Tools\swipl\bin` 已加入用户 PATH，新开终端直接敲 `swipl` 即可。
- 双击 `run.bat`，或在项目根目录执行：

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
run.bat                   <- 本机一键启动
INTEGRATION.md            <- 本文件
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
| `move(Adv, From, To)` | 敌人移动一格 | 敌人在 From，且 From/To 相邻 |
| `take(Adv, Item, Room)` | 敌人拿走地上物品 | 敌人与物品同房间 |
| `drop(Adv, Item, Room)` | 敌人放下物品 | 物品在敌人手上 |
| `attack(Adv, Room)` | 敌人攻击玩家 | 敌人与玩家同房间 |
| `wait(Adv)` | 原地等待 | 敌人存在 |

这正好对应作业 20 分的"动作合法性验证"：我这边提供**底层世界合法性**，成员二在其上做**计划层验证 + 非法动作/无解的备用策略**，两层不冲突。

### 4.3 接管敌人回合（钩子）

`game_rules.pl` 的 `adversary_turn/0` 是这样写的：

- 如果检测到定义了 **`pddl_adversary_tick/0`** → 调用它（成员二/三用它驱动 PDDL 敌人）；
- 没定义 → 用我内置的随机敌人（保证我这部分单独就能跑、能演示）；
- 钩子调用出错会自动回退到内置敌人，游戏不会崩。

所以成员二/三**不用改我的任何文件**，只要在他们的模块里定义 `pddl_adversary_tick/0` 并按 4.2 写回动作即可。另外 `adversary_role/2` 是动态事实，成员三做"从小偷变追捕者"的角色切换时，调用 `kb_set_role/2` 就能改。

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
| 动态事实并正确管理 | `knowledge_base.pl`：`at/2 inventory/1 hp/1 torch_fuel/1 turn_count/1 game_status/1 visited/1 adversary_role/2 carried_by/2`，全部 `retractall` + `assertz` 初始化，集中在一个文件 |
| 赢/输规则 | `game_rules.pl`：`win_condition/0`（带 Sunstone 回 entrance）、`lose_condition/1`（血量/火把/超时/宝物被抢四种） |
| 复杂背包（列表） | `inventory.pl`：`select/3 memberchk/2 length/2 sum_list/2 findall/3`；4 格 + 负重 6 双重限制，Sunstone 重 3 迫使玩家取舍 |
| 随机性 / 不确定性 | `world.pl` 环境事件（落石/燃料/异象）、`game_rules.pl` 敌人随机游荡与 60% 追击、遭遇伤害随机、`start_random/0` 换种子 |
| 算术函数 | `world.pl` 坐标算连通、曼哈顿距离；`player.pl` 火把消耗；`inventory.pl` 负重；`game_rules.pl` 计分公式；`interface.pl` 地图行号 `Y is 4-Y0` |
| 界面 | `interface.pl`：自然语言命令、ASCII 3×3 地图（只显示探明房间）、每回合状态栏、房间描述/出口/物品/危险提示 |
| `start/0` 打印命令 | `main.pl` 的 `start/0` 调用 `print_commands/0` |

游戏内文本全部英文（课程/report/transcript 都是英文，同时避开 Windows 终端中文编码坑）；代码注释是中文，方便小组自己看懂。

---

## 六、还需要别人补的（不是我的活）

- 成员二：`planning/` 下 PDDL domain / problem、`planner_runner.pl` 调 Pyperplan、`plan_parser.pl`、`action_validator.pl`、`action_executor.pl`、`fallback.pl`。
- 成员三：`adversary/` 下状态转换、动态规划、目标切换、计划失效检测、多敌人协作，并定义 `pddl_adversary_tick/0`。
- 成员四：`tests/`、`docs/`（report.pdf / transcript.txt / presentation.pptx / README.md），以及最终 ZIP 打包，命名 `JC4002-[CS|AI|BMIS]-Group-[组号].zip`。
