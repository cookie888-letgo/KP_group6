:- encoding(utf8).

% ============================================================
% interface.pl —— 用户交互（成员一）
% 自然语言命令、房间描述、ASCII 地图、状态栏、结局展示。
% 游戏内文本一律英文（课程与报告都是英文，也避开终端编码问题）。
% ============================================================

:- use_module(library(lists)).
:- use_module(library(readutil)).

print_banner :-
    nl,
    writeln('=================================================='),
    writeln('   THE CLOCKWORK VAULT  --  a text adventure'),
    writeln('=================================================='),
    writeln('Steal the SUNSTONE from the sealed vault and carry'),
    writeln('it back to the Entrance Hall before the torch dies.'),
    writeln('Two adversaries roam the ruins. Good luck.'),
    nl.

% start/0 会调用它 —— 作业明确要求开局必须告知玩家可用命令
print_commands :-
    writeln('COMMANDS (type a command, then press Enter):'),
    writeln('  go <dir> / <dir>   move: north south east west (n s e w)'),
    writeln('  take <item>        pick up: key torch potion gem scroll sunstone'),
    writeln('  drop <item>        put an item down'),
    writeln('  use <item>         drink potion / trim torch / read scroll'),
    writeln('  inventory (i)      show your pack and load'),
    writeln('  map (m)            draw the map'),
    writeln('  look (l)           describe the room again'),
    writeln('  help (?)           show this list'),
    writeln('  quit (q)           leave the game'),
    nl.

% ---- 读命令：读一整行、转小写、切词、解析成 term ----
read_command(Cmd) :-
    write('> '), flush_output,
    read_line_to_string(user_input, Line),
    (   Line == end_of_file
    ->  Cmd = quit
    ;   % 回显刚读到的命令：这样把程序输出重定向到文件即可得到
        % 完整的 transcript.txt（否则管道/重定向时看不到玩家输入了什么）
        format('~w~n', [Line]),
        string_lower(Line, Low),
        split_string(Low, " \t", " \t", Parts),
        findall(A, (member(S, Parts), atom_string(A, S)), Words),
        parse_command(Words, Cmd)
    ).

parse_command([], retry)            :- !.
parse_command([go,   D], go(Dir))   :- normalize_dir(D, Dir), !.
parse_command([move, D], go(Dir))   :- normalize_dir(D, Dir), !.
parse_command([D],       go(Dir))   :- normalize_dir(D, Dir), !.
parse_command([take, I], take(I))   :- !.
parse_command([get,  I], take(I))   :- !.
parse_command([drop, I], drop(I))   :- !.
parse_command([use,  I], use(I))    :- !.
parse_command([inventory], inventory) :- !.
parse_command([i],        inventory) :- !.
parse_command([map], map)           :- !.
parse_command([m],   map)           :- !.
parse_command([look], look)         :- !.
parse_command([l],   look)          :- !.
parse_command([help], help)         :- !.
parse_command(['?'], help)          :- !.
parse_command([quit], quit)         :- !.
parse_command([q],    quit)         :- !.
parse_command([exit], quit)         :- !.
parse_command(_, unknown).

normalize_dir(n, north).
normalize_dir(s, south).
normalize_dir(e, east).
normalize_dir(w, west).
normalize_dir(D, D) :- memberchk(D, [north, south, east, west]).

% ---- 房间展示 ----
show_room :-
    kb_player_room(R),
    room_name(R, N), room_desc(R, D),
    format('~n-- ~w --~n  ~w~n', [N, D]),
    room_exits(R, Exits),
    findall(Dir, member(Dir-_, Exits), Dirs),
    format('  Exits: ~w~n', [Dirs]),
    findall(I, at(I, R), Here0),
    exclude(is_character, Here0, Here),
    (   Here == []
    ->  true
    ;   findall(Label, (member(I, Here), item_label(I, Label)), Labels),
        format('  Here: ~w~n', [Labels])
    ),
    findall(A, (adversary(A), at(A, R)), Advs),
    (   Advs == []
    ->  true
    ;   format('  DANGER: ~w~n', [Advs])
    ).

is_character(player).
is_character(thief).
is_character(chaser).

% ---- 状态栏（一行）----
print_status :-
    kb_turn(T), kb_hp(H), kb_torch(F),
    carry_load(Load), max_load(MaxL), kb_max_turns(MaxT),
    compute_score(Score),
    format('  [Turn ~w/~w | HP ~w | Torch ~w | Load ~w/~w | Score ~w]~n',
           [T, MaxT, H, F, Load, MaxL, Score]).

% ---- ASCII 地图：只画已探明的房间 ----
draw_map :-
    writeln('  === MAP (north is up) ==='),
    forall(between(1, 3, Y0), ( Y is 4 - Y0, draw_row(Y) )),
    writeln('  P=you T=thief C=chaser *=Sunstone $=gem .=seen ?=unseen'),
    nl.

draw_row(Y) :-
    findall(M, (between(1, 3, X), cell_marker(X, Y, M)), Ms),
    format('     ~w  ~w  ~w~n', Ms).

cell_marker(X, Y, Marker) :-
    room(R, X, Y, _, _),
    (   \+ visited(R)
    ->  Marker = '[?]'
    ;   findall(C, cell_char(R, C), Cs),
        sort(Cs, Sorted),
        ( Sorted == [] -> Code = '.' ; atomic_list_concat(Sorted, Code) ),
        format(atom(Marker), '[~w]', [Code])
    ).

cell_char(R, 'P') :- at(player,  R).
cell_char(R, 'T') :- at(thief,   R).
cell_char(R, 'C') :- at(chaser,  R).
cell_char(R, '*') :- at(sunstone, R).
cell_char(R, '$') :- at(gem,     R).

% ---- 结局 ----
show_ending(won) :-
    nl, writeln('*** YOU WIN ***'),
    writeln('You carry the Sunstone back into the daylight.'),
    compute_score(Score), format('  Final score: ~w~n~n', [Score]).
show_ending(lost) :-
    nl, writeln('*** GAME OVER ***'),
    ( lose_condition(Reason) -> format('  ~w~n', [Reason]) ; true ),
    compute_score(Score), format('  Final score: ~w~n~n', [Score]).
show_ending(quit) :-
    nl, writeln('Thanks for playing The Clockwork Vault.'), nl.
show_ending(_) :- true.

% 这些命令只查看信息，不推进回合、不触发敌人
info_command(inventory).
info_command(map).
info_command(look).
info_command(help).
info_command(retry).
info_command(unknown).
info_command(quit).
