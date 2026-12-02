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
| `take(敌人, 物品, 房间)` | 敌人拿走地上物品（同房间才合法） |
| `drop(敌人, 物品, 房间)` | 敌人放下手上的物品 |
| `attack(敌人, 房间)` | 敌人攻击玩家（与玩家同房间才合法） |
| `wait(敌人)` | 原地等待 |

非法动作返回 `illegal(Action)` 且**世界不会被改动**——这层是底层合法性，你们在计划层再做一层验证，两层正好对应作业的"动作合法性验证"要求。

### 4.3 接管敌人回合的钩子 —— 成员二/三都看这里

`game_rules.pl` 的 `adversary_turn/0` 逻辑：

1. 如果你们的文件里定义了 **`pddl_adversary_tick/0`**（无参数），每回合自动调用它；
2. 没定义 → 用我内置的随机敌人（保证没有你们的部分游戏也能跑通、能演示）；
3. 钩子抛异常会自动回退到内置敌人，**游戏不会崩**。

你们的流程：`pddl_adversary_tick/0` 内部 → 调 `kb_snapshot/1` 拿状态 → 交给 Pyperplan/你们的规划 → 把结果动作交给 `api_execute_action/2` 写回。就这样，完事。

另外做"角色切换"（成员三的动态目标）时调 `kb_set_role(敌人, 新角色)` 即可，`adversary_role/2` 是动态事实，会实时生效。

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

## 五、你们接下来要做的（不是我的活）

- **成员二**：`planning/` 下 PDDL domain/problem、Pyperplan 调用、计划解析、动作校验与执行（用 4.2 的 `api_*`）。
- **成员三**：`adversary/` 下敌人状态转换、动态规划、目标切换、多敌人协作，定义 4.3 的钩子。
- **成员四**：`tests/`、`docs/`（report / transcript / PPT / README）、最终打包 `JC4002-[CS|AI|BMIS]-Group-[组号].zip`。transcript 格式参考 `demo_transcript.txt`。

---

## 六、已知注意事项

1. `run.bat` 会自动寻找 SWI-Prolog（先查 PATH，再查常见安装位置），你们装好 SWI-Prolog 后双击即可，**不用改路径**；都没找到时它会提示去官网下载。
2. 游戏内文字全英文（课程和报告是英文，也避开终端中文乱码）；代码注释是中文。
3. 我这边已自测：赢局、输局、锁门拦截、背包满/超重、随机种子入口全部通过。你们改了代码后想快速回归，跑一遍赢局流程即可：`go north → take key → go east → take sunstone → go west → go south`。
4. 有任何接口对不上、或想要我多暴露什么，直接在群里喊我，改起来很快。

—— 成员一
