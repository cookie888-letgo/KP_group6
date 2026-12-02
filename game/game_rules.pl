:- encoding(utf8).

% ============================================================
% game_rules.pl —— 游戏规则、胜负、计分、敌人回合（成员一）
%
% 关于成员二/三的接入口：
%   只要他们的 planning/ 或 adversary/ 模块里定义了 pddl_adversary_tick/0，
%   adversary_turn/0 就会自动改用它来驱动敌人；没定义时用下面这个
%   内置的随机敌人（保证我这部分单独就能跑通、能演示）。
%   无论谁驱动敌人，"同房间遭遇"都统一由 resolve_encounters/0 处理。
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
lose_condition('The thief got away with the Sunstone.') :-
    kb_carried(_, sunstone), !.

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
adversary_turn :-
    (   current_predicate(pddl_adversary_tick/0)
    ->  catch(pddl_adversary_tick,
              E,
              ( format('  [PDDL hook error: ~w -- using built-in AI]~n', [E]),
                builtin_adversary_tick ))
    ;   builtin_adversary_tick
    ),
    resolve_encounters.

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
