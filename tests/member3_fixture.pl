:- ensure_loaded('../member3_run.pl').

demo_plan(State, guard_corridor, plan(Actions)) :-
    (   memberchk(chaser-library-_, State.enemies)
    ->  (memberchk(thief-passage-_, State.enemies) -> Actions = []
        ; Actions = [move(thief, shrine, passage)])
    ;   Actions = [move(chaser, cellar, library), move(thief, shrine, passage)]
    ).
demo_plan(State, hunt(Actor, Room), Result) :-
    (   State.attack_ready == true, memberchk(Actor-Room-_, State.enemies)
    ->  Result = plan([attack(Actor, Room)])
    ;   Result = no_solution
    ).
