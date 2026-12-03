:- module(dynamic_planner, [request_plan/4]).
:- use_module('../planning/planning', [solve_plan/4]).

% Callback names should be module-qualified by the caller.
request_plan(Backend, State, Goal, Result) :-
    catch(
        (   once(backend_plan(Backend, State, Goal, Answer)),
            valid_result(Answer)
        ->  Result = Answer
        ;   Result = error(invalid_backend_result)
        ),
        Error,
        Result = error(Error)).

valid_result(Result) :-
    ground(Result),
    (Result = plan(Actions), is_list(Actions) ; Result == no_solution ; Result = error(_)).

backend_plan(callback(Planner), State, Goal, Result) :-
    call(Planner, State, Goal, Result).
backend_plan(pddl(Executable, Domain, Writer), State, Goal, Result) :-
    setup_call_cleanup(
        tmp_file_stream(text, Problem, Stream),
        (   close(Stream),
            call(Writer, State, Goal, Problem),
            solve_plan(Executable, Domain, Problem, Result)
        ),
        delete_file(Problem)).
