:- module(state_converter, [adversary_snapshot/1]).

% Keep the world snapshot independent of the PDDL vocabulary.
adversary_snapshot(State) :-
    user:kb_snapshot(kb(Turn, Room, Inventory, _, _, Status, Items, Enemies, _)),
    user:kb_enemy_actions_left(Budget),
    user:kb_attack_ready(Ready),
    user:kb_attack_cooldown_mode(Cooldown),
    findall(R, user:kb_room(R), Rooms),
    findall(From-To, user:kb_connection(From, _, To), Links),
    findall(Enemy-Item, user:kb_carried(Enemy, Item), Carried),
    State = state{turn:Turn, room:Room, inventory:Inventory, status:Status,
                  items:Items, enemies:Enemies, budget:Budget, attack_ready:Ready,
                  cooldown:Cooldown, rooms:Rooms, links:Links, carried:Carried}.
