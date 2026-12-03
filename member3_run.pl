:- ensure_loaded(clockwork_vault).
:- use_module(adversary/adversary_manager).

pddl_adversary_tick :- adversary_tick.

start_member3_demo :-
    reset_adversary(callback(user:demo_plan)),
    start.

% Load the agreed problem writer before calling this entry point.
start_member3_pddl(Executable, Domain, Writer) :-
    absolute_file_name(Domain, File, [access(read)]),
    reset_adversary(pddl(Executable, File, Writer)),
    start.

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
