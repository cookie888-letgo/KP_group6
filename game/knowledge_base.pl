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
% 详细契约见项目根目录 INTEGRATION.md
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
:- dynamic carried_by/2.       % 敌人手上的物品（如 thief 抢走 sunstone）

% ---- 2. 静态知识 ----
max_hp(10).
max_turns(30).
max_slots(4).          % 背包最多 4 格
max_load(6).           % 背包最多负重 6（sunstone 就占 3，必须取舍）
initial_torch(25).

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
    assertz(visited(entrance)).

% ---- 4. 只读接口 kb_*（成员二 / 成员三请只调用这一组）----
kb_status(S)            :- game_status(S).
kb_turn(N)              :- turn_count(N).
kb_hp(H)                :- hp(H).
kb_torch(F)             :- torch_fuel(F).
kb_player_room(R)       :- at(player, R).
kb_inventory(L)         :- inventory(L).
kb_visited(L)           :- findall(R, visited(R), L0), sort(L0, L).
kb_at(Thing, R)         :- at(Thing, R).
kb_room(R)              :- room(R, _, _, _, _).
kb_connection(A, D, B)  :- connection(A, D, B).
kb_adversary(A)         :- adversary(A).
kb_adversary_room(A, R) :- at(A, R).
kb_adversary_role(A, L) :- adversary_role(A, L).
kb_carried(A, I)        :- carried_by(A, I).
kb_max_turns(N)         :- max_turns(N).

% 物品在哪：held=在背包，none=已被敌人拿走或不存在，其余=房间id
kb_item_room(I, Where) :-
    (   inventory(L), memberchk(I, L)
    ->  Where = held
    ;   at(I, R)
    ->  Where = R
    ;   Where = none
    ).

% 一次性把整个世界打包成一个 term，方便 state_converter.pl 转 PDDL 状态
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

kb_bump_turn :-
    turn_count(T), T2 is T + 1,
    retractall(turn_count(_)), assertz(turn_count(T2)).

kb_set_status(S)    :- retractall(game_status(_)), assertz(game_status(S)).
kb_set_inventory(L) :- retractall(inventory(_)), assertz(inventory(L)).
kb_mark_visited(R)  :- ( visited(R) -> true ; assertz(visited(R)) ).
kb_move(Thing, To)  :- retractall(at(Thing, _)), assertz(at(Thing, To)).
kb_put(Thing, R)    :- assertz(at(Thing, R)).
kb_take_away(Thing) :- retractall(at(Thing, _)).
kb_set_role(A, L)   :- retractall(adversary_role(A, _)),
                       assertz(adversary_role(A, L)).

% ---- 6. 对外写入接口 api_*（成员二的 action_executor 调用）----
% 动作格式：move(敌人, 从, 到) / take(敌人, 物品, 房间)
%           drop(敌人, 物品, 房间) / attack(敌人, 房间) / wait(敌人)
% 先校验再执行；非法动作不会改动世界，返回 illegal(原因)。
api_validate_action(Action, Result) :-
    (   legal_action(Action)
    ->  Result = ok
    ;   Result = illegal(Action)
    ).

legal_action(move(A, From, To)) :-
    adversary(A), at(A, From), connection(From, _, To).
legal_action(take(A, I, R)) :-
    adversary(A), at(A, R), at(I, R), \+ carried_by(_, I).
legal_action(drop(A, I, R)) :-
    adversary(A), at(A, R), carried_by(A, I).
legal_action(attack(A, R)) :-
    adversary(A), at(A, R), at(player, R).
legal_action(wait(A)) :-
    adversary(A).

api_execute_action(Action, Result) :-
    api_validate_action(Action, V),
    (   V == ok
    ->  apply_external_action(Action), Result = ok
    ;   Result = V
    ).

apply_external_action(move(A, _, To))   :- kb_move(A, To).
apply_external_action(take(A, I, _))    :- kb_take_away(I), assertz(carried_by(A, I)).
apply_external_action(drop(A, I, R))    :- retractall(carried_by(A, I)), kb_put(I, R).
apply_external_action(attack(A, _))     :- random_between(1, 3, D), kb_add_hp(-D),
                                          format('  ~w strikes you! (-~w HP)~n', [A, D]).
apply_external_action(wait(_))          :- true.
