:- encoding(utf8).

% ============================================================
% inventory.pl —— 背包系统（成员一）
% 用「列表」管理背包：select/3 删除、memberchk/2 判断、
% length/2 数格子、sum_list/2 算负重。负重与格数双重限制
% 会逼玩家做取舍（sunstone 重 3，火把 2，钥匙 1，刚好满载）。
% ============================================================

:- use_module(library(lists)).

has_item(I) :- kb_inventory(L), memberchk(I, L).

slot_count(N) :- kb_inventory(L), length(L, N).

carry_load(Load) :-
    kb_inventory(L),
    findall(W, (member(I, L), item_weight(I, W)), Ws),
    sum_list(Ws, Load).

% can_pick/2：返回 ok 或一句英文原因（界面直接打印）
can_pick(I, Why) :-
    (   \+ item_weight(I, _)
    ->  Why = 'There is no such thing here.'
    ;   has_item(I)
    ->  Why = 'You already carry that.'
    ;   slot_count(N), max_slots(MaxN), N >= MaxN
    ->  Why = 'Your pack is full (4 slots). Drop something first.'
    ;   item_weight(I, W), carry_load(L), max_load(MaxL), L + W > MaxL
    ->  Why = 'Too heavy. Drop something first.'
    ;   Why = ok
    ).

add_item(I) :-
    kb_inventory(L),
    kb_set_inventory([I|L]).

remove_item(I) :-
    kb_inventory(L),
    select(I, L, Rest),
    kb_set_inventory(Rest).

% show_inventory/0：详细列出背包，含每件重量、总负重、剩余格数
show_inventory :-
    kb_inventory(L),
    (   L == []
    ->  writeln('  Your pack is empty.')
    ;   writeln('  You are carrying:'),
        forall(member(I, L),
               ( item_label(I, Label), item_weight(I, W),
                 format('    - ~w (~w weight)~n', [Label, W]) ))
    ),
    carry_load(Load), slot_count(N), max_load(MaxL), max_slots(MaxN),
    Left is MaxL - Load,
    format('  Load ~w/~w, slots ~w/~w, spare load ~w~n',
           [Load, MaxL, N, MaxN, Left]).
