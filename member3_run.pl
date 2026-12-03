:- ensure_loaded('game/main.pl').
:- use_module(adversary/adversary_manager).
:- use_module(planning/planning, [planning_files/2, solve_plan/4]).

start_member3_pddl(Executable, Domain, Writer) :-
    run_member3_pddl(Executable, Domain, Writer, start_builtin).

run_member3_pddl(Executable, Domain, Writer, Game) :-
    (   absolute_file_name(Executable, Solver,
                           [access(execute), file_type(executable), file_errors(fail)])
    ->  true
    ;   format(user_error, 'Pyperplan executable not found. Install pyperplan==2.1 and add it to PATH.~n', []),
        fail
    ),
    absolute_file_name(Domain, DomainFile, [access(read)]),
    planning_files(_, Opening),
    solve_plan(Solver, DomainFile, Opening, Result),
    (   Result = plan(Actions), Actions = [_|_]
    ->  reset_adversary(pddl(Solver, DomainFile, Writer), Actions),
        setup_call_cleanup(
            assertz((pddl_adversary_tick :- adversary_tick), Hook),
            call(Game),
            (erase(Hook), abolish(pddl_adversary_tick/0)))
    ;   format(user_error, 'Could not solve the opening PDDL problem: ~w~n', [Result]),
        fail
    ).
