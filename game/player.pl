:- encoding(utf8).

% ============================================================
% player.pl —— 玩家行为（成员一）
% 只有"会推进世界"的命令才消耗回合与火把；看地图/背包不消耗。
% ============================================================

% 带着 torch 时每回合烧 1 点燃料，没带就在黑暗里摸索，烧 2 点。
torch_cost(1) :- has_item(torch), !.
torch_cost(2).

% 进上锁房间必须带钥匙
can_enter(There) :-
    (   locked(There, Key)
    ->  (   has_item(Key)
        ->  true
        ;   format('  The ~w is locked. You need the ~w.~n', [There, Key]),
            fail
        )
    ;   true
    ).

do_go(Dir) :-
    kb_player_room(Here),
    (   connection(Here, Dir, There)
    ->  (   can_enter(There)
        ->  kb_move(player, There),
            kb_mark_visited(There),
            kb_bump_turn,
            torch_cost(C), kb_add_torch(-C),
            environment_event(There),
            room_name(There, N),
            format('  You go ~w. ~w~n', [Dir, N])
        ;   true
        )
    ;   format('  You cannot go ~w from here.~n', [Dir])
    ).

do_take(I) :-
    kb_player_room(R),
    (   \+ at(I, R)
    ->  format('  There is no ~w here.~n', [I])
    ;   can_pick(I, Why),
        (   Why == ok
        ->  kb_take_away(I), add_item(I),
            kb_bump_turn, torch_cost(C), kb_add_torch(-C),
            item_label(I, Label),
            format('  You pick up ~w.~n', [Label])
        ;   format('  ~w~n', [Why])
        )
    ).

do_drop(I) :-
    (   \+ has_item(I)
    ->  format('  You do not carry ~w.~n', [I])
    ;   kb_player_room(R),
        remove_item(I), kb_put(I, R),
        kb_bump_turn, torch_cost(C), kb_add_torch(-C),
        item_label(I, Label),
        format('  You drop ~w.~n', [Label])
    ).

do_use(I) :-
    (   \+ has_item(I)
    ->  format('  You do not carry ~w.~n', [I])
    ;   I == potion
    ->  remove_item(potion), kb_add_hp(4),
        kb_bump_turn,
        writeln('  You drink the potion. (+4 HP)')
    ;   I == torch
    ->  kb_add_torch(5), kb_bump_turn,
        writeln('  You trim the torch. (+5 fuel)')
    ;   I == scroll
    ->  remove_item(scroll), kb_bump_turn,
        forall(room(R,_,_,_,_), kb_mark_visited(R)),
        writeln('  The scroll reveals the whole map!'),
        draw_map
    ;   format('  You cannot use ~w.~n', [I])
    ).
