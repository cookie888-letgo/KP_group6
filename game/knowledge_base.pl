:- encoding(utf8).

% ============================================================
% knowledge_base.pl —— 知识库（成员一，主负责）
%
% 这是全游戏唯一声明 dynamic 事实的地方。所有"会随游戏变化的东西"
% 都集中在这里，其他文件一律通过下面这组谓词来读/写，不许自己 assert。
%
% 给成员二 / 成员三的接口分两类：
%   kb_*   只读：查询当前世界状态（state_converter.pl 用来生成 problem.pddl）
%   api_*  写入：校验并执行一个 PDDL 动作（action_executor.pl 调用）
% 详细契约见项目根目录 INTEGRATION.md 与交接文档
%
% v2：按《成员一 / 成员二统一裁决》收紧接口语义。不改静态世界、
%     不改游戏规则文案、不改内置输赢结果，只动三处契约：
%   1. legal_action(move) 对敌人也检查 locked —— 敌人无 key，进不了 vault；
%   2. legal_action(take) 加 I \== sunstone —— 太阳石只允许玩家取得；
%   3. 引擎级动作预算：1 个玩家回合最多执行 1 个 api_execute_action，
%      把裁决总纲「联合计划每回合 1 步」从口头约定变成硬保证。
%   kb_snapshot/1 的 term 形状保持不变（9 参数），成员二原代码不用改。
%
% v3：按《给成员一-游戏规则与回退修正》新增两处，仍不改静态世界 / 计分：
%   4. 攻击冷却：legal_action(attack) 校验「上一回合是否有 attack 生效」，
%      口径可配（默认全队 team），把裁决 1b 从「成员二口头约定」变成
%      「引擎硬保证」；内置敌人不走 api_*，因此内置演示路径完全不受影响。
%   5. 动态事实 attack_event/2 记录已生效的 plan attack，供冷却与回退判据使用。
%      成员二：domain.pddl 里建议同步给 attack 加同样的前置，避免规划器
%      产出注定被引擎拒绝的动作、白耗每回合唯一那 1 步。
%
% v3.1：按《给成员一｜12.03 v3 复测与待确认事项》定案 4 项（成员一最终规则）：
%   6. 保护钥匙：key 与 sunstone 一样列为「玩家专属物品」，api_* 路径敌人
%      恒不可拾取。理由：玩家进 vault 的唯一凭证就是 key，被抢走则永久卡关，
%      标准赢局不再成立。内置 thief 抢的是玩家背包里的 gem，不走 legal_action，
%      因此内置赢局结果不变。
%   7. 公开只读查询 kb_attack_ready/1 + kb_attack_cooldown_mode/1：成员三生成
%      动态 problem.pddl 时可直接读「本回合全队能否规划攻击」，无需翻内部事实。
%      kb_snapshot/1 的 9 参数形状保持不变，成员二已写好的转换代码不用改一条。
%   8. 澄清禁入 vault 的定性：是「目标房间上锁 → api_* 一律禁入」的**绝对**
%      规则，与敌人是否持有 key 无关（不是「没钥匙所以进不去」）。协作例子
%      与文档一律不再出现 move(thief,passage,vault) 作为可执行的规划动作。
%   适用范围：6/7 只约束 api_* 规划攻击；内置回退的 resolve_encounters
%   （同房间遭遇）不写 attack_event，不受冷却限制，行为与改动前完全一致。
% ============================================================

:- use_module(library(lists)).

% ---- 1. 动态事实（集中声明）----
:- dynamic at/2.               % at(对象, 房间)：玩家 / 敌人 / 地上的物品
:- dynamic inventory/1.        % inventory(列表)：玩家背包，用列表实现
:- dynamic turn_count/1.       % 当前回合
:- dynamic hp/1.               % 生命值
:- dynamic torch_fuel/1.       % 火把燃料
:- dynamic game_status/1.      % running / won / lost / quit
:- dynamic visited/1.          % 到访过的房间（地图只显示去过的地方）
:- dynamic adversary_role/2.   % 敌人角色 thief / chaser（成员三可动态改写）
:- dynamic carried_by/2.       % 敌人手上的物品（如 thief 抢走 gem）
:- dynamic enemy_actions_left/1. % 本回合联合计划剩余动作额度
:- dynamic attack_event/2.      % v3: attack_event(敌人, 回合)，已生效的 plan attack

% ---- 2. 静态知识 ----
max_hp(10).
max_turns(30).
max_slots(4).          % 背包最多 4 格
max_load(6).           % 背包最多负重 6（sunstone 就占 3，必须取舍）
initial_torch(25).
enemy_action_budget(1). % 裁决总纲：1 个玩家回合 = 联合计划 1 个动作

% v3 攻击冷却口径（按《给成员一-游戏规则与回退修正》第 13 节确认）：
%   team      = 全队：上一回合只要有任一敌人 attack，本回合所有 attack 非法（默认）
%   per_enemy = 单敌：只限制同一敌人连续两回合 attack（原裁决 1b 的口径）
%   none      = 不校验，退回成员二在 domain / plan 层自行约束
% 为什么默认全队：每回合只有 1 个敌人动作，若只限制「同一敌人连续攻击」，
% 两个敌人轮流打仍可在 6 回合打满 6 次（最多 18 点伤害 > 10 HP + potion 4），
% 裁决 1b 的可赢验算就不成立。要换口径只改下面这一个词。
attack_cooldown_mode(team).

adversary(thief).
adversary(chaser).
adversary_start(thief,  shrine).
adversary_start(chaser, cellar).
default_role(thief,  thief).
default_role(chaser, chaser).

item_weight(key,      1).
item_weight(torch,    2).
item_weight(potion,   1).
item_weight(gem,      2).
item_weight(scroll,   1).
item_weight(sunstone, 3).

item_label(key,      'an iron key').
item_label(torch,    'a torch').
item_label(potion,   'a healing potion').
item_label(gem,      'a red gem').
item_label(scroll,   'an old scroll').
item_label(sunstone, 'the SUNSTONE').

item_start(torch,    gallery).
item_start(potion,   armory).
item_start(key,      library).
item_start(scroll,   library).
item_start(sunstone, vault).
item_start(gem,      crypt).

% v3.1 玩家专属物品：api_* 路径的敌人恒不可拾取。
%   sunstone —— 任务目标，裁决双保险，只允许玩家取得；
%   key      —— 进 vault 的唯一凭证，被抢走会让玩家永久卡关（成员三实测），
%               故按 A 方案保护。要放开只需删掉这一行。
% 别的地方不要写 I \== xxx 的散落判断，统一查这个谓词。
player_only_item(sunstone).
player_only_item(key).

% ---- 3. 初始化 / 重置 ----
% init_kb(+Seed)：Seed 传整数可复现（transcript 用固定种子）；
%                 start_random/0 用当前时间当种子，每局都不一样。
init_kb(Seed) :-
    set_random(seed(Seed)),
    retractall(at(_,_)),
    retractall(inventory(_)),
    retractall(turn_count(_)),
    retractall(hp(_)),
    retractall(torch_fuel(_)),
    retractall(game_status(_)),
    retractall(visited(_)),
    retractall(adversary_role(_,_)),
    retractall(carried_by(_,_)),
    retractall(enemy_actions_left(_)),
    retractall(attack_event(_,_)),
    assertz(at(player, entrance)),
    forall(adversary_start(A, R), assertz(at(A, R))),
    forall(adversary(A),
           ( default_role(A, Role), assertz(adversary_role(A, Role)) )),
    forall(item_start(I, R), assertz(at(I, R))),
    assertz(inventory([])),
    assertz(turn_count(0)),
    max_hp(H),          assertz(hp(H)),
    initial_torch(F),   assertz(torch_fuel(F)),
    assertz(game_status(running)),
    assertz(visited(entrance)),
    enemy_action_budget(B), assertz(enemy_actions_left(B)).

% ---- 4. 只读接口 kb_*（成员二 / 成员三请只调用这一组）----
kb_status(S)             :- game_status(S).
kb_turn(N)               :- turn_count(N).
kb_hp(H)                 :- hp(H).
kb_torch(F)              :- torch_fuel(F).
kb_player_room(R)        :- at(player, R).
kb_inventory(L)          :- inventory(L).
kb_visited(L)            :- findall(R, visited(R), L0), sort(L0, L).
kb_at(Thing, R)          :- at(Thing, R).
kb_room(R)               :- room(R, _, _, _, _).
kb_connection(A, D, B)   :- connection(A, D, B).
kb_adversary(A)          :- adversary(A).
kb_adversary_room(A, R)  :- at(A, R).
kb_adversary_role(A, L)  :- adversary_role(A, L).
kb_carried(A, I)         :- carried_by(A, I).
kb_max_turns(N)          :- max_turns(N).
kb_enemy_actions_left(N) :- enemy_actions_left(N).

% v3.1 公开冷却查询：成员三生成动态 problem.pddl 时直接读「本回合全队能否
% 规划攻击」，不必去翻内部事实 attack_event/2。
%   kb_attack_ready(-Ready)      Ready = true | false
%   kb_attack_cooldown_mode(-M)  M = team | per_enemy | none
% Ready 只回答「冷却这一项」：true 表示本回合 attack 不会因冷却被拒
% （仍需满足同房间、动作预算等其它条件）；false 表示恒非法。
% 判据与 legal_action(attack) 同源，不会出现「查询说能打、执行却被拒」。
% 注意：这里只约束 api_* 规划攻击；内置回退的 resolve_encounters 同房间遭遇
% 不写 attack_event，完全不受冷却限制。kb_snapshot/1 形状不变（仍 9 参数）。
kb_attack_ready(Ready) :-
    (   attack_cooldown_mode(none)
    ->  Ready = true
    ;   % 与 legal_action(attack) 共用同一个 attack_cooling_down/1 判据：
        % 只要存在任一敌人本回合 attack 不会因冷却被拒，就是 true。
        % team 口径下所有敌人同冷共热，结果等价于「上一回合无 attack」。
        ( adversary(A), \+ attack_cooling_down(A) )
    ->  Ready = true
    ;   Ready = false
    ).
kb_attack_cooldown_mode(Mode) :- attack_cooldown_mode(Mode).

% 物品在哪：held=在背包，none=已被敌人拿走或不存在，其余=房间id
kb_item_room(I, Where) :-
    (   inventory(L), memberchk(I, L)
    ->  Where = held
    ;   at(I, R)
    ->  Where = R
    ;   Where = none
    ).

% 一次性把整个世界打包成一个 term，方便 state_converter.pl 转 PDDL 状态
% 形状保持不变（9 参数），成员二已写好的转换代码无需修改。
kb_snapshot(kb(Turn, Room, Inv, HP, Torch, Status, Items, Advs, Visited)) :-
    kb_turn(Turn),
    kb_player_room(Room),
    kb_inventory(Inv),
    kb_hp(HP),
    kb_torch(Torch),
    kb_status(Status),
    findall(I-W, (item_start(I,_), kb_item_room(I,W)), Items),
    findall(A-R-Role,
            ( adversary(A), kb_adversary_room(A,R), kb_adversary_role(A,Role) ),
            Advs),
    kb_visited(Visited).

% ---- 5. 内部写入谓词（本组别的其它文件用）----
kb_set_hp(H) :- retractall(hp(_)), assertz(hp(H)).
kb_add_hp(D) :-
    hp(H), max_hp(M), H2 is max(0, min(M, H + D)), kb_set_hp(H2).

kb_set_torch(F) :- retractall(torch_fuel(_)), assertz(torch_fuel(F)).
kb_add_torch(D) :-
    torch_fuel(F), F2 is max(0, F + D), kb_set_torch(F2).

% 玩家每成功推进一回合，联合计划动作额度补满（裁决：每回合 1 步）
kb_bump_turn :-
    turn_count(T), T2 is T + 1,
    retractall(turn_count(_)), assertz(turn_count(T2)),
    kb_reset_enemy_budget.

kb_set_status(S)    :- retractall(game_status(_)), assertz(game_status(S)).
kb_set_inventory(L) :- retractall(inventory(_)), assertz(inventory(L)).
kb_mark_visited(R)  :- ( visited(R) -> true ; assertz(visited(R)) ).
kb_move(Thing, To)  :- retractall(at(Thing, _)), assertz(at(Thing, To)).
kb_put(Thing, R)    :- assertz(at(Thing, R)).
kb_take_away(Thing) :- retractall(at(Thing, _)).
kb_set_role(A, L)   :- retractall(adversary_role(A, _)),
                       assertz(adversary_role(A, L)).

% 引擎级动作预算：每个玩家回合重置；每次 api_* 成功执行扣 1。
% 成员二无需自己计数，也不会因误把整条 plan 一次跑完而破坏可赢路线。
kb_reset_enemy_budget :-
    enemy_action_budget(B),
    retractall(enemy_actions_left(_)), assertz(enemy_actions_left(B)).
kb_use_enemy_action :-
    enemy_actions_left(N), N1 is N - 1,
    retractall(enemy_actions_left(_)), assertz(enemy_actions_left(N1)).

% ---- 6. 对外写入接口 api_*（成员二的 action_executor 调用）----
% 动作格式：move(敌人, 从, 到) / take(敌人, 物品, 房间)
%           drop(敌人, 物品, 房间) / attack(敌人, 房间) / wait(敌人)
% 先校验再执行；非法动作不会改动世界，返回 illegal(原因)。
% 每回合最多 1 个动作，超额返回 illegal(action_budget_used)。
api_validate_action(Action, Result) :-
    (   legal_action(Action)
    ->  Result = ok
    ;   Result = illegal(Action)
    ).

legal_action(move(A, From, To)) :-
    adversary(A), at(A, From), connection(From, _, To),
    \+ locked(To, _).          % 绝对禁入：目标房间上锁（vault）就不许进，
                               % 与敌人是否持有 key 无关；不是「没钥匙才进不去」。
legal_action(take(A, I, R)) :-
    adversary(A), at(A, R),
    item_start(I, _),          % v3.2：只能拾取定义过的游戏物品，排除玩家/敌人
    at(I, R),
    \+ player_only_item(I),    % v3.1：sunstone + key 玩家专属，敌人恒不可取
    \+ carried_by(_, I).
legal_action(drop(A, I, R)) :-
    adversary(A), at(A, R), carried_by(A, I).
legal_action(attack(A, R)) :-
    adversary(A), at(A, R), at(player, R),
    \+ attack_cooling_down(A).
legal_action(wait(A)) :-
    adversary(A).

% v3 连续两回合不能 attack：上一回合（T-1）发生过 attack 就拒绝。
% team 看全体敌人，per_enemy 只看同一个敌人，none 不校验。
attack_cooling_down(A) :-
    attack_cooldown_mode(Mode), Mode \== none,
    kb_turn(T), T0 is T - 1,
    (   Mode == team      -> attack_event(_, T0)
    ;   Mode == per_enemy -> attack_event(A, T0)
    ;   fail
    ).

api_execute_action(Action, Result) :-
    (   enemy_actions_left(N), N =< 0
    ->  Result = illegal(action_budget_used)
    ;   api_validate_action(Action, V),
        (   V == ok
        ->  apply_external_action(Action), kb_use_enemy_action, Result = ok
        ;   Result = V
        )
    ).

apply_external_action(move(A, _, To))   :- kb_move(A, To).
apply_external_action(take(A, I, _))    :- kb_take_away(I), assertz(carried_by(A, I)).
apply_external_action(drop(A, I, R))    :- retractall(carried_by(A, I)), kb_put(I, R).
apply_external_action(attack(A, _))     :- random_between(1, 3, D), kb_add_hp(-D),
                                          kb_turn(T), assertz(attack_event(A, T)),
                                          format('  ~w strikes you! (-~w HP)~n', [A, D]).
apply_external_action(wait(_))          :- true.
