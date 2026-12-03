:- encoding(utf8).

% ============================================================
% game_rules.pl —— 游戏规则、胜负、计分、敌人回合（成员一）
%
% 关于成员二/三的接入口：
%   只要他们的 planning/ 或 adversary/ 模块里定义了 pddl_adversary_tick/0，
%   adversary_turn/0 就会自动改用它来驱动敌人；没定义时用下面这个
%   内置的随机敌人（保证我这部分单独就能跑通、能演示）。
%   v2（按《成员一 / 成员二统一裁决》）：钩子成功接管时，引擎不再
%   自动追加伤害或遭遇 —— 世界里发生的每一件事都来自 plan 里的显式
%   动作，transcript 才能形成完整证据链；
%   只有钩子不存在 / 抛错 / 失败、回退到内置敌人时，才保留
%   resolve_encounters/0（内置演示路径行为与改动前完全一致）。
% ============================================================

:- use_module(library(lists)).

% ---- 胜负判定（只改状态，不打印；展示统一交给 interface.pl）----
check_outcome :-
    (   kb_status(S), S \== running
    ->  true
    ;   win_condition
    ->  kb_set_status(won)
    ;   lose_condition(_)
    ->  kb_set_status(lost)
    ;   true
    ).

win_condition :-
    kb_player_room(entrance),
    has_item(sunstone).

lose_condition('Your wounds were fatal.') :-
    kb_hp(H), H =< 0, !.
lose_condition('Your torch burned out in the dark.') :-
    kb_torch(F), F =< 0, !.
lose_condition('You ran out of time.') :-
    kb_turn(T), kb_max_turns(M), T >= M, !.
% 与文案一致：带着宝"跑掉"才判负，不是一碰就输。
% 裁决双保险：legal_action(take) 已禁止敌人拿 sunstone，这里只作防御兜底。
lose_condition('The thief got away with the Sunstone.') :-
    kb_carried(A, sunstone), kb_adversary_room(A, R), R \== vault, !.

% ---- 计分：探索房间数、剩余资源、宝物、回合惩罚（全是算术）----
compute_score(Score) :-
    kb_turn(T), kb_hp(H), kb_torch(F),
    kb_visited(V), length(V, NV),
    kb_inventory(L),
    ( memberchk(gem, L)      -> G = 1 ; G = 0 ),
    ( memberchk(sunstone, L) -> S = 1 ; S = 0 ),
    ( kb_status(won)         -> Bonus = 100 ; Bonus = 0 ),
    S0 is NV*5 + H*4 + F + G*25 + S*40 + Bonus - T*2,
    Score is max(0, S0).

% ---- 敌人回合 ----
% 两路驱动（裁决 2a）：
%   钩子成功  -> 只执行 plan 的显式动作，不调用 resolve_encounters，
%                 于是"plan 里一次 attack"只扣一次血；
%   钩子缺失 / 失败 / 抛错、且本回合尚无动作生效 -> 回退内置随机敌人
%                 + resolve_encounters（内置基线行为不变）。
% v3（按《给成员一-游戏规则与回退修正》第 5 节修回退）：
%   钩子「先执行了规划动作、随后才失败 / 抛错」时，本回合已有动作生效，
%   **不再回退**；否则同一回合既有 plan 动作又有内置动作，会出现
%   「小偷先到 passage、又被内置逻辑移回 shrine」的重复驱动。
%   判据复用引擎动作预算：剩余额度 < 满额 == 本回合至少 1 个动作已成功。
%   Prolog 回溯不撤销 assert/retract 的副作用，所以钩子失败后仍读得到扣减值。
% ignore/1 是纯加固：钩子即使失败也不会把主循环带崩。
adversary_turn :- ignore(adversary_turn_).

adversary_turn_ :-
    (   current_predicate(pddl_adversary_tick/0)
    ->  (   catch(( pddl_adversary_tick -> true ; fail ),
                  E,
                  ( format('  [PDDL hook error: ~w]~n', [E]), fail ))
        ->  true
        ;   planned_action_done
        ->  true
        ;   format('  [fallback: built-in AI]~n'),
            builtin_adversary_tick, resolve_encounters
        )
    ;   builtin_adversary_tick, resolve_encounters
    ).

% 本回合是否已有规划动作成功执行（v3 回退判据）
% enemy_actions_left 按玩家回合补满，每次 api_execute_action 成功扣 1。
planned_action_done :-
    enemy_action_budget(B),
    kb_enemy_actions_left(N),
    N < B.

% 内置随机敌人：chaser 有 60% 概率朝玩家最近的房间走，其余随机游荡
builtin_adversary_tick :-
    forall(adversary(A), random_step(A)).

random_step(A) :-
    kb_adversary_room(A, R),
    room_exits(R, Exits),
    (   Exits == []
    ->  true
    ;   kb_adversary_role(A, Role),
        kb_player_room(PR),
        random_between(1, 100, Roll),
        (   Role == chaser, Roll =< 60
        ->  closest_exit(PR, Exits, _-To)
        ;   random_member(_-To, Exits)
        ),
        kb_move(A, To)
    ).

closest_exit(PR, Exits, Best) :-
    findall(D-(Dir-To),
            ( member(Dir-To, Exits), manhattan(To, PR, D) ),
            Pairs),
    sort(Pairs, Sorted),
    Sorted = [_-Best|_].

% 同房间遭遇：thief 抢宝石，chaser 打人
resolve_encounters :-
    kb_player_room(R),
    forall((adversary(A), at(A, R)), encounter(A)).

encounter(A) :-
    kb_adversary_role(A, Role),
    format('  ~w is right here with you!~n', [A]),
    (   Role == thief
    ->  (   kb_inventory(L), select(gem, L, Rest)
        ->  kb_set_inventory(Rest),
            assertz(carried_by(A, gem)),
            writeln('  The thief snatches your red gem!')
        ;   kb_add_hp(-1),
            writeln('  The thief picks your pocket. (-1 HP)')
        )
    ;   random_between(1, 2, D), kb_add_hp(-D),
        format('  ~w lashes out. (-~w HP)~n', [A, D])
    ).
