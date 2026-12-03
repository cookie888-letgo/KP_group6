:- module(plan_monitor, [advance_queue/5]).
:- use_module(cooperation).
:- use_module('../planning/planning', [advance_plan/4]).

advance_queue(_, _, [], [], empty).
advance_queue(Phase, Key, [Action|Rest], Remaining, Outcome) :-
    (   cooperative_action(Phase, Action, Actor)
    ->  advance_plan(Actor, plan([Action|Rest]), Remaining, Outcome)
    ;   Remaining = [],
        Outcome = replan(cooperation_or_action(Key, Action))
    ).
