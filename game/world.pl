:- encoding(utf8).

% ============================================================
% world.pl —— 地图及环境（成员一）
% 职责：静态房间知识、由坐标+算术推出的连通关系、随机环境事件。
% 说明：房间是一张 3x3 网格，north = Y+1，地图上方是 Y 大的行。
% ============================================================

% room(房间id, X, Y, 英文名, 英文描述)
room(entrance, 1, 1, 'Entrance Hall',
     'The way out is here. Cold air drifts down the stairs.').
room(gallery,  2, 1, 'Gallery',
     'Faded portraits watch you from both walls.').
room(armory,   3, 1, 'Armory',
     'Empty weapon racks line the dusty floor.').
room(library,  1, 2, 'Library',
     'Shelves of crumbling books. Something glints between them.').
room(vault,    2, 2, 'Sealed Vault',
     'A heavy iron door. The Sunstone is said to rest here.').
room(crypt,    3, 2, 'Crypt',
     'Stone coffins. A faint red glow comes from one of them.').
room(cellar,   1, 3, 'Cellar',
     'Barrels and cobwebs. It smells of damp earth.').
room(passage,  2, 3, 'Narrow Passage',
     'A thin corridor. Your footsteps echo too loudly.').
room(shrine,   3, 3, 'Sun Shrine',
     'A broken altar faces a wall carved with a rising sun.').

% 方向 -> 坐标增量
dir_delta(north,  0,  1).
dir_delta(south,  0, -1).
dir_delta(east,   1,  0).
dir_delta(west,  -1,  0).

% connection/3：不手写 12 条边，全部由坐标加算术算出来
connection(A, Dir, B) :-
    room(A, X, Y, _, _),
    dir_delta(Dir, DX, DY),
    X2 is X + DX,
    Y2 is Y + DY,
    room(B, X2, Y2, _, _).

room_exits(R, Exits) :-
    findall(Dir-B, connection(R, Dir, B), Exits).

room_name(R, N)      :- room(R, _, _, N, _).
room_desc(R, D)      :- room(R, _, _, _, D).
room_coord(R, X, Y)  :- room(R, X, Y, _, _).
all_rooms(Rs)        :- findall(R, room(R,_,_,_,_), Rs).

% 上锁的房间：进 vault 必须带着 key
locked(vault, key).

% 曼哈顿距离：内置敌人的追击决策会用到（算术）
manhattan(A, B, D) :-
    room_coord(A, X1, Y1),
    room_coord(B, X2, Y2),
    D is abs(X1-X2) + abs(Y1-Y2).

% environment_event/1：每个回合掷一次骰子，给环境加不确定性
% 8% 落石扣血、6% 捡到燃料、在 Shrine 有小概率异象，其余平安无事。
environment_event(Room) :-
    random_between(1, 100, Roll),
    (   Roll =< 8
    ->  writeln('  * A loose stone falls from the ceiling! (-1 HP)'),
        kb_add_hp(-1)
    ;   Roll =< 14
    ->  writeln('  * You find a half-burned brand. (+2 torch)'),
        kb_add_torch(2)
    ;   Roll >= 96, Room == shrine
    ->  writeln('  * The carved sun seems to turn toward you...')
    ;   true
    ).
