:- module(cooperation, [cooperative_action/3]).
:- use_module('../planning/action_validator', [action_actor/2]).

cooperative_action(Phase, Action, Actor) :-
    action_actor(Action, Actor),
    (   Phase == guard, Action = move(thief, shrine, passage)
    ->  user:kb_adversary_room(chaser, library)
    ;   true
    ).
