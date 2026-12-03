:- user:ensure_loaded('member3_fixture.pl').
:- use_module('../adversary/state_converter').
:- use_module('../adversary/goal_manager').
:- use_module('../adversary/plan_monitor').
:- use_module('../adversary/dynamic_planner').

:- begin_tests(member3).

setup_demo :-
    user:init_kb(20261202),
    user:reset_adversary(callback(user:demo_plan)).

turn(Command) :-
    user:execute_command(Command), user:check_outcome,
    (user:kb_status(running) -> user:adversary_tick, user:check_outcome ; true).

test(two_phases_win, [setup(setup_demo)]) :-
    turn(go(north)), assertion(user:kb_adversary_room(chaser, library)),
    assertion(user:kb_adversary_room(thief, shrine)),
    turn(take(key)), assertion(user:kb_adversary_room(thief, passage)),
    turn(go(east)),
    turn(take(sunstone)), assertion(user:kb_adversary_role(thief, chaser)),
    user:kb_hp(Before),
    turn(go(west)), user:kb_hp(After), assertion(Before > After),
    turn(go(south)), assertion(user:kb_status(won)), assertion(user:kb_turn(6)).

test(invalid_command_and_budget, [setup(setup_demo)]) :-
    user:execute_command(go(west)), assertion(user:kb_turn(0)),
    turn(go(north)),
    user:adversary_tick,
    assertion(user:kb_adversary_room(thief, shrine)),
    assertion(user:kb_enemy_actions_left(0)).

test(stale_attack, [setup(setup_demo)]) :-
    turn(go(north)),
    user:execute_command(go(south)),
    Action = attack(chaser, library),
    advance_queue(hunt, hunt(chaser,library), [Action], Rest, Result),
    assertion(Rest == []), assertion(Result == replan(world_rejected(Action))),
    assertion(user:kb_enemy_actions_left(1)).

test(guard_rechecks_thief_from_any_room, [setup(setup_demo)]) :-
    user:kb_move(thief, cellar),
    Action = move(thief, cellar, passage),
    advance_queue(guard, guard_corridor, [Action], [], Rejected),
    assertion(Rejected = replan(_)),
    assertion(user:kb_adversary_room(thief, cellar)),
    assertion(user:kb_enemy_actions_left(1)),
    user:kb_move(chaser, library),
    advance_queue(guard, guard_corridor, [Action], [], Executed),
    assertion(Executed == executed(Action)),
    assertion(user:kb_adversary_room(thief, passage)).

test(stale_cached_step_is_replanned, [setup(setup_demo)]) :-
    user:reset_adversary(callback(plunit_member3:changing_plan)),
    turn(go(north)),
    turn(take(key)),
    assertion(user:kb_adversary_room(thief, passage)),
    assertion(user:kb_enemy_actions_left(0)).

changing_plan(State, guard_corridor, plan(Actions)) :-
    (   State.turn =:= 1
    ->  Actions = [move(chaser,cellar,library),take(chaser,key,library)]
    ;   Actions = [move(thief,shrine,passage)]
    ).

test(restart_at_same_turn, [setup(setup_demo)]) :-
    turn(go(north)), setup_demo, turn(go(north)),
    assertion(user:kb_adversary_room(chaser, library)),
    assertion(user:kb_adversary_room(thief, shrine)).

test(team_cooldown, [setup(setup_demo)]) :-
    user:kb_move(chaser, entrance), user:kb_move(thief, entrance),
    user:api_execute_action(attack(chaser,entrance), ok),
    user:kb_bump_turn,
    adversary_snapshot(State), assertion(State.attack_ready == false),
    assertion(user:api_execute_action(attack(thief,entrance), illegal(_))),
    user:kb_bump_turn,
    assertion(user:api_execute_action(attack(thief,entrance), ok)).

test(unsolved_waits, [setup(setup_demo)]) :-
    user:reset_adversary(callback(plunit_member3:unsolved)),
    turn(go(north)), assertion(user:kb_enemy_actions_left(0)),
    assertion(user:kb_adversary_room(chaser, cellar)).

test(solver_exception_waits, [setup(setup_demo)]) :-
    user:reset_adversary(callback(plunit_member3:broken)),
    turn(go(north)), assertion(user:kb_enemy_actions_left(0)),
    assertion(user:kb_adversary_room(chaser, cellar)).

test(problem_file_cleaned_on_solver_error, [setup(setup_demo)]) :-
    adversary_snapshot(State),
    request_plan(pddl(path(member3_missing_solver), unused, plunit_member3:record_problem),
                 State, guard_corridor, Result),
    nb_getval(member3_test_problem, Problem),
    assertion(Result = error(_)), assertion(\+ exists_file(Problem)).

record_problem(_, _, Problem) :-
    nb_setval(member3_test_problem, Problem),
    setup_call_cleanup(open(Problem, write, Stream),
                       writeln(Stream, '(define (problem smoke))'), close(Stream)).

unsolved(_, _, no_solution).
broken(_, _, _) :- throw(test_solver_error).

:- end_tests(member3).
