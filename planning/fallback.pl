:- module(fallback, [advance_plan/4]).

:- use_module(action_validator, [action_actor/2]).
:- use_module(action_executor, [execute_action/2]).

%! advance_plan(+Actor, +PlanResult, -Remaining, -Decision) is det.
%  Execute at most one action for Actor. The caller schedules any replanning.
advance_plan(Actor, plan([Action|Rest]), Remaining, Decision) :-
    !,
    (   action_actor(Action, PlannedActor), PlannedActor \== Actor
    ->  Decision = replan(actor_mismatch(Actor, PlannedActor)),
        Remaining = []
    ;   execute_action(Action, Result),
        (   Result == executed
        ->  Decision = executed(Action),
            Remaining = Rest
        ;   Result = invalid(Reason),
            Decision = replan(Reason),
            Remaining = []
        )
    ).
advance_plan(_, plan([]), [], plan_complete) :- !.
advance_plan(Actor, no_solution, [], Decision) :-
    !,
    wait_for_next_turn(Actor, no_solution, Decision).
advance_plan(Actor, error(Reason), [], Decision) :-
    wait_for_next_turn(Actor, planner_error(Reason), Decision).

wait_for_next_turn(Actor, Reason, Decision) :-
    execute_action(wait(Actor), Result),
    (   Result == executed
    ->  Decision = wait(Reason)
    ;   Result = invalid(Why),
        Decision = wait_rejected(Reason, Why)
    ).
