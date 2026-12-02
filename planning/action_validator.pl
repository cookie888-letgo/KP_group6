:- module(action_validator, [validate_action/2, action_actor/2]).

%! validate_action(+Action, -Result) is det.
%  Check the plan's action vocabulary and the current game state.
%  Result is valid or invalid(Reason).
validate_action(Action, Result) :-
    (   \+ ground(Action)
    ->  Result = invalid(non_ground_action)
    ;   \+ action_actor(Action, _)
    ->  Result = invalid(unsupported_action(Action))
    ;   \+ current_predicate(user:api_validate_action/2)
    ->  Result = invalid(game_api_unavailable)
    ;   \+ user:kb_status(running)
    ->  Result = invalid(game_not_running)
    ;   action_item(Action, Item), \+ known_item(Item)
    ->  Result = invalid(unknown_item(Item))
    ;   user:api_validate_action(Action, ok)
    ->  Result = valid
    ;   Result = invalid(world_rejected(Action))
    ).

%! action_actor(+Action, -Actor) is semidet.
action_actor(Action, Actor) :-
    ground(Action),
    action_signature(Action, Actor),
    Action =.. [_|Arguments],
    maplist(atom, Arguments).

action_signature(move(Actor, _, _), Actor).
action_signature(take(Actor, _, _), Actor).
action_signature(drop(Actor, _, _), Actor).
action_signature(attack(Actor, _), Actor).
action_signature(wait(Actor), Actor).

action_item(take(_, Item, _), Item).
action_item(drop(_, Item, _), Item).

% The low-level API shares at/2 between people and items. The inventory
% catalogue from the snapshot restricts take/drop to real game items.
known_item(Item) :-
    user:kb_snapshot(kb(_, _, _, _, _, _, Items, _, _)),
    memberchk(Item-_, Items).
