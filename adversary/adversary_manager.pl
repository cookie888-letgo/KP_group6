:- module(adversary_manager, [reset_adversary/1, reset_adversary/2, adversary_tick/0]).
:- use_module(state_converter).
:- use_module(goal_manager).
:- use_module(plan_monitor).
:- use_module(dynamic_planner).
:- use_module('../planning/planning', [advance_plan/4, execute_action/2]).

:- dynamic session/5.

reset_adversary(Backend) :-
    reset_adversary(Backend, []).

reset_adversary(Backend, Opening) :-
    retractall(session(_, _, _, _, _)),
    assertz(session(Backend, guard, -1, guard_corridor, Opening)).

adversary_tick :-
    (   session(Backend, OldPhase, LastTurn, OldGoal, Queue),
        adversary_snapshot(State),
        State.status == running,
        State.budget > 0,
        State.turn > LastTurn
    ->  select_phase(OldPhase, State, Phase),
        (   OldPhase == guard, Phase == hunt
        ->  user:kb_set_role(thief, chaser),
            format('  [Adversary] guard -> hunt~n')
        ;   true
        ),
        adversary_snapshot(Current),
        phase_goal(Phase, Current, Goal),
        perform_turn(Backend, Current, Phase, OldGoal, Goal, Queue, Remaining),
        retractall(session(_, _, _, _, _)),
        assertz(session(Backend, Phase, State.turn, Goal, Remaining))
    ;   true
    ).

perform_turn(_, _, _, _, hold, _, []) :-
    !,
    wait(no_reachable_target).
perform_turn(Backend, State, Phase, OldGoal, Goal, Queue, Remaining) :-
    (   OldGoal == Goal, Queue = [_|_]
    ->  advance_queue(Phase, Goal, Queue, Tail, Outcome),
        (   Outcome = executed(Action)
        ->  report(Action), Remaining = Tail
        ;   format('  [Adversary] ~w~n', [Outcome]),
            fresh_plan(Backend, State, Phase, Goal, Remaining)
        )
    ;   (   OldGoal \== none, OldGoal \== Goal
        ->  format('  [Adversary] new goal: ~w~n', [Goal])
        ;   true
        ),
        fresh_plan(Backend, State, Phase, Goal, Remaining)
    ).

fresh_plan(Backend, State, Phase, Goal, Remaining) :-
    request_plan(Backend, State, Goal, Result),
    (   Result = plan([First|Rest])
    ->  advance_queue(Phase, Goal, [First|Rest], Tail, Outcome),
        (   Outcome = executed(Action)
        ->  report(Action), Remaining = Tail
        ;   wait(Outcome), Remaining = []
        )
    ;   Result == plan([])
    ->  wait(goal_complete), Remaining = []
    ;   advance_plan(chaser, Result, [], Decision),
        format('  [Adversary] ~w~n', [Decision]),
        Remaining = []
    ).

wait(Reason) :-
    execute_action(wait(chaser), Result),
    format('  [Adversary] wait(~w): ~w~n', [Reason, Result]).

report(Action) :- format('  [Adversary] executed ~w~n', [Action]).
