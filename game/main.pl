:- encoding(utf8).

% ============================================================
% main.pl —— 游戏入口及主循环（成员一）
%
% 加载方式说明：用 prolog_load_context 取得本文件所在目录，
% 按固定顺序把同目录其余 6 个文件加载进来。这样无论老师从哪个
% 工作目录运行，都不会出现"找不到文件"，符合作业的可移植要求。
% 依赖关系是星型：只有 main.pl 加载别人，7 个文件之间互不 consult。
% ============================================================

:- prolog_load_context(directory, Dir),
   forall(member(F, [world, knowledge_base, inventory,
                     player, game_rules, interface]),
          ( atomic_list_concat([Dir, '/', F, '.pl'], Path),
            ensure_loaded(Path) )).

% start/0 —— 作业指定入口：打印命令列表 -> 初始化 -> 主循环
% 固定随机种子 20261202，保证 transcript.txt 里的胜利流程可复现。
start :-
    print_banner,
    print_commands,
    init_kb(20261202),
    writeln('  (fixed random seed; use start_random. for a new game)'),
    draw_map,
    game_loop.

% start_random/0 —— 用当前时间做种子，每局敌人/环境都不同
start_random :-
    print_banner,
    print_commands,
    get_time(T), Seed is truncate(T),
    init_kb(Seed),
    draw_map,
    game_loop.

game_loop :-
    kb_status(S),
    (   S \== running
    ->  show_ending(S)
    ;   show_room,
        print_status,
        read_command(C),
        (   C == quit
        ->  kb_set_status(quit), show_ending(quit)
        ;   % 只有真正推进了世界的命令才让敌人行动：
            % 用 turn_count 是否 +1 判定，撞墙/捡空气/背包满都不算。
            kb_turn(T0),
            execute_command(C),
            check_outcome,
            (   kb_status(running), kb_turn(T1), T1 > T0
            ->  adversary_turn, check_outcome
            ;   true
            ),
            game_loop
        )
    ).

execute_command(retry)     :- !.
execute_command(unknown)   :- !, writeln('  I do not understand. Type help.').
execute_command(inventory) :- !, show_inventory.
execute_command(map)       :- !, draw_map.
execute_command(look)      :- !, show_room.
execute_command(help)      :- !, print_commands.
execute_command(go(D))     :- !, do_go(D).
execute_command(take(I))   :- !, do_take(I).
execute_command(drop(I))   :- !, do_drop(I).
execute_command(use(I))    :- !, do_use(I).
execute_command(_)         :- writeln('  Nothing happens.').
