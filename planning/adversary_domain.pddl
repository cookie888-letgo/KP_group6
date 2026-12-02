(define (domain clockwork-vault)
  (:requirements :strips :typing)
  (:types adversary room item)

  (:predicates
    (at ?actor - adversary ?place - room)
    (link ?from ?to - room)
    (player_at ?place - room)
    (item_at ?object - item ?place - room)
    (carrying ?actor - adversary ?object - item)
    (attacked ?actor - adversary)
  )

  (:action move
    :parameters (?actor - adversary ?from ?to - room)
    :precondition (and (at ?actor ?from) (link ?from ?to))
    :effect (and (not (at ?actor ?from)) (at ?actor ?to))
  )

  (:action take
    :parameters (?actor - adversary ?object - item ?place - room)
    :precondition (and (at ?actor ?place) (item_at ?object ?place))
    :effect (and (not (item_at ?object ?place)) (carrying ?actor ?object))
  )

  (:action drop
    :parameters (?actor - adversary ?object - item ?place - room)
    :precondition (and (at ?actor ?place) (carrying ?actor ?object))
    :effect (and (not (carrying ?actor ?object)) (item_at ?object ?place))
  )

  (:action attack
    :parameters (?actor - adversary ?place - room)
    :precondition (and (at ?actor ?place) (player_at ?place))
    :effect (attacked ?actor)
  )
)
