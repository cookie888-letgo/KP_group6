:- encoding(utf8).

% ============================================================
% verify_member3.pl —— 成员三退回意见的逐条复现验证（成员一自证用）
%
% 在项目根目录（或任何含 game/ 子目录的目录）运行：
%   swipl -q -g "run,halt"       verify_member3.pl   % 内置版（无 PDDL 钩子）
%   swipl -q -g "run_hook,halt"  verify_member3.pl   % 集成版（模拟成员二钩子）
%
% 对应成员三的三条意见：
%   [1] 敌人进 vault 不用钥匙 / 一拿 sunstone 就判负 / 三步夺宝
%   [2] 规划 attack 之后又跑内置同房间攻击，扣两次血
%   [3] 走错方向（回合数没增加）也触发敌人回合
% 对应《给成员一-游戏规则与回退修正》新增两组：
%   [4] 回退：动作前失败 / 动作后失败 / 动作后抛错（第 5 节验收）
%   [5] 攻击冷却全队口径（第 13 节）
% 对应《给成员一｜12.03 v3 复测与待确认事项》4 项定案：
%   [6] 钥匙保护（A 方案）/ 禁入 vault 与 key 无关（绝对规则）/
%       公开冷却查询 kb_attack_ready / 内置遭遇不受冷却限制
% 对应《给成员一｜v3.1 联调反馈》(2) 第 2 项：
%   [8] 底层拾取只能取游戏物品：take(chaser,player,entrance) 必须被拒，
%       玩家不消失；合法取 gem 不受影响。
% 另加：每回合 1 步预算、判负时机、内置赢局不变。
% 本文件只读取/调用既有接口，不修改任何游戏规则。
% ============================================================

:- prolog_load_context(directory, Dir),
   atomic_list_concat([Dir, '/game/main.pl'], P),
   ensure_loaded(P).

% 安静执行（吞掉游戏自身的打印，避免干扰结论行）
quiet(G) :- with_output_to(string(_), G).

ok(Label, Goal) :-
    (   catch(with_output_to(string(_), Goal), E,
              (format('    EXCEPTION ~q~n', [E]), fail))
    ->  format('  PASS  ~w~n', [Label])
    ;   format('  FAIL  ~w~n', [Label])
    ).

% ============================================================
% 内置版：无 pddl_adversary_tick/0，走引擎自带敌人
% ============================================================
run :-
    writeln('===== 成员三退回意见 · 内置版逐条验证（当前 v3.1 源码）====='),
    nl,

    writeln('--- [1a] 敌人进宝库要不要钥匙 ---'),
    init_kb(20261202),
    api_validate_action(move(thief, passage, vault), V1),
    format('    move(thief,passage,vault) -> ~q~n', [V1]),
    ok('敌人进 vault 被 locked 拦下（原来不用钥匙）', V1 \== ok),
    api_validate_action(move(thief, shrine, passage), V1b),
    format('    move(thief,shrine,passage) -> ~q  (普通房间仍可走)~n', [V1b]),
    ok('普通房间移动不受影响', V1b == ok),

    writeln('--- [1b] 敌人能不能拿太阳石 ---'),
    % 必须先 kb_move 到 vault（否则 thief 在 shrine，失败是「不在现场」的假阳性）。
    % kb_move 只用于摆测试夹具，绕过 locked；合法路径 api_* 仍会拦下。
    kb_move(thief, vault),
    api_validate_action(take(thief, sunstone, vault), V2),
    format('    thief 已在 vault；take(thief,sunstone,vault) -> ~q~n', [V2]),
    ok('敌人与 sunstone 同房间仍被拦下（玩家专属，不是不在现场）', V2 \== ok),
    % 前置条件都成立 => 失败只可能来自 player_only_item 守卫，排除假阳性
    ok('已隔离「不在现场」：thief 与 sunstone 确实都在 vault',
       ( at(thief, vault), at(sunstone, vault) )),
    kb_move(thief, crypt),
    api_validate_action(take(thief, gem, crypt), V2b),
    format('    take(thief,gem,crypt) -> ~q  (其它物品仍可取)~n', [V2b]),
    ok('只禁玩家专属物品，敌人取其它物品不受影响', V2b == ok),

    writeln('--- [1c] 按旧规则重放「小偷三步夺宝」，看还会不会秒判负 ---'),
    init_kb(20261202),
    % 为单独检验「门 / 太阳石」两条，手动补满每回合额度，
    % 让第 2、3 步的失败原因不被 1 步预算遮住。
    api_execute_action(move(thief, shrine,  passage), E1), kb_reset_enemy_budget,
    api_execute_action(move(thief, passage, vault),   E2), kb_reset_enemy_budget,
    api_execute_action(take(thief, sunstone, vault),  E3),
    format('    旧三步链结果: ~q / ~q / ~q~n', [E1,E2,E3]),
    check_outcome, kb_status(S1),
    format('    走完三步后游戏状态 = ~w~n', [S1]),
    ok('三步夺宝不再判负（原来是玩家 0 回合就 lost）', S1 == running),
    kb_adversary_room(thief, TR1),
    ok('小偷没能踏进 vault', TR1 \== vault),

    writeln('--- [1d] 判负时机：带宝但还在 vault 不算「got away」---'),
    init_kb(20261202),
    kb_move(thief, vault),
    assertz(carried_by(thief, sunstone)),     % 强行模拟「敌人拿到宝」
    check_outcome, kb_status(S2),
    format('    敌人持宝且仍在 vault -> ~w~n', [S2]),
    ok('一拿到宝不立刻判负', S2 == running),
    kb_move(thief, shrine),                    % 带着宝离开 vault
    check_outcome, kb_status(S3),
    format('    敌人带宝离开 vault -> ~w~n', [S3]),
    ok('带宝离开 vault 才判负（与文案 got away 一致）', S3 == lost),

    writeln('--- [1e] 行动节奏：每回合计 1 步（原来整条 plan 能一口气打完）---'),
    init_kb(20261202),
    api_execute_action(move(thief,  shrine, passage), R1),
    api_execute_action(move(chaser, cellar, library), R2),
    format('    第1步=~q ; 第2步=~q~n', [R1,R2]),
    ok('第 1 个动作成功', R1 == ok),
    ok('第 2 个动作被预算拒绝', R2 == illegal(action_budget_used)),
    kb_bump_turn,
    api_execute_action(move(chaser, cellar, library), R3),
    ok('下一玩家回合额度恢复', R3 == ok),

    writeln('--- [3] 走错方向 / 无效操作是否触发敌人回合 ---'),
    init_kb(20261202),
    kb_turn(T0), kb_adversary_room(thief, A0), kb_hp(HP0),
    quiet(do_go(west)),                        % entrance(1,1) 往西没有房间
    kb_turn(T1), kb_adversary_room(thief, A1), kb_hp(HP1),
    format('    撞墙: turn ~w->~w ; thief ~w->~w ; HP ~w->~w~n',
           [T0,T1,A0,A1,HP0,HP1]),
    ok('撞墙不推进回合', T1 =:= T0),
    ok('撞墙不移动敌人', A1 == A0),
    ok('撞墙不掉血', HP1 =:= HP0),

    init_kb(20261202),
    kb_turn(B0),
    quiet(do_take(sunstone)),                  % 此处没有该物品
    quiet(do_drop(key)),                       % 没带
    quiet(do_use(key)),                        % 没带
    quiet(do_take(nosuchitem)),                % 物品不存在
    kb_turn(B1),
    format('    4 个无效命令后 turn ~w->~w（期望 0）~n', [B0,B1]),
    ok('捡空气/丢没带的/用不了的/不存在的物品都不推进回合', B1 =:= B0),

    init_kb(20261202),
    kb_turn(L0),
    quiet(do_go(east)),                        % entrance -> gallery
    quiet(do_go(north)),                       % gallery -> vault（无 key，锁门）
    kb_turn(L1),
    format('    锁门未开时 turn ~w->~w（期望 1：只有第一步算）~n', [L0,L1]),
    ok('锁门失败不额外推进回合', L1 =:= L0 + 1),

    writeln('--- [6] v3.1 定案四项（钥匙 / 禁入定性 / 冷却查询 / 适用范围）---'),

    % 6a 钥匙保护：成员三实测「玩家先去 gallery 拿火把，追兵趁两回合取走 key，
    %    玩家随后进不了 vault 直接卡关」。定案 A 方案：key 玩家专属。
    init_kb(20261202),
    kb_move(chaser, library),
    api_validate_action(take(chaser, key, library), VK),
    format('    take(chaser,key,library) -> ~q~n', [VK]),
    ok('敌人拿 key 被引擎拒绝（钥匙受保护）', VK \== ok),
    kb_move(chaser, crypt),
    api_validate_action(take(chaser, gem, crypt), VG),
    ok('保护钥匙没误伤：敌人拿 gem 仍合法', VG == ok),
    init_kb(20261202),
    with_output_to(string(_), (do_go(north), do_take(key))),
    kb_inventory(InvK),
    format('    玩家 go north + take key 后背包 = ~q~n', [InvK]),
    ok('玩家仍能正常拿到 key（内置赢局路线不受影响）', memberchk(key, InvK)),

    % 6b 禁入 vault 是绝对规则：与敌人是否持有 key 完全无关。
    %    成员三实测「小偷持钥匙也进不了宝库」，此处直接把 key 塞给敌人再验。
    init_kb(20261202),
    kb_move(thief, passage),
    assertz(carried_by(thief, key)),
    api_validate_action(move(thief, passage, vault), VMK),
    format('    敌人手持 key 时 move(thief,passage,vault) -> ~q~n', [VMK]),
    ok('持钥匙也进不了 vault（绝对禁入，不是「没钥匙才进不去」）', VMK \== ok),
    api_validate_action(move(thief, passage, cellar), VMN),
    ok('同一位置走向普通房间仍然合法', VMN == ok),

    % 6c 公开冷却查询：成员三生成动态 problem.pddl 时直接读，不翻内部事实。
    init_kb(20261202),
    kb_attack_cooldown_mode(Mode6), kb_attack_ready(R6a),
    format('    初始: 口径=~w, kb_attack_ready=~w~n', [Mode6, R6a]),
    ok('公开查询可读到口径 team', Mode6 == team),
    ok('初始本回合可规划攻击 = true', R6a == true),
    kb_move(chaser, entrance),
    quiet(api_execute_action(attack(chaser, entrance), _)),
    kb_bump_turn,
    kb_attack_ready(R6b),
    ok('上一回合 attack 生效后查询返回 false', R6b == false),
    kb_bump_turn,
    kb_attack_ready(R6c),
    ok('隔一回合后查询恢复 true', R6c == true),

    % 6d 适用范围：冷却只约束 api_* 规划攻击；内置回退的 resolve_encounters
    %    同房间遭遇不写 attack_event，不受冷却限制。
    % 注意：不能先跑 builtin_adversary_tick —— 它会把敌人随机移走，
    %       导致 resolve_encounters 没触发（旧写法是空测试）。
    %       这里直接让 chaser 留在玩家房间，只调 resolve_encounters。
    init_kb(20261202),
    kb_move(chaser, entrance),
    kb_hp(HP6d0),
    with_output_to(string(Log6d), resolve_encounters),
    kb_hp(HP6d1),
    format('    内置遭遇输出: ~s~n', [Log6d]),
    % 先证明遭遇真的发生了，否则下面的「不受冷却」是空断言
    ok('内置同房间遭遇确实触发（有输出/掉血）',
       ( HP6d1 < HP6d0 ; sub_string(Log6d, _, _, _, "right here") )),
    kb_bump_turn,
    kb_attack_ready(R6d),
    kb_attack_cooldown_mode(M6d),
    format('    内置遭遇后: kb_attack_ready=~w (口径 ~w)~n', [R6d, M6d]),
    ok('内置同房间遭遇不受冷却限制（查询仍 true）', R6d == true),

    writeln('--- [8] v3.1 联调反馈(2)：底层拾取只能取游戏物品 ---'),

    % 成员三实测：take(chaser,player,entrance) 曾返回 ok，且玩家从地图消失。
    init_kb(20261202),
    kb_move(chaser, entrance),
    api_validate_action(take(chaser, player, entrance), VP),
    format('    take(chaser,player,entrance) 校验 -> ~q~n', [VP]),
    ok('拾取玩家被拒（player 不是游戏物品）', VP \== ok),
    api_execute_action(take(chaser, player, entrance), VPX),
    ok('拾取玩家执行同样被拒', VPX \== ok),
    ok('玩家仍在 entrance（没被从地图删掉）',
       ( kb_player_room(RP), RP == entrance, at(player, entrance) )),
    ok('玩家没被误标为"被敌人携带"', \+ carried_by(_, player)),

    % 边界：敌人也不能被当物品拾取
    kb_move(thief, entrance),
    api_validate_action(take(chaser, thief, entrance), VT),
    ok('拾取另一个敌人同样被拒', VT \== ok),
    ok('被试图拾取的敌人仍在原地', at(thief, entrance)),

    % 反向确认：合法物品仍可拾取，没被 item_start 前置误伤
    init_kb(20261202),
    kb_move(chaser, crypt),
    api_execute_action(take(chaser, gem, crypt), VG8),
    ok('合法拾取 gem 仍成功（前置未误伤）', VG8 == ok),
    ok('gem 确实转为敌人携带', carried_by(chaser, gem)),

    writeln('--- [总检] 内置版赢局仍成立（裁决：内置行为不得变）---'),
    init_kb(20261202),
    quiet(do_go(north)),                       % library
    quiet(do_take(key)),
    quiet(do_go(east)),                        % vault
    quiet(do_take(sunstone)),
    quiet(do_go(west)),                        % library
    quiet(do_go(south)),                       % entrance
    check_outcome, kb_status(SWin), kb_turn(TWin),
    format('    6 步后状态=~w, turn=~w~n', [SWin,TWin]),
    ok('玩家仍能按原路线在 Turn 6 获胜', SWin == won),
    nl,
    writeln('===== 内置版验证结束 =====').

% 端到端夹具：供下面这条命令使用
%   printf 'go west\nmap\ngo north\ninventory\ngo south\nquit\n' | \
%     swipl -q -g "consult('verify_member3.pl'), install_e2e_hook, start_builtin, halt" clockwork_vault.pl
% 钩子每回合只执行 1 个显式 attack；把敌人挪到玩家房间是测试夹具，
% 目的是让「同房间」条件成立，好看清引擎会不会又叠加一次内置遭遇。
% 注意：v3 起默认全队攻击冷却，连续两个有效回合里第 2 次 attack 会被引擎
% 拒绝（illegal），所以端到端输出里只会出现 1 条 strikes you，这是预期行为。
install_e2e_hook :-
    assertz(pddl_adversary_tick :-
              ( kb_player_room(R),
                kb_move(chaser, R),
                ( api_execute_action(attack(chaser, R), _) -> true ; true ),
                ! )).

% ============================================================
% 集成版：动态定义 pddl_adversary_tick/0，模拟成员二的规划钩子
% 注意：故意不在文件头声明 :- dynamic，这样 run/0 里
%       current_predicate(pddl_adversary_tick/0) 才是 false（无钩子）。
% ============================================================
run_hook :-
    writeln('===== 成员三退回意见 · 集成版（PDDL 钩子在场）====='),
    nl,

    writeln('--- [2a] plan 里 1 次 attack，是否又跑内置同房间攻击 ---'),
    init_kb(20261202),
    kb_move(chaser, entrance),                 % 模拟 plan 已把敌人送到玩家同房间
    assertz(pddl_adversary_tick :-
              ( api_execute_action(attack(chaser, entrance), _) -> true ; true )),
    kb_hp(H0),
    with_output_to(string(Log), adversary_turn),
    kb_hp(H1), D is H0 - H1,
    format('    钩子执行 1 次 attack: HP ~w->~w (差 ~w)~n', [H0,H1,D]),
    format('    该敌人回合的全部输出: ~s~n', [Log]),
    ok('只扣一次血（1~3 点，原来会 1~3 再加 1~2）', (D >= 1, D =< 3)),
    ok('输出里只有 strikes you，没有内置 lashes out',
       \+ sub_string(Log, _, _, _, "lashes out")),
    ok('没有内置的 is right here with you',
       \+ sub_string(Log, _, _, _, "is right here with you")),

    writeln('--- [2b] 钩子成功但本回合只 wait（无显式 attack）---'),
    retractall(pddl_adversary_tick),
    assertz(pddl_adversary_tick :-
              ( api_execute_action(wait(chaser), _) -> true ; true )),
    init_kb(20261202),
    kb_move(chaser, entrance),
    kb_hp(H2),
    with_output_to(string(Log2), adversary_turn),
    kb_hp(H3),
    format('    钩子只 wait: HP ~w->~w ; 输出=~s~n', [H2,H3,Log2]),
    ok('引擎不自动追加任何伤害/遭遇', H3 =:= H2),

    writeln('--- [2c] 钩子失败时回退内置，且不崩、不双扣 ---'),
    retractall(pddl_adversary_tick),
    assertz(pddl_adversary_tick :- fail),
    init_kb(20261202),
    kb_move(chaser, entrance),
    kb_hp(H4),
    with_output_to(string(Log3), adversary_turn),
    kb_hp(H5),
    format('    钩子失败回退: HP ~w->~w ; 输出=~s~n', [H4,H5,Log3]),
    ok('回退路径未抛异常、扣血在内置单轮范围内(0~3)', (H4-H5 >= 0, H4-H5 =< 3)),
    ok('回退路径没有混用 plan 的 attack（无 strikes you）',
       \+ sub_string(Log3, _, _, _, "strikes you")),

    writeln('--- [4] v3 回退：只在本回合尚无规划动作生效时才回退 ---'),

    % 4a 动作前失败：动作预算仍满 -> 允许回退内置
    retractall(pddl_adversary_tick),
    assertz(pddl_adversary_tick :- fail),
    init_kb(20261202),
    with_output_to(string(Log4a), adversary_turn),
    ok('动作前失败 -> 回退内置 AI',
       sub_string(Log4a, _, _, _, "fallback: built-in AI")),

    % 4b 动作后失败：动作已生效 -> 不得回退
    retractall(pddl_adversary_tick),
    assertz(pddl_adversary_tick :-
              ( api_execute_action(move(thief, shrine, passage), _), fail )),
    init_kb(20261202),
    with_output_to(string(Log4b), adversary_turn),
    kb_adversary_room(thief, R4b), kb_adversary_room(chaser, C4b),
    format('    动作后失败: thief=~w chaser=~w~n', [R4b, C4b]),
    ok('动作后失败 -> 不再回退（thief 停在 passage）', R4b == passage),
    ok('动作后失败 -> 内置敌人没有额外移动 chaser', C4b == cellar),
    ok('动作后失败 -> 输出里没有 fallback 行',
       \+ sub_string(Log4b, _, _, _, "fallback: built-in AI")),

    % 4c 动作后抛错：异常被吞、动作保留、不回退、主循环不崩
    retractall(pddl_adversary_tick),
    assertz(pddl_adversary_tick :-
              ( api_execute_action(move(thief, shrine, passage), _),
                throw(hook_after_action) )),
    init_kb(20261202),
    with_output_to(string(Log4c), adversary_turn),
    kb_adversary_room(thief, R4c), kb_adversary_room(chaser, C4c),
    format('    动作后抛错: thief=~w chaser=~w~n', [R4c, C4c]),
    ok('动作后抛错 -> 不回退（thief 停在 passage）', R4c == passage),
    ok('动作后抛错 -> 内置敌人没有额外移动 chaser', C4c == cellar),
    ok('动作后抛错 -> 异常被捕获，主循环不崩',
       sub_string(Log4c, _, _, _, "PDDL hook error")),
    ok('动作后抛错 -> 输出里没有 fallback 行',
       \+ sub_string(Log4c, _, _, _, "fallback: built-in AI")),
    retractall(pddl_adversary_tick),

    writeln('--- [5] v3 攻击冷却（口径：全队 team）---'),
    init_kb(20261202),
    kb_move(chaser, entrance),
    quiet(api_execute_action(attack(chaser, entrance), K1)),
    kb_bump_turn,
    quiet(api_execute_action(attack(chaser, entrance), K2)),
    format('    同一敌人连打: 第1次=~q 第2次=~q~n', [K1, K2]),
    ok('第 1 回合 attack 成功', K1 == ok),
    ok('连续第 2 回合 attack 被冷却拒绝', K2 \== ok),

    init_kb(20261202),
    kb_move(chaser, entrance), kb_move(thief, entrance),
    quiet(api_execute_action(attack(chaser, entrance), K3)),
    kb_bump_turn,
    quiet(api_execute_action(attack(thief, entrance), K4)),
    format('    换敌连打: 第1次(chaser)=~q 第2次(thief)=~q~n', [K3, K4]),
    ok('换一个敌人连打也被拒（确认是全队口径，非单敌）', K4 \== ok),

    init_kb(20261202),
    kb_move(chaser, entrance),
    quiet(api_execute_action(attack(chaser, entrance), _K5)),
    kb_bump_turn, kb_bump_turn,
    quiet(api_execute_action(attack(chaser, entrance), K6)),
    ok('隔一个回合后可以再次 attack', K6 == ok),

    % 同样不能在 resolve_encounters 前跑 builtin_adversary_tick（会把敌人移走）。
    init_kb(20261202),
    kb_move(chaser, entrance),
    with_output_to(string(_), resolve_encounters),
    kb_bump_turn,
    kb_move(chaser, entrance),
    api_validate_action(attack(chaser, entrance), KC),
    ok('内置路径不写 attack_event，冷却不误伤下一回合', KC == ok),

    writeln('--- [7] v3.1 集成版：公开查询与实际执行一致、钥匙保护同生效 ---'),

    % 7c 兼容承诺：快照形状 9 参数不变（成员二状态转换代码不用的前提）。
    init_kb(20261202),
    kb_snapshot(Snap),
    ok('kb_snapshot/1 仍是 9 参数 kb(...)（成员二接口形状不变）',
       functor(Snap, kb, 9)),
    init_kb(20261202),
    kb_move(chaser, entrance),
    kb_attack_ready(Q1),
    quiet(api_execute_action(attack(chaser, entrance), A1)),
    kb_bump_turn,
    kb_attack_ready(Q2),
    quiet(api_execute_action(attack(chaser, entrance), A2)),
    format('    查询 true/false -> ~w/~w ; 两次 attack -> ~q/~q~n', [Q1,Q2,A1,A2]),
    ok('查询 true 时执行确实成功', (Q1 == true, A1 == ok)),
    ok('查询 false 时执行确实被拒（查询与引擎同源）', (Q2 == false, A2 \== ok)),
    init_kb(20261202),
    kb_move(thief, library),
    api_validate_action(take(thief, key, library), HK),
    ok('钩子路径下敌人拿 key 同样被引擎拒绝', HK \== ok),

    nl,
    writeln('===== 集成版验证结束 =====').
