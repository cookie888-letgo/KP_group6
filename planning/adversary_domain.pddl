(define (domain clockwork-vault)
  (:requirements :strips :typing)
  (:types
    adversary room item - object
    chaser-unit thief-unit - adversary
    enemy-room - room
    regular-room guard-post - enemy-room
    loot-item - item
  )
  (:constants
    chaser - chaser-unit
    thief - thief-unit
    library - regular-room
    passage - guard-post
    vault - room
    key sunstone - item
  )

  (:predicates
    (at ?actor - adversary ?place - room)
    (link ?from ?to - room)
    (player_at ?place - room)
    (item_at ?object - item ?place - room)
    (carrying ?actor - adversary ?object - item)
    (blocked ?place - room)
    (guarded ?place - room)
    (attack_ready)
    (attacked ?actor - adversary)
  )

  ; Each action uses one enemy turn. Moving, taking, dropping, or waiting
  ; clears the team's attack cooldown for the following turn.
  (:action move
    :parameters (?actor - chaser-unit ?from - room ?to - enemy-room)
    :precondition (and (at ?actor ?from) (link ?from ?to))
    :effect (and (not (at ?actor ?from)) (at ?actor ?to)
                 (not (blocked ?from)) (blocked ?to) (attack_ready))
  )

  (:action move-thief
    :parameters (?actor - thief-unit ?from - room ?to - regular-room)
    :precondition (and (at ?actor ?from) (link ?from ?to))
    :effect (and (not (at ?actor ?from)) (at ?actor ?to)
                 (not (guarded vault)) (attack_ready))
  )

  ; Only this action places the thief in passage. The chaser must already
  ; be stationed in library. Both thief schemas execute as move/3.
  (:action move-thief-to-passage
    :parameters (?actor - thief-unit ?from - room ?to - guard-post)
    :precondition (and (at ?actor ?from) (link ?from ?to) (blocked library))
    :effect (and (not (at ?actor ?from)) (at ?actor ?to)
                 (guarded vault) (attack_ready))
  )

  (:action take
    :parameters (?actor - adversary ?object - loot-item ?place - room)
    :precondition (and (at ?actor ?place) (item_at ?object ?place))
    :effect (and (not (item_at ?object ?place)) (carrying ?actor ?object)
                 (attack_ready))
  )

  (:action drop
    :parameters (?actor - adversary ?object - item ?place - room)
    :precondition (and (at ?actor ?place) (carrying ?actor ?object))
    :effect (and (not (carrying ?actor ?object)) (item_at ?object ?place)
                 (attack_ready))
  )

  (:action attack
    :parameters (?actor - adversary ?place - room)
    :precondition (and (at ?actor ?place) (player_at ?place) (attack_ready))
    :effect (and (attacked ?actor) (not (attack_ready)))
  )

  (:action wait
    :parameters (?actor - adversary)
    :precondition (and)
    :effect (attack_ready)
  )
)
