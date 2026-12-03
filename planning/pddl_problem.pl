:- module(pddl_problem, [write_problem/3]).

:- use_module(library(lists), [subtract/3]).

%! write_problem(+State, +Goal, +Path) is semidet.
%  Render the member-three snapshot with one of the two phase goals.
write_problem(State, Goal, Path) :-
    goal_facts(Goal, State, Goals),
    setup_call_cleanup(
        open(Path, write, Stream, [encoding(utf8)]),
        write_problem_stream(Stream, State, Goals),
        close(Stream)).

goal_facts(guard_corridor, _, [blocked(library), guarded(vault)]).
goal_facts(hunt(Actor, Room), State, [attacked(Actor)]) :-
    memberchk(Actor-_-_, State.enemies),
    Room == State.room,
    Room \== vault.

write_problem_stream(Stream, State, Goals) :-
    subtract(State.rooms, [library, passage, vault], RegularRooms),
    findall(Item, member(Item-_, State.items), Items),
    subtract(Items, [key, sunstone], Loot),
    format(Stream, '(define (problem clockwork-vault-live)~n', []),
    format(Stream, '  (:domain clockwork-vault)~n  (:objects~n', []),
    write_objects(Stream, RegularRooms, 'regular-room'),
    write_objects(Stream, Loot, 'loot-item'),
    format(Stream, '  )~n  (:init~n', []),
    forall(initial_fact(State, Fact),
           (format(Stream, '    ', []), write_fact(Stream, Fact), nl(Stream))),
    format(Stream, '  )~n  (:goal (and', []),
    forall(member(Goal, Goals), (put_char(Stream, ' '), write_fact(Stream, Goal))),
    format(Stream, '))~n)~n', []).

write_objects(_, [], _) :- !.
write_objects(Stream, Objects, Type) :-
    atomic_list_concat(Objects, ' ', Names),
    format(Stream, '    ~a - ~a~n', [Names, Type]).

initial_fact(State, at(Actor, Room)) :- member(Actor-Room-_, State.enemies).
initial_fact(State, player_at(Room)) :- Room = State.room.
initial_fact(State, item_at(Item, Room)) :-
    member(Item-Room, State.items), memberchk(Room, State.rooms).
initial_fact(State, carrying(Actor, Item)) :- member(Actor-Item, State.carried).
initial_fact(State, link(From, To)) :- member(From-To, State.links).
initial_fact(State, blocked(Room)) :- member(chaser-Room-_, State.enemies).
initial_fact(State, guarded(vault)) :- memberchk(thief-passage-_, State.enemies).
initial_fact(State, attack_ready) :- State.attack_ready == true.

write_fact(Stream, Fact) :-
    Fact =.. Tokens,
    atomic_list_concat(Tokens, ' ', Text),
    format(Stream, '(~a)', [Text]).
