;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-already-exists (err u402))
(define-constant err-bet-closed (err u403))
(define-constant err-insufficient-stake (err u404))
(define-constant err-already-placed (err u405))
(define-constant err-not-settled (err u406))
(define-constant err-already-settled (err u407))
(define-constant err-already-claimed (err u408))
(define-constant err-invalid-outcome (err u409))

;; Data Variables
(define-data-var wager-nonce uint u0)

;; Bet Status
(define-constant status-open u1)
(define-constant status-locked u2)
(define-constant status-settled u3)
(define-constant status-cancelled u4)

;; Outcomes
(define-constant outcome-team-a u1)
(define-constant outcome-team-b u2)
(define-constant outcome-draw u3)

;; Data Maps
(define-map sporting-events
    uint
    {
        event-name: (string-ascii 64),
        team-a: (string-ascii 32),
        team-b: (string-ascii 32),
        event-time: uint,
        creator: principal,
        status: uint,
        final-outcome: (optional uint),
        total-staked-a: uint,
        total-staked-b: uint,
        total-staked-draw: uint
    }
)

(define-map user-bets
    { event-id: uint, bettor: principal }
    {
        predicted-outcome: uint,
        stake-amount: uint,
        placed-at: uint,
        claimed: bool
    }
)

(define-map bettor-events
    principal
    (list 50 uint)
)

;; Private Functions
(define-private (is-event-open (event-id uint))
    (match (map-get? sporting-events event-id)
        event (is-eq (get status event) status-open)
        false
    )
)

(define-private (calculate-payout (event-id uint) (bettor principal))
    (let
        (
            (event (unwrap! (map-get? sporting-events event-id) u0))
            (bet (unwrap! (map-get? user-bets { event-id: event-id, bettor: bettor }) u0))
            (winning-outcome (unwrap! (get final-outcome event) u0))
            (user-prediction (get predicted-outcome bet))
            (user-stake (get stake-amount bet))
        )
        (if (is-eq user-prediction winning-outcome)
            (let
                (
                    (total-pool (+ (+ (get total-staked-a event) (get total-staked-b event)) (get total-staked-draw event)))
                    (winning-pool (if (is-eq winning-outcome outcome-team-a)
                                    (get total-staked-a event)
                                    (if (is-eq winning-outcome outcome-team-b)
                                        (get total-staked-b event)
                                        (get total-staked-draw event))))
                )
                (if (> winning-pool u0)
                    (/ (* user-stake total-pool) winning-pool)
                    user-stake
                )
            )
            u0
        )
    )
)

;; Public Functions
(define-public (create-event 
    (event-name (string-ascii 64))
    (team-a (string-ascii 32))
    (team-b (string-ascii 32))
    (event-time uint)
)
    (let
        (
            (event-id (var-get wager-nonce))
        )
        (map-set sporting-events event-id
            {
                event-name: event-name,
                team-a: team-a,
                team-b: team-b,
                event-time: event-time,
                creator: tx-sender,
                status: status-open,
                final-outcome: none,
                total-staked-a: u0,
                total-staked-b: u0,
                total-staked-draw: u0
            }
        )
        
        (var-set wager-nonce (+ event-id u1))
        (ok event-id)
    )
)

(define-public (place-bet (event-id uint) (predicted-outcome uint) (stake-amount uint))
    (let
        (
            (event (unwrap! (map-get? sporting-events event-id) err-not-found))
            (bet-key { event-id: event-id, bettor: tx-sender })
            (user-events (default-to (list) (map-get? bettor-events tx-sender)))
        )
        (asserts! (is-event-open event-id) err-bet-closed)
        (asserts! (is-none (map-get? user-bets bet-key)) err-already-placed)
        (asserts! (> stake-amount u0) err-insufficient-stake)
        (asserts! (or (is-eq predicted-outcome outcome-team-a) 
                     (or (is-eq predicted-outcome outcome-team-b) 
                         (is-eq predicted-outcome outcome-draw))) err-invalid-outcome)
        
        (map-set user-bets bet-key
            {
                predicted-outcome: predicted-outcome,
                stake-amount: stake-amount,
                placed-at: stacks-block-height,
                claimed: false
            }
        )
        
        (map-set sporting-events event-id
            (merge event 
                {
                    total-staked-a: (if (is-eq predicted-outcome outcome-team-a) 
                                       (+ (get total-staked-a event) stake-amount) 
                                       (get total-staked-a event)),
                    total-staked-b: (if (is-eq predicted-outcome outcome-team-b) 
                                       (+ (get total-staked-b event) stake-amount) 
                                       (get total-staked-b event)),
                    total-staked-draw: (if (is-eq predicted-outcome outcome-draw) 
                                          (+ (get total-staked-draw event) stake-amount) 
                                          (get total-staked-draw event))
                }
            )
        )
        
        (map-set bettor-events tx-sender (unwrap-panic (as-max-len? (append user-events event-id) u50)))
        (ok true)
    )
)

(define-public (lock-event (event-id uint))
    (let
        (
            (event (unwrap! (map-get? sporting-events event-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status event) status-open) err-bet-closed)
        
        (map-set sporting-events event-id (merge event { status: status-locked }))
        (ok true)
    )
)

(define-public (settle-event (event-id uint) (final-outcome uint))
    (let
        (
            (event (unwrap! (map-get? sporting-events event-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status event) status-locked) err-not-settled)
        (asserts! (or (is-eq final-outcome outcome-team-a) 
                     (or (is-eq final-outcome outcome-team-b) 
                         (is-eq final-outcome outcome-draw))) err-invalid-outcome)
        
        (map-set sporting-events event-id 
            (merge event { status: status-settled, final-outcome: (some final-outcome) })
        )
        (ok true)
    )
)

(define-public (claim-winnings (event-id uint))
    (let
        (
            (event (unwrap! (map-get? sporting-events event-id) err-not-found))
            (bet-key { event-id: event-id, bettor: tx-sender })
            (bet (unwrap! (map-get? user-bets bet-key) err-not-found))
            (payout (calculate-payout event-id tx-sender))
        )
        (asserts! (is-eq (get status event) status-settled) err-not-settled)
        (asserts! (not (get claimed bet)) err-already-claimed)
        
        (map-set user-bets bet-key (merge bet { claimed: true }))
        (ok payout)
    )
)

;; Read-only Functions
(define-read-only (get-event-info (event-id uint))
    (map-get? sporting-events event-id)
)

(define-read-only (get-user-bet (event-id uint) (bettor principal))
    (map-get? user-bets { event-id: event-id, bettor: bettor })
)

(define-read-only (get-bettor-events (bettor principal))
    (map-get? bettor-events bettor)
)

(define-read-only (calculate-potential-payout (event-id uint) (bettor principal))
    (ok (calculate-payout event-id bettor))
)

(define-read-only (get-event-odds (event-id uint))
    (match (map-get? sporting-events event-id)
        event 
            (ok {
                team-a-pool: (get total-staked-a event),
                team-b-pool: (get total-staked-b event),
                draw-pool: (get total-staked-draw event),
                total-pool: (+ (+ (get total-staked-a event) (get total-staked-b event)) (get total-staked-draw event))
            })
        (err err-not-found)
    )
)
