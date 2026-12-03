:- module(planning, [
    planning_files/2,
    write_problem/3,
    solve_plan/4,
    validate_action/2,
    execute_action/2,
    advance_plan/4
]).

:- reexport(planner_runner, [solve_plan/4]).
:- reexport(pddl_problem, [write_problem/3]).
:- reexport(action_validator, [validate_action/2]).
:- reexport(action_executor, [execute_action/2]).
:- reexport(fallback, [advance_plan/4]).

%! planning_files(-Domain, -OpeningProblem) is det.
%  Resolve paths relative to this source file.
planning_files(Domain, OpeningProblem) :-
    module_property(planning, file(Source)),
    file_directory_name(Source, Directory),
    directory_file_path(Directory, 'adversary_domain.pddl', Domain),
    directory_file_path(Directory, 'adversary_problem.pddl', OpeningProblem).
