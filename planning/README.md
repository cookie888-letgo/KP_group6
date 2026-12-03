# The Clockwork Vault · 成员二

适配游戏 v3.2。开局的联合计划先让追兵驻守图书馆，再让小偷到宝库外的通道。玩家取到太阳石后，成员三的调度器切换到追击。每次成功推进玩家回合，调度器最多执行一个敌人动作。

## 运行

在仓库根目录运行。需要 SWI-Prolog 和 PATH 上的 Pyperplan 2.1，可通过 `python -m pip install pyperplan==2.1` 安装。

~~~text
swipl -q -s planning/planning_demo.pl -g "run_demo(path(pyperplan))" -t halt
swipl -q -s planning/planning_tests.pl -g run_tests -t halt
~~~

`adversary_problem.pddl` 是无需游戏进程就能求解的默认开局问题。直接运行 `pyperplan planning/adversary_domain.pddl planning/adversary_problem.pddl` 时，原始解为：

~~~text
(move chaser cellar library)
(move-thief-to-passage thief shrine passage)
~~~

## 阶段目标

| 阶段 | 传给 `write_problem/3` 的 Goal | PDDL 目标 |
| --- | --- | --- |
| A，协作驻守 | `guard_corridor` | `(and (blocked library) (guarded vault))` |
| B，单线追击 | `hunt(chaser, Room)`，Room 是当前玩家所在房间 | `(attacked chaser)` |

追兵进入 library 后生成 `(blocked library)`。小偷移动到 passage 的动作必须满足该前置条件，并生成 `(guarded vault)`。追兵离开 library 时清除该房间的驻守事实，小偷离开 passage 时清除宝库外驻守事实。驻守时玩家仍可通行。

阶段 B 在玩家拿到太阳石或到达第 4 回合时由成员三切换。标准路线的第 4 回合玩家还在 vault，调度器等待。第 5 回合玩家回到 library，求解器生成 `attack(chaser, library)`。第 6 回合游戏先判定胜利。

## 动态问题接口

游戏入口加载后，用 `use_module(planning/planning)` 加载规划模块。成员三现有的 `state_converter.pl` 可以直接向 `planning:write_problem/3` 提供状态。

| 接口 | 返回或用途 |
| --- | --- |
| `planning_files(-Domain, -OpeningProblem)` | 两个 PDDL 文件的绝对路径 |
| `write_problem(+State, +Goal, +Path)` | 将当前状态和阶段目标写到指定文件 |
| `solve_plan(+Executable, +Domain, +Problem, -Result)` | 返回 `plan(Actions)`、`no_solution` 或 `error(Reason)` |
| `validate_action(+Action, -Result)` | 返回 `valid` 或 `invalid(Reason)` |
| `execute_action(+Action, -Result)` | 返回 `executed` 或 `invalid(Reason)` |
| `advance_plan(+Actor, +PlanResult, -Remaining, -Decision)` | 校验并尝试执行首步，其中 Actor 是首步所属的敌人 |

`Decision` 的 `executed(Action)` 表示动作已写回游戏。调度器把 `Remaining` 保留到下一回合。若返回 `replan(Reason)`，旧计划已丢弃，调度器按当前状态重求。空计划返回 `plan_complete`。无解或求解出错时，执行器尝试一次 `wait(Actor)`。

结合成员三分支后，可从仓库根目录启动真实规划版：

~~~text
swipl -q -s member3_run.pl -g "start_member3_pddl(path(pyperplan), 'planning/adversary_domain.pddl', planning:write_problem)" -t halt
~~~

### 状态字段与 PDDL 事实

| State 字段 | 写入的事实 |
| --- | --- |
| `room` | `(player_at Room)` |
| `rooms`、`links` | 房间对象及双向通路各自对应的 `(link From To)` |
| `enemies` 中的 `Actor-Room-Role` | `(at Actor Room)`。追兵位置生成 `(blocked Room)`，小偷在 passage 时生成 `(guarded vault)` |
| `items` 中的 `Item-Room` | `(item_at Item Room)`。只为仍在房间内的物品写位置 |
| `carried` 中的 `Actor-Item` | `(carrying Actor Item)` |
| `attack_ready` | 读取 `kb_attack_ready/1`。值为 `true` 时写入零参数事实 `(attack_ready)` |

`(attacked Actor)` 是本轮求解的目标标记，每份动态问题从未攻击状态开始。执行一次 `attack` 移除全队的 `attack_ready`。下一步必须使用非攻击动作，例如 `wait`，使再下一回合恢复可攻击状态。当前模型对应游戏的 `team` 冷却模式。

`chaser`、`thief`、`library`、`passage`、`vault`、`key` 和 `sunstone` 是 domain 常量。走向任何房间都要满足方向对应的 `link`，目标房间还必须属于 `enemy-room` 的子类型。Vault 保留在地图和玩家状态里，类型为 `room`。如果游戏回退到内置敌人逻辑后有敌人留在 vault，后续计划允许该敌人走出 vault。`take` 只接受 `loot-item`。可拾取道具是 torch、potion、gem 和 scroll。

### 动作参数

| PDDL 动作及参数顺序 | `solve_plan/4` 返回的 Prolog 动作 |
| --- | --- |
| `move Actor From To` | `move(Actor, From, To)` |
| `move-thief Actor From To` | `move(Actor, From, To)` |
| `move-thief-to-passage Actor From To` | `move(Actor, From, To)` |
| `take Actor Item Room` | `take(Actor, Item, Room)` |
| `drop Actor Item Room` | `drop(Actor, Item, Room)` |
| `attack Actor Room` | `attack(Actor, Room)` |
| `wait Actor` | `wait(Actor)` |
