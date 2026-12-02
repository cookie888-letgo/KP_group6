:- user:ensure_loaded('../clockwork_vault.pl').

:- begin_tests(member2_planning).

:- use_module(library(pcre), [re_matchsub/4, re_replace/4]).
:- use_module(library(readutil), [read_file_to_string/3]).
:- use_module(planning).
:- use_module(plan_parser, [read_plan_file/2]).

test(opening_matches_the_live_kb, [setup(init_game)]) :-
    with_temp_file(check_opening_facts).

test(thief_plan_moves_and_takes_sunstone, [setup(init_game)]) :-
    planning_files(Domain, Problem),
    solve_plan(path(pyperplan), Domain, Problem, plan(Actions)),
    assertion(length(Actions, 3)),
    last(Actions, Last),
    assertion(Last == take(thief, sunstone, vault)),
    execute_plan(thief, Actions),
    assertion(user:kb_adversary_room(thief, vault)),
    assertion(user:kb_carried(thief, sunstone)),
    assertion(user:kb_item_room(sunstone, none)),
    user:check_outcome,
    assertion(user:kb_status(lost)).

test(attack_plan_uses_the_live_combat_api, [setup(init_game)]) :-
    with_temp_file(check_attack_plan).

test(drop_plan_leaves_the_gem_in_the_goal_room, [setup(init_game)]) :-
    with_temp_file(check_drop_plan).

test(main_enemy_turn_calls_the_planning_hook,
     [setup(init_game), condition(\+ current_predicate(user:pddl_adversary_tick/0))]) :-
    Action = move(thief, shrine, passage),
    setup_call_cleanup(
        assertz(user:(pddl_adversary_tick :-
                         planning:advance_plan(thief, plan([Action]), [], executed(Action))),
                Hook),
        user:adversary_turn,
        (erase(Hook), abolish(user:pddl_adversary_tick/0))),
    assertion(user:kb_adversary_room(thief, passage)),
    assertion(user:kb_adversary_room(chaser, cellar)).

test(legal_turn_executes_only_the_first_action, [setup(init_game)]) :-
    First = move(thief, shrine, passage),
    Second = move(thief, passage, vault),
    advance_plan(thief, plan([First, Second]), Remaining, Decision),
    assertion(Decision == executed(First)),
    assertion(Remaining == [Second]),
    assertion(user:kb_adversary_room(thief, passage)).

test(non_adjacent_move_is_rejected_without_a_state_change, [setup(init_game)]) :-
    user:kb_snapshot(Before),
    Action = move(thief, shrine, entrance),
    advance_plan(thief, plan([Action]), Remaining, Decision),
    assertion(Decision == replan(world_rejected(Action))),
    assertion(Remaining == []),
    assertion(user:kb_snapshot(Before)).

test(stale_move_rejects_an_outdated_origin, [setup(init_game)]) :-
    execute_action(move(thief, shrine, crypt), executed),
    Action = move(thief, shrine, passage),
    advance_plan(thief, plan([Action]), [], Decision),
    assertion(Decision == replan(world_rejected(Action))),
    assertion(user:kb_adversary_room(thief, crypt)).

test(stale_take_rejects_a_sunstone_in_the_player_inventory, [setup(init_game)]) :-
    execute_plan(thief, [move(thief, shrine, passage), move(thief, passage, vault)]),
    with_output_to(string(_),
                   (user:do_go(north), user:do_take(key),
                    user:do_go(east), user:do_take(sunstone))),
    assertion(user:kb_item_room(sunstone, held)),
    user:kb_snapshot(Before),
    Action = take(thief, sunstone, vault),
    advance_plan(thief, plan([Action]), [], Decision),
    assertion(Decision == replan(world_rejected(Action))),
    assertion(user:kb_snapshot(Before)),
    assertion(\+ user:kb_carried(thief, sunstone)).

test(attack_fails_if_the_player_has_left, [setup(init_game)]) :-
    execute_plan(chaser, [move(chaser, cellar, library), move(chaser, library, entrance)]),
    with_output_to(string(_), user:do_go(north)),
    user:kb_hp(Before),
    Action = attack(chaser, entrance),
    advance_plan(chaser, plan([Action]), [], Decision),
    assertion(Decision == replan(world_rejected(Action))),
    assertion(user:kb_hp(Before)).

test(wrong_adversary_is_rejected, [setup(init_game)]) :-
    Action = move(chaser, cellar, library),
    advance_plan(thief, plan([Action]), [], Decision),
    assertion(Decision == replan(actor_mismatch(thief, chaser))),
    assertion(user:kb_adversary_room(chaser, cellar)).

test(player_is_not_an_item, [setup(init_game)]) :-
    execute_plan(chaser, [move(chaser, cellar, library), move(chaser, library, entrance)]),
    execute_action(take(chaser, player, entrance), Result),
    assertion(Result == invalid(unknown_item(player))),
    assertion(user:kb_player_room(entrance)).

test(malformed_and_unknown_actions_are_rejected) :-
    validate_action(move(_, shrine, passage), Unbound),
    validate_action(wait(42), BadType),
    validate_action(teleport(thief, vault), Unknown),
    assertion(Unbound == invalid(non_ground_action)),
    assertion(BadType == invalid(unsupported_action(wait(42)))),
    assertion(Unknown == invalid(unsupported_action(teleport(thief, vault)))).

test(plan_parser_handles_blank_and_numbered_lines) :-
    with_temp_file(check_plan_text).

test(plan_parser_reports_bad_lines, [throws(error(invalid_plan_line(2, _), _))]) :-
    with_temp_file(check_malformed_plan).

test(zero_step_plan_preserves_the_game_state, [setup(init_game)]) :-
    with_temp_file(check_empty_plan).

test(no_solution_ignores_stale_output_and_waits, [setup(init_game)]) :-
    with_temp_file(check_no_solution).

test(malformed_pddl_returns_a_solver_error_and_waits, [setup(init_game)]) :-
    with_temp_file(check_planner_error).

init_game :-
    user:init_kb(20261202).

execute_plan(Actor, Actions) :-
    advance_plan(Actor, plan(Actions), Rest, Decision),
    (   Decision = executed(_)
    ->  execute_plan(Actor, Rest)
    ;   assertion(Decision == plan_complete)
    ).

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

check_opening_facts(File) :-
    read_opening(_, Text),
    re_matchsub("(?s)\\(:init(.*?)\\)\\s*\\(:goal", Text, Match, []),
    get_dict(1, Match, Init),
    write_text(File, Init),
    read_plan_file(File, PddlFacts),
    user:kb_snapshot(kb(_, Player, [], _, _, running, Items, Adversaries, _)),
    findall(at(A, R), member(A-R-_, Adversaries), EnemyFacts),
    findall(item_at(I, R), member(I-R, Items), ItemFacts),
    findall(link(A, B), user:kb_connection(A, _, B), LinkFacts),
    append([[player_at(Player)], EnemyFacts, ItemFacts, LinkFacts], LiveFacts),
    msort(LiveFacts, Sorted),
    msort(PddlFacts, PddlSorted),
    assertion(PddlSorted == Sorted).

check_attack_plan(File) :-
    read_opening(Domain, Text),
    re_replace("\\(carrying thief sunstone\\)", "(attacked chaser)", Text, Modified),
    write_text(File, Modified),
    solve_plan(path(pyperplan), Domain, File, plan(Actions)),
    last(Actions, Last),
    assertion(Last == attack(chaser, entrance)),
    user:kb_hp(Before),
    with_output_to(string(Output), execute_plan(chaser, Actions)),
    user:kb_hp(After),
    Damage is Before - After,
    assertion(between(1, 3, Damage)),
    assertion(once(sub_string(Output, _, _, _, "chaser strikes you!"))).

check_drop_plan(File) :-
    execute_plan(thief, [move(thief, shrine, crypt), take(thief, gem, crypt)]),
    read_opening(Domain, Text),
    re_replace("\\(at thief shrine\\)", "(at thief crypt)", Text, Positioned),
    re_replace("\\(item_at gem crypt\\)", "(carrying thief gem)", Positioned, Holding),
    re_replace("\\(carrying thief sunstone\\)", "(item_at gem gallery)", Holding, Modified),
    write_text(File, Modified),
    solve_plan(path(pyperplan), Domain, File, plan(Actions)),
    last(Actions, Last),
    assertion(Last == drop(thief, gem, gallery)),
    execute_plan(thief, Actions),
    assertion(user:kb_item_room(gem, gallery)),
    assertion(\+ user:kb_carried(thief, gem)).

check_plan_text(File) :-
    write_text(File, "; comment\n\n(move thief shrine passage)\n0: (ATTACK CHASER ENTRANCE) [1]\n"),
    read_plan_file(File, Actions),
    assertion(Actions == [move(thief, shrine, passage), attack(chaser, entrance)]).

check_malformed_plan(File) :-
    write_text(File, "\n(move thief shrine\n"),
    read_plan_file(File, _).

check_empty_plan(File) :-
    read_opening(Domain, Text),
    re_replace("\\(carrying thief sunstone\\)", "(at thief shrine)", Text, Modified),
    write_text(File, Modified),
    solve_plan(path(pyperplan), Domain, File, Plan),
    assertion(Plan == plan([])),
    user:kb_snapshot(Before),
    advance_plan(thief, Plan, [], Decision),
    assertion(Decision == plan_complete),
    assertion(user:kb_snapshot(Before)).

check_no_solution(File) :-
    read_opening(Domain, Text),
    write_text(File, Text),
    solve_plan(path(pyperplan), Domain, File, plan([_|_])),
    re_replace("\\(item_at sunstone vault\\)", "", Text, Modified),
    write_text(File, Modified),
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
            assertion(user:kb_snapshot(Before))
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
    assertion(user:kb_snapshot(Before)).

:- end_tests(member2_planning).
