:- ensure_loaded(member3_run).

start :-
    planning_files(Domain, _),
    run_member3_pddl(path(pyperplan), Domain, planning:write_problem, start_builtin).

start_random :-
    planning_files(Domain, _),
    run_member3_pddl(path(pyperplan), Domain, planning:write_problem, start_builtin_random).
