:- user:ensure_loaded('../clockwork_vault.pl').

:- begin_tests(member2_planning).

:- use_module(library(pcre), [re_matchsub/4, re_replace/4]).
:- use_module(library(readutil), [read_file_to_string/3]).
:- use_module(planning).
:- use_module(planning_demo, [run_demo/1]).
:- use_module(plan_parser, [read_plan_file/2]).

test(opening_matches_the_live_kb, [setup(init_game)]) :-
    with_temp_file(check_opening_facts).

test(two_enemies_act_in_order_and_use_one_action_per_turn, [setup(init_game)]) :-
    opening_plan(plan(Actions)),
    First = move(chaser, cellar, library),
    Second = move(thief, shrine, passage),
    assertion(Actions == [First, Second]),
    player_step(go(north)),
    advance_plan(chaser, plan(Actions), Tail, executed(First)),
    assertion(Tail == [Second]),
    assertion(user:kb_adversary_room(thief, shrine)),
    assertion(user:kb_enemy_actions_left(0)),
    user:kb_turn(Turn),
    user:execute_command(take(sunstone)),
    assertion(user:kb_turn(Turn)),
    advance_plan(thief, plan(Tail), [], Rejected),
    assertion(Rejected == replan(world_rejected(Second))),
    assertion(user:kb_adversary_room(thief, shrine)),
    player_step(take(key)),
    advance_plan(thief, plan(Tail), [], executed(Second)),
    assertion(user:kb_adversary_room(chaser, library)),
    assertion(user:kb_adversary_room(thief, passage)).

test(thief_cannot_guard_when_chaser_cannot_reach_library) :-
    with_temp_file(check_guard_dependency).

test(vault_and_player_only_items_are_unreachable_in_pddl) :-
    with_temp_file(check_protected_goals).

test(legal_gem_pickup_and_drop, [setup(init_game)]) :-
    player_step(go(north)),
    execute_action(move(thief, shrine, crypt), executed),
    player_step(take(key)),
    execute_action(take(thief, gem, crypt), executed),
    assertion(user:kb_carried(thief, gem)),
    with_temp_file(check_drop_plan),
    player_step(go(east)),
    execute_action(drop(thief, gem, crypt), executed),
    assertion(user:kb_item_room(gem, crypt)),
    assertion(\+ user:kb_carried(thief, gem)).

test(attack_passes_the_cooldown_to_the_whole_team, [setup(init_game)]) :-
    user:kb_move(chaser, library),
    user:kb_move(thief, library),
    player_step(go(north)),
    with_temp_file(check_joint_attacks),
    execute_action(attack(chaser, library), executed),
    player_step(take(key)),
    assertion(user:kb_attack_ready(false)),
    with_temp_file(check_cooldown_problem),
    execute_action(attack(thief, library), Rejected),
    assertion(Rejected == invalid(world_rejected(attack(thief, library)))),
    execute_action(wait(thief), executed),
    player_step(take(scroll)),
    assertion(user:kb_attack_ready(true)),
    execute_action(attack(thief, library), executed).

test(standard_route_switches_to_attack_and_wins) :-
    with_output_to(string(Output), run_demo(path(pyperplan))),
    assertion(user:kb_status(won)),
    assertion(user:kb_turn(6)),
    assertion(user:kb_enemy_actions_left(1)),
    assertion(sub_string(Output, _, _, _, "goal_changed(hunt)")),
    assertion(sub_string(Output, _, _, _, "[PDDL] attack(chaser,library)")),
    findall(Before, sub_string(Output, Before, _, _, "strikes you!"), Strikes),
    assertion(Strikes = [_]).

test(stale_move_rejects_an_outdated_origin_and_can_replan, [setup(init_game)]) :-
    opening_plan(plan([_, OldAction])),
    player_step(go(north)),
    execute_action(move(thief, shrine, crypt), executed),
    player_step(take(key)),
    advance_plan(thief, plan([OldAction]), [], Decision),
    assertion(Decision == replan(world_rejected(OldAction))),
    assertion(user:kb_enemy_actions_left(1)),
    planning_files(Domain, _),
    planning_demo:solve_live(path(pyperplan), Domain, guard_corridor, plan(Fresh)),
    First = move(chaser, cellar, library),
    advance_plan(chaser, plan(Fresh), _, executed(First)),
    assertion(user:kb_enemy_actions_left(0)).

test(attack_fails_if_the_player_has_left, [setup(init_game)]) :-
    user:kb_move(chaser, library),
    player_step(go(north)),
    planning_files(Domain, _),
    planning_demo:solve_live(path(pyperplan), Domain, hunt(chaser, library), Plan),
    assertion(Plan == plan([attack(chaser, library)])),
    player_step(go(south)),
    user:kb_hp(Before),
    advance_plan(chaser, Plan, [], Decision),
    assertion(Decision == replan(world_rejected(attack(chaser, library)))),
    assertion(user:kb_hp(Before)).

test(non_adjacent_move_is_rejected_without_a_state_change, [setup(init_game)]) :-
    player_step(go(north)),
    user:kb_snapshot(Before),
    Action = move(thief, shrine, entrance),
    advance_plan(thief, plan([Action]), [], Decision),
    assertion(Decision == replan(world_rejected(Action))),
    assertion(user:kb_snapshot(Before)).

test(wrong_adversary_is_rejected, [setup(init_game)]) :-
    player_step(go(north)),
    Action = move(chaser, cellar, library),
    advance_plan(thief, plan([Action]), [], Decision),
    assertion(Decision == replan(actor_mismatch(thief, chaser))),
    assertion(user:kb_adversary_room(chaser, cellar)).

test(player_and_enemies_are_not_items, [setup(init_game)]) :-
    player_step(go(north)),
    execute_action(move(chaser, cellar, library), executed),
    player_step(take(key)),
    execute_action(take(chaser, player, library), PlayerResult),
    execute_action(take(chaser, chaser, library), EnemyResult),
    assertion(PlayerResult == invalid(unknown_item(player))),
    assertion(EnemyResult == invalid(unknown_item(chaser))),
    assertion(user:kb_player_room(library)).

test(malformed_and_unknown_actions_are_rejected) :-
    validate_action(move(_, shrine, passage), Unbound),
    validate_action(wait(42), BadType),
    validate_action(teleport(thief, vault), Unknown),
    assertion(Unbound == invalid(non_ground_action)),
    assertion(BadType == invalid(unsupported_action(wait(42)))),
    assertion(Unknown == invalid(unsupported_action(teleport(thief, vault)))).

test(plan_parser_handles_aliases_and_numbered_lines) :-
    with_temp_file(check_plan_text).

test(plan_parser_reports_bad_lines, [throws(error(invalid_plan_line(2, _), _))]) :-
    with_temp_file(check_malformed_plan).

test(zero_step_plan_preserves_the_game_state, [setup(init_game)]) :-
    with_temp_file(check_empty_plan).

test(no_solution_ignores_stale_output_and_waits, [setup(init_game)]) :-
    player_step(go(north)),
    with_temp_file(check_no_solution).

test(malformed_pddl_returns_a_solver_error_and_waits, [setup(init_game)]) :-
    player_step(go(north)),
    with_temp_file(check_planner_error).

init_game :- user:init_kb(20261202).

player_step(Command) :-
    user:kb_turn(Before),
    user:execute_command(Command),
    user:kb_turn(After),
    After =:= Before + 1,
    user:check_outcome.

opening_plan(Plan) :-
    planning_files(Domain, Opening),
    solve_plan(path(pyperplan), Domain, Opening, Plan).

read_opening(Domain, Text) :-
    planning_files(Domain, Opening),
    read_file_to_string(Opening, Text, []).

with_temp_file(Check) :-
    setup_call_cleanup(
        tmp_file_stream(utf8, File, Stream),
        (close(Stream), call(Check, File)),
        delete_file(File)).

write_text(Path, Text) :-
    setup_call_cleanup(
        open(Path, write, Stream, [encoding(utf8)]),
        format(Stream, '~s', [Text]),
        close(Stream)).

replace_goal(Text, Goal, Result) :-
    format(string(Replacement), '(:goal (and ~s))~n)~n', [Goal]),
    re_replace("(?s)\\(:goal.*$", Replacement, Text, Result).

check_opening_facts(File) :-
    read_opening(_, Opening),
    planning_demo:game_state(State),
    write_problem(State, guard_corridor, File),
    read_file_to_string(File, Dynamic, []),
    problem_facts(File, Opening, StaticFacts),
    problem_facts(File, Dynamic, DynamicFacts),
    assertion(StaticFacts == DynamicFacts).

problem_facts(File, Text, Facts) :-
    re_matchsub("(?s)\\(:init(.*?)\\)\\s*\\(:goal", Text, Match, []),
    get_dict(1, Match, Init),
    write_text(File, Init),
    read_plan_file(File, Unsorted),
    msort(Unsorted, Facts).

check_guard_dependency(File) :-
    read_opening(Domain, Text),
    re_replace("\\(link cellar [a-z]+\\)"/g, "", Text, NoChaserExits),
    replace_goal(NoChaserExits, "(at thief passage)", GoalText),
    write_text(File, GoalText),
    solve_plan(path(pyperplan), Domain, File, Plan),
    assertion(Plan == no_solution).

check_protected_goals(File) :-
    read_opening(Domain, Text),
    forall(member(Goal, ["(at thief vault)", "(at chaser vault)",
                         "(carrying chaser key)", "(carrying thief sunstone)"]),
           (   replace_goal(Text, Goal, Updated),
               write_text(File, Updated),
               solve_plan(path(pyperplan), Domain, File, Plan),
               assertion(Plan == no_solution)
           )),
    replace_goal(Text, "(carrying thief gem)", LootGoal),
    write_text(File, LootGoal),
    solve_plan(path(pyperplan), Domain, File, LootPlan),
    assertion(LootPlan == plan([move(thief, shrine, crypt), take(thief, gem, crypt)])),
    re_replace("\\(at thief shrine\\)", "(at thief vault)", Text, AtVault),
    replace_goal(AtVault, "(carrying thief sunstone)", InVaultGoal),
    write_text(File, InVaultGoal),
    solve_plan(path(pyperplan), Domain, File, NoSunstone),
    assertion(NoSunstone == no_solution),
    re_replace("\\(item_at key library\\)", "(carrying thief key)", Text, HasKey),
    replace_goal(HasKey, "(at thief vault)", EnterVaultGoal),
    write_text(File, EnterVaultGoal),
    solve_plan(path(pyperplan), Domain, File, NoVault),
    assertion(NoVault == no_solution).

check_drop_plan(File) :-
    planning_files(Domain, _),
    planning_demo:game_state(State),
    write_problem(State, guard_corridor, File),
    read_file_to_string(File, Text, []),
    replace_goal(Text, "(item_at gem gallery)", Goal),
    write_text(File, Goal),
    solve_plan(path(pyperplan), Domain, File, plan(Actions)),
    last(Actions, Last),
    assertion(Last == drop(thief, gem, gallery)).

check_joint_attacks(File) :-
    planning_files(Domain, _),
    planning_demo:game_state(State),
    write_problem(State, hunt(chaser, library), File),
    read_file_to_string(File, Text, []),
    replace_goal(Text, "(attacked chaser) (attacked thief)", Joint),
    write_text(File, Joint),
    solve_plan(path(pyperplan), Domain, File, Plan),
    assertion((Plan = plan([attack(First, library), Middle, attack(Last, library)]),
               First \== Last,
               Middle \= attack(_, _))).

check_cooldown_problem(File) :-
    planning_files(Domain, _),
    planning_demo:game_state(State),
    write_problem(State, hunt(thief, library), File),
    read_file_to_string(File, Text, []),
    assertion(\+ sub_string(Text, _, _, _, "(attack_ready)")),
    solve_plan(path(pyperplan), Domain, File, Plan),
    assertion((Plan = plan([First, attack(thief, library)]), First \= attack(_, _))).

check_plan_text(File) :-
    write_text(File, "; comment\n\n(move-thief-to-passage thief shrine passage)\n(move-thief thief shrine crypt)\n0: (ATTACK CHASER ENTRANCE) [1]\n"),
    read_plan_file(File, Actions),
    assertion(Actions == [move(thief, shrine, passage), move(thief, shrine, crypt),
                          attack(chaser, entrance)]).

check_malformed_plan(File) :-
    write_text(File, "\n(move thief shrine\n"),
    read_plan_file(File, _).

check_empty_plan(File) :-
    read_opening(Domain, Text),
    replace_goal(Text, "(at thief shrine)", Updated),
    write_text(File, Updated),
    solve_plan(path(pyperplan), Domain, File, Plan),
    assertion(Plan == plan([])),
    user:kb_snapshot(Before),
    advance_plan(thief, Plan, [], Decision),
    assertion(Decision == plan_complete),
    assertion(user:kb_snapshot(Before)).

check_no_solution(File) :-
    read_opening(Domain, Text),
    replace_goal(Text, "(carrying thief sunstone)", Updated),
    write_text(File, Updated),
    atom_concat(File, '.soln', Stale),
    OldPlan = "(move thief shrine passage)\n",
    setup_call_cleanup(
        write_text(Stale, OldPlan),
        (   solve_plan(path(pyperplan), Domain, File, Result),
            assertion(Result == no_solution),
            read_file_to_string(Stale, Contents, []),
            assertion(Contents == OldPlan),
            user:kb_snapshot(Before),
            advance_plan(thief, Result, [], Decision),
            assertion(Decision == wait(no_solution)),
            assertion(user:kb_snapshot(Before)),
            assertion(user:kb_enemy_actions_left(0))
        ),
        delete_file(Stale)).

check_planner_error(File) :-
    planning_files(Domain, _),
    write_text(File, "(bad PDDL)"),
    solve_plan(path(pyperplan), Domain, File, error(Failure)),
    Failure = solver_failed(exit(Code), Stderr),
    assertion(Code > 0),
    assertion(Stderr \== ""),
    user:kb_snapshot(Before),
    advance_plan(thief, error(Failure), [], Decision),
    assertion(Decision == wait(planner_error(Failure))),
    assertion(user:kb_snapshot(Before)),
    assertion(user:kb_enemy_actions_left(0)).

:- end_tests(member2_planning).
