:- module(planning_demo, [run_demo/1]).

:- user:ensure_loaded('../clockwork_vault.pl').
:- use_module(planning).
:- use_module(action_validator, [action_actor/2]).

%! run_demo(+Executable) is det.
%  Play the fixed winning route, with at most one planned action per turn.
run_demo(Executable) :-
    user:init_kb(20261202),
    planning_files(Domain, Opening),
    solve_plan(Executable, Domain, Opening, Plan),
    player_step(go(north)),
    play_step(Plan, Tail),
    player_step(take(key)),
    play_step(plan(Tail), []),
    writeln(goal_reached(guard_corridor)),
    player_step(go(east)),
    play_step(plan([wait(chaser)]), []),
    player_step(take(sunstone)),
    writeln(goal_changed(hunt)),
    play_step(plan([wait(chaser)]), []),
    player_step(go(west)),
    solve_live(Executable, Domain, hunt(chaser, library), Hunt),
    play_step(Hunt, []),
    writeln(goal_reached(attacked(chaser))),
    player_step(go(south)),
    user:kb_status(won),
    user:show_ending(won).

player_step(Command) :-
    user:kb_turn(Before),
    format('~n> ~w~n', [Command]),
    user:execute_command(Command),
    user:kb_turn(After),
    After =:= Before + 1,
    user:check_outcome.

play_step(Plan, Remaining) :-
    (   Plan = plan([Action|_]),
        action_actor(Action, Actor),
        advance_plan(Actor, Plan, Remaining, executed(Action))
    ->  format('  [PDDL] ~w~n', [Action]),
        user:check_outcome
    ;   throw(error(demo_stopped(Plan), _))
    ).

solve_live(Executable, Domain, Goal, Plan) :-
    game_state(State),
    setup_call_cleanup(
        tmp_file_stream(utf8, Problem, Stream),
        (   close(Stream),
            write_problem(State, Goal, Problem),
            solve_plan(Executable, Domain, Problem, Plan)
        ),
        delete_file(Problem)).

% The standalone demo supplies the same fields as member three's converter.
game_state(State) :-
    user:kb_snapshot(kb(_, Room, _, _, _, _, Items, Enemies, _)),
    findall(R, user:kb_room(R), Rooms),
    findall(From-To, user:kb_connection(From, _, To), Links),
    findall(Actor-Item, user:kb_carried(Actor, Item), Carried),
    user:kb_attack_ready(Ready),
    State = state{room:Room, rooms:Rooms, links:Links, items:Items,
                  enemies:Enemies, carried:Carried, attack_ready:Ready}.
