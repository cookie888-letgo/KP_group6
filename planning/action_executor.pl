:- module(action_executor, [execute_action/2]).

:- use_module(action_validator, [validate_action/2]).

%! execute_action(+Action, -Result) is det.
%  Apply one checked action through the game API.
%  Result is executed or invalid(Reason).
execute_action(Action, Result) :-
    validate_action(Action, Validity),
    (   Validity == valid
    ->  (   current_predicate(user:api_execute_action/2)
        ->  (   transaction(user:api_execute_action(Action, ok))
            ->  Result = executed
            ;   Result = invalid(world_rejected(Action))
            )
        ;   Result = invalid(game_api_unavailable)
        )
    ;   Result = Validity
    ).
