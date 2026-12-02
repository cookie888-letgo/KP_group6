:- module(planner_runner, [solve_plan/4]).

:- use_module(library(filesex), [copy_file/2]).
:- use_module(library(process), [process_create/3, process_wait/2]).
:- use_module(plan_parser, [read_plan_file/2]).

%! solve_plan(+Executable, +Domain, +Problem, -Result) is det.
%  Result is plan(Actions), no_solution, or error(Reason).
%  Executable may be an absolute path or path(pyperplan).
solve_plan(Executable, Domain, Problem, Result) :-
    catch(solve_with_copy(Executable, Domain, Problem, Result),
          error(Reason, _),
          Result = error(Reason)).

solve_with_copy(Executable, Domain, Problem, Result) :-
    % Every request gets its own problem copy and therefore its own .soln.
    setup_call_cleanup(
        tmp_file_stream(binary, TempProblem, TempStream),
        (   close(TempStream),
            copy_file(Problem, TempProblem),
            run_solver(Executable, Domain, TempProblem, Status, Stderr),
            atom_concat(TempProblem, '.soln', Solution),
            solver_result(Status, Stderr, Solution, Result)
        ),
        remove_temp_files(TempProblem)).

run_solver(Executable, Domain, TempProblem, Status, Stderr) :-
    setup_call_cleanup(
        process_create(Executable, [Domain, TempProblem],
                       [stdout(null), stderr(pipe(Errors)), process(Pid)]),
        setup_call_cleanup(true, read_string(Errors, _, Stderr), close(Errors)),
        process_wait(Pid, Status)).

solver_result(exit(0), _, Solution, Result) :-
    !,
    (   exists_file(Solution)
    ->  read_plan_file(Solution, Actions),
        Result = plan(Actions)
    ;   Result = no_solution
    ).
solver_result(Status, Stderr, _, error(solver_failed(Status, Stderr))).

remove_temp_files(TempProblem) :-
    atom_concat(TempProblem, '.soln', Solution),
    setup_call_cleanup(true, delete_if_present(Solution), delete_if_present(TempProblem)).

delete_if_present(Path) :-
    (   exists_file(Path)
    ->  delete_file(Path)
    ;   true
    ).
