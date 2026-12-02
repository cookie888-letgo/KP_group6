# The Clockwork Vault · 成员二

从真实开局生成小偷获取太阳石的计划，并通过成员一的动作接口把计划写回游戏。默认问题覆盖九个房间、24 条有向通路、六件道具和两个敌人。

## 演示与测试

在仓库根目录运行。Pyperplan 须能通过 PATH 找到，或者在演示中将 path(pyperplan) 换成 Pyperplan 可执行文件的绝对路径。

~~~powershell
swipl -q -s planning/planning_demo.pl -g 'run_demo(path(pyperplan))' -t halt
swipl -s planning/planning_tests.pl -g run_tests -t halt
~~~

演示会生成两步移动和一次拾取。小偷可以经 passage 或 crypt 到达 vault。最后两行分别报告 PDDL 目标达成和游戏判定玩家失败。

~~~text
take(thief,sunstone,vault)
goal_reached(carrying(thief,sunstone))
game_status(lost)
~~~

## 对接成员三

游戏入口加载后，用 use_module/1 加载 planning/planning.pl。成员三在游戏的 user 命名空间通过 pddl_adversary_tick/0 处理每个敌人的目标、状态转换、剩余计划和重规划时机。

| 接口 | 用法 |
| --- | --- |
| planning_files(-Domain, -OpeningProblem) | 取 domain 和开局 problem 的绝对路径 |
| solve_plan(+Exe, +Domain, +Problem, -Result) | 输入当前 problem，返回 plan(Actions)、no_solution 或 error(Reason) |
| validate_action(+Action, -Result) | 检查动作和当前游戏状态，结果为 valid 或 invalid(Reason) |
| execute_action(+Action, -Result) | 通过游戏接口执行一步，结果为 executed 或 invalid(Reason) |
| advance_plan(+Actor, +PlanResult, -Remaining, -Decision) | 尝试执行属于 Actor 的计划首步或处理求解结果 |

| Decision | 含义 |
| --- | --- |
| executed(Action) | 游戏状态已由动作接口更新，Remaining 为后续动作 |
| replan(Reason) | 首步已失效或属于另一个敌人，旧计划已丢弃 |
| plan_complete | 计划为空，目标模块可以检查当前目标是否完成 |
| wait(no_solution) / wait(planner_error(Reason)) | 通过游戏接口执行了等待，本回合世界状态不变 |
| wait_rejected(Reason, Why) | 等待动作被游戏拒绝，例如游戏已经结束 |

成员三为游戏回合选择目标。开局文件用于验证小偷目标，演示从开局立刻求解并执行到目标达成。实际接管回合后，应由敌人策略决定何时启用这个目标。

### 状态映射

| PDDL 事实 | 游戏状态来源 |
| --- | --- |
| at(Actor, Room) | kb_adversary_room/2 |
| link(From, To) | kb_connection/3，每个方向分别写入 |
| player_at(Room) | kb_player_room/1 |
| item_at(Item, Room) | kb_item_room/2，只写仍在房间里的道具 |
| carrying(Actor, Item) | kb_carried/2 |
| attacked(Actor) | 一次规划中的攻击完成标记；新 problem 的初始状态省略它 |

PDDL 动作 move、take、drop、attack 的参数顺序与游戏 API 一致。vault 的钥匙限制由玩家移动处理，敌人移动沿用游戏 API 的相邻规则。攻击的实际伤害由游戏 API 决定，游戏主循环之后仍会运行自己的同房间遭遇逻辑。wait 由备用逻辑调用游戏 API。

涉游戏状态的判断和写入使用成员一的 kb_* / api_* 接口。每次求解使用独立的 problem 副本，旧解文件不会参与本轮处理。
