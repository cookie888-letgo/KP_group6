:- module(goal_manager, [select_phase/3, phase_goal/3]).

select_phase(hunt, _, hunt) :- !.
select_phase(guard, State, Phase) :-
    (   (memberchk(sunstone, State.inventory) ; State.turn >= 4)
    ->  Phase = hunt
    ;   Phase = guard
    ).

phase_goal(guard, _, guard_corridor).
phase_goal(hunt, State, Goal) :-
    (   State.room == vault
    ->  Goal = hold
    ;   Goal = hunt(chaser, State.room)
    ).
