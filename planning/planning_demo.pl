:- module(planning_demo, [run_demo/1]).

:- user:ensure_loaded('../clockwork_vault.pl').
:- use_module(planning).

%! run_demo(+Executable) is det.
%  Run the opening thief plan against a real, initialized game.
run_demo(Executable) :-
    user:init_kb(20261202),
    planning_files(Domain, Problem),
    solve_plan(Executable, Domain, Problem, Plan),
    replay_thief_plan(Plan),
    (   user:kb_carried(thief, sunstone), user:kb_status(lost)
    ->  writeln(goal_reached(carrying(thief, sunstone))),
        writeln(game_status(lost))
    ;   throw(error(demo_goal_not_reached, _))
    ).

replay_thief_plan(Plan) :-
    advance_plan(thief, Plan, Remaining, Decision),
    (   Decision = executed(Action)
    ->  writeln(Action),
        user:check_outcome,
        replay_thief_plan(plan(Remaining))
    ;   Decision == plan_complete
    ->  true
    ;   throw(error(demo_stopped(Decision), _))
    ).
