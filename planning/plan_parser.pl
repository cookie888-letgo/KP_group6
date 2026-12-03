:- module(plan_parser, [read_plan_file/2]).

:- use_module(library(pcre), [re_matchsub/4]).
:- use_module(library(readutil), [read_line_to_string/2]).

%! read_plan_file(+Path, -Actions) is det.
%  An empty solution file is a valid zero-action plan.
read_plan_file(Path, Actions) :-
    setup_call_cleanup(
        open(Path, read, Stream, [encoding(utf8)]),
        read_actions(Stream, 1, Actions),
        close(Stream)).

read_actions(Stream, LineNumber, Actions) :-
    read_line_to_string(Stream, Line),
    (   Line == end_of_file
    ->  Actions = []
    ;   normalize_space(string(Trimmed), Line),
        (   (Trimmed == "" ; sub_string(Trimmed, 0, 1, _, ";"))
        ->  Actions = Rest
        ;   parse_action(Trimmed, LineNumber, Action),
            Actions = [Action|Rest]
        ),
        NextLine is LineNumber + 1,
        read_actions(Stream, NextLine, Rest)
    ).

parse_action(Line, LineNumber, Action) :-
    string_lower(Line, Lower),
    Pattern = "^(?:[0-9]+: *)?\\(([a-z][a-z0-9_-]*(?: [a-z][a-z0-9_-]*)*)\\)(?: *\\[[0-9]+\\])?$",
    (   re_matchsub(Pattern, Lower, Match, [])
    ->  get_dict(1, Match, Body),
        split_string(Body, " ", "", Tokens),
        maplist(atom_string, [Name|Arguments], Tokens),
        game_action_name(Name, GameName),
        Action =.. [GameName|Arguments]
    ;   throw(error(invalid_plan_line(LineNumber, Line), _))
    ).

% The two thief move schemas enforce different PDDL preconditions. The
% executor and its callers still receive the same move/3 game action.
game_action_name('move-thief', move) :- !.
game_action_name('move-thief-to-passage', move) :- !.
game_action_name(Name, Name).
