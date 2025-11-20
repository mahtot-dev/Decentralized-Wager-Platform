;; Sports Betting Protocol
;; A decentralized peer-to-pool wagering platform for sporting events with automated settlement,
;; dynamic odds calculation, transparent payout distribution, and comprehensive bet tracking

(define-constant contract-administrator tx-sender)

(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-INVALID-PARAMETERS (err u402))
(define-constant ERR-INSUFFICIENT-BALANCE (err u403))
(define-constant ERR-EVENT-NOT-FOUND (err u404))
(define-constant ERR-BETTING-CLOSED (err u405))
(define-constant ERR-BET-NOT-FOUND (err u406))
(define-constant ERR-ALREADY-SETTLED (err u407))
(define-constant ERR-INVALID-ODDS (err u408))
(define-constant ERR-BELOW-MINIMUM (err u409))
(define-constant ERR-EXCEEDS-MAXIMUM (err u410))
(define-constant ERR-WINDOW-EXPIRED (err u411))
(define-constant ERR-INVALID-OUTCOME (err u412))
(define-constant ERR-EMPTY-STRING (err u413))

(define-constant min-stake-amount u100000000)
(define-constant max-stake-amount u100000000000000)
(define-constant min-odds-value u10000)
(define-constant max-odds-value u1000000)
(define-constant odds-precision-factor u10000)
(define-constant max-bets-per-user u1000)
(define-constant max-outcomes-per-event u10)
(define-constant blocks-per-day u144)
(define-constant event-id-multiplier u1000000)

(define-constant status-pending u1)
(define-constant status-won u2)
(define-constant status-lost u3)
(define-constant status-void u4)
(define-constant status-refunded u5)

(define-constant event-open u1)
(define-constant event-closed u2)
(define-constant event-finalized u3)
(define-constant event-cancelled u4)

(define-data-var next-bet-id uint u1)
(define-data-var platform-active bool true)
(define-data-var total-volume uint u0)
(define-data-var total-bet-count uint u0)

(define-map bets uint {
    bet-id: uint,
    user: principal,
    event-id: uint,
    outcome: uint,
    amount: uint,
    odds: uint,
    potential-payout: uint,
    status: uint,
    placed-at: uint,
    settled-at: (optional uint),
    result: (optional uint)
})

(define-map user-bet-history principal (list 1000 uint))

(define-map events uint {
    event-id: uint,
    name: (string-ascii 128),
    category: (string-ascii 64),
    opens-at: uint,
    closes-at: uint,
    status: uint,
    total-staked: uint,
    outcomes: (list 10 (string-ascii 64)),
    winner: (optional uint),
    creator: principal
})

(define-map event-stats uint {
    bet-count: uint,
    volume: uint,
    outcome-volumes: (list 10 uint)
})

(define-map user-stats principal {
    total-bets: uint,
    total-staked: uint,
    wins: uint,
    losses: uint,
    total-winnings: uint
})

(define-map user-limits principal {
    daily-max: uint,
    daily-spent: uint,
    reset-at: uint
})

(define-private (is-administrator)
    (is-eq tx-sender contract-administrator))

(define-private (is-platform-active)
    (var-get platform-active))

(define-private (get-block-height)
    stacks-block-height)

(define-private (calculate-payout (stake uint) (odds uint))
    (/ (* stake odds) odds-precision-factor))

(define-private (is-valid-user (user principal))
    (not (is-eq user contract-administrator)))

(define-private (is-string-valid (text (string-ascii 128)))
    (> (len text) u0))

(define-private (is-category-valid (text (string-ascii 64)))
    (> (len text) u0))

(define-private (is-status-valid (stat uint))
    (and (>= stat status-pending) (<= stat status-refunded)))

(define-private (validate-bet-params (evt-id uint) (outcome-id uint) (stake uint) (odds uint))
    (and
        (is-platform-active)
        (>= stake min-stake-amount)
        (<= stake max-stake-amount)
        (>= odds min-odds-value)
        (<= odds max-odds-value)
        (> outcome-id u0)
        (is-some (map-get? events evt-id))
    ))

(define-private (check-daily-limit (user principal) (stake uint))
    (let (
        (limits (default-to 
            {daily-max: u10000000000000, daily-spent: u0, reset-at: u0} 
            (map-get? user-limits user)))
        (current-block (get-block-height))
        (needs-reset (> (- current-block (get reset-at limits)) blocks-per-day))
    )
    (let (
        (adjusted-limits (if needs-reset
            (merge limits {daily-spent: u0, reset-at: current-block})
            limits))
        (new-spent (+ (get daily-spent adjusted-limits) stake))
    )
    (and
        (<= new-spent (get daily-max adjusted-limits))
        (begin
            (map-set user-limits user (merge adjusted-limits {daily-spent: new-spent}))
            true
        )
    ))))

(define-private (is-event-accepting-bets (evt-id uint))
    (match (map-get? events evt-id)
        evt (and
            (is-eq (get status evt) event-open)
            (> (get opens-at evt) (get-block-height))
        )
        false
    ))

(define-private (is-outcome-valid (evt-id uint) (outcome-id uint))
    (match (map-get? events evt-id)
        evt (let (
            (outcome-list (get outcomes evt))
            (outcome-count (len outcome-list))
        )
        (and (> outcome-id u0) (<= outcome-id outcome-count)))
        false
    ))

(define-public (place-bet (evt-id uint) (outcome-id uint) (stake uint) (odds uint))
    (let (
        (bet-id (var-get next-bet-id))
        (user tx-sender)
        (current-block (get-block-height))
        (payout (calculate-payout stake odds))
    )
    (asserts! (is-valid-user user) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-bet-params evt-id outcome-id stake odds) ERR-INVALID-PARAMETERS)
    (asserts! (is-event-accepting-bets evt-id) ERR-BETTING-CLOSED)
    (asserts! (is-outcome-valid evt-id outcome-id) ERR-INVALID-OUTCOME)
    (asserts! (check-daily-limit user stake) ERR-EXCEEDS-MAXIMUM)
    
    (map-set bets bet-id {
        bet-id: bet-id,
        user: user,
        event-id: evt-id,
        outcome: outcome-id,
        amount: stake,
        odds: odds,
        potential-payout: payout,
        status: status-pending,
        placed-at: current-block,
        settled-at: none,
        result: none
    })
    
    (let (
        (history (default-to (list) (map-get? user-bet-history user)))
        (updated-history (unwrap! (as-max-len? (append history bet-id) u1000) ERR-INVALID-PARAMETERS))
    )
    (map-set user-bet-history user updated-history))
    
    (update-user-stats user stake)
    (update-event-stats evt-id outcome-id stake)
    
    (var-set next-bet-id (+ bet-id u1))
    (var-set total-volume (+ (var-get total-volume) stake))
    (var-set total-bet-count (+ (var-get total-bet-count) u1))
    
    (ok bet-id)
    ))

(define-public (cancel-bet (bet-id uint))
    (let (
        (bet (unwrap! (map-get? bets bet-id) ERR-BET-NOT-FOUND))
        (user tx-sender)
    )
    (asserts! (is-eq (get user bet) user) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status bet) status-pending) ERR-ALREADY-SETTLED)
    
    (let (
        (evt (unwrap! (map-get? events (get event-id bet)) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (> (get opens-at evt) (get-block-height)) ERR-WINDOW-EXPIRED)
    
    (map-set bets bet-id (merge bet {
        status: status-void,
        settled-at: (some (get-block-height))
    }))
    
    (ok true)
    )))

(define-read-only (get-bet (bet-id uint))
    (map-get? bets bet-id))

(define-read-only (get-user-bets (user principal))
    (let (
        (bet-ids (default-to (list) (map-get? user-bet-history user)))
    )
    (map get-bet bet-ids)))

(define-read-only (get-expected-payout (bet-id uint))
    (match (map-get? bets bet-id)
        bet (let (
            (stake (get amount bet))
            (odds (get odds bet))
            (bet-status (get status bet))
        )
        (if (is-eq bet-status status-won)
            (some (calculate-payout stake odds))
            (if (is-eq bet-status status-refunded)
                (some stake)
                (some u0)
            )
        ))
        none
    ))

(define-public (create-event (event-name (string-ascii 128)) (sport-category (string-ascii 64)) 
                           (start-block uint) (end-block uint) (outcome-list (list 10 (string-ascii 64))))
    (let (
        (evt-id (+ (var-get next-bet-id) event-id-multiplier))
        (current-block (get-block-height))
        (validated-name event-name)
        (validated-category sport-category)
    )
    (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-string-valid validated-name) ERR-EMPTY-STRING)
    (asserts! (is-category-valid validated-category) ERR-EMPTY-STRING)
    (asserts! (> start-block current-block) ERR-INVALID-PARAMETERS)
    (asserts! (> end-block start-block) ERR-INVALID-PARAMETERS)
    (asserts! (> (len outcome-list) u1) ERR-INVALID-PARAMETERS)
    
    (map-set events evt-id {
        event-id: evt-id,
        name: validated-name,
        category: validated-category,
        opens-at: start-block,
        closes-at: end-block,
        status: event-open,
        total-staked: u0,
        outcomes: outcome-list,
        winner: none,
        creator: tx-sender
    })
    
    (map-set event-stats evt-id {
        bet-count: u0,
        volume: u0,
        outcome-volumes: (list u0 u0 u0 u0 u0 u0 u0 u0 u0 u0)
    })
    
    (ok evt-id)
    ))

(define-public (close-event-betting (evt-id uint))
    (let (
        (evt (unwrap! (map-get? events evt-id) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status evt) event-open) ERR-BETTING-CLOSED)
    
    (map-set events evt-id (merge evt {status: event-closed}))
    (ok true)
    ))

(define-public (set-event-winner (evt-id uint) (winning-outcome uint))
    (let (
        (evt (unwrap! (map-get? events evt-id) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status evt) event-closed) ERR-EVENT-NOT-FOUND)
    (asserts! (is-outcome-valid evt-id winning-outcome) ERR-INVALID-OUTCOME)
    
    (map-set events evt-id (merge evt {
        status: event-finalized,
        winner: (some winning-outcome)
    }))
    
    (ok true)
    ))

(define-private (update-user-stats (user principal) (stake uint))
    (let (
        (stats (default-to 
            {total-bets: u0, total-staked: u0, wins: u0, losses: u0, total-winnings: u0}
            (map-get? user-stats user)))
        (updated (merge stats {
            total-bets: (+ (get total-bets stats) u1),
            total-staked: (+ (get total-staked stats) stake)
        }))
    )
    (map-set user-stats user updated)
    ))

(define-private (update-event-stats (evt-id uint) (outcome-id uint) (stake uint))
    (let (
        (stats (default-to 
            {bet-count: u0, volume: u0, outcome-volumes: (list u0 u0 u0 u0 u0 u0 u0 u0 u0 u0)}
            (map-get? event-stats evt-id)))
        (updated (merge stats {
            bet-count: (+ (get bet-count stats) u1),
            volume: (+ (get volume stats) stake)
        }))
    )
    (map-set event-stats evt-id updated)
    ))

(define-read-only (get-event (evt-id uint))
    (map-get? events evt-id))

(define-read-only (get-event-stats (evt-id uint))
    (map-get? event-stats evt-id))

(define-read-only (get-user-stats (user principal))
    (map-get? user-stats user))

(define-read-only (get-platform-stats)
    {
        total-volume: (var-get total-volume),
        total-bets: (var-get total-bet-count),
        active: (var-get platform-active)
    })

(define-read-only (list-active-events)
    (ok "Query active events via event manager contract"))

(define-public (toggle-platform (active bool))
    (begin
        (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-active active)
        (ok active)
    ))

(define-public (settle-bet (bet-id uint) (new-status uint) (outcome (optional uint)))
    (let (
        (bet (unwrap! (map-get? bets bet-id) ERR-BET-NOT-FOUND))
        (validated-id bet-id)
        (validated-user (get user bet))
        (validated-payout (get potential-payout bet))
    )
    (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-status-valid new-status) ERR-INVALID-PARAMETERS)
    (asserts! (> validated-id u0) ERR-BET-NOT-FOUND)
    
    (map-set bets validated-id (merge bet {
        status: new-status,
        settled-at: (some (get-block-height)),
        result: outcome
    }))
    
    (if (is-eq new-status status-won)
        (record-win validated-user validated-payout)
        (if (is-eq new-status status-lost)
            (record-loss validated-user)
            true
        )
    )
    
    (ok true)
    ))

(define-private (record-win (user principal) (payout uint))
    (let (
        (stats (default-to 
            {total-bets: u0, total-staked: u0, wins: u0, losses: u0, total-winnings: u0}
            (map-get? user-stats user)))
        (updated (merge stats {
            wins: (+ (get wins stats) u1),
            total-winnings: (+ (get total-winnings stats) payout)
        }))
    )
    (map-set user-stats user updated)
    ))

(define-private (record-loss (user principal))
    (let (
        (stats (default-to 
            {total-bets: u0, total-staked: u0, wins: u0, losses: u0, total-winnings: u0}
            (map-get? user-stats user)))
        (updated (merge stats {
            losses: (+ (get losses stats) u1)
        }))
    )
    (map-set user-stats user updated)
    ))

(define-public (void-bet (bet-id uint))
    (let (
        (bet (unwrap! (map-get? bets bet-id) ERR-BET-NOT-FOUND))
    )
    (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status bet) status-pending) ERR-ALREADY-SETTLED)
    
    (map-set bets bet-id (merge bet {
        status: status-void,
        settled-at: (some (get-block-height))
    }))
    
    (ok true)
    ))

(define-public (batch-settle (settlements (list 100 {bet-id: uint, status: uint, result: (optional uint)})))
    (begin
        (asserts! (is-administrator) ERR-UNAUTHORIZED-ACCESS)
        (ok (map process-settlement settlements))
    ))

(define-private (process-settlement (settlement {bet-id: uint, status: uint, result: (optional uint)}))
    (settle-bet (get bet-id settlement) (get status settlement) (get result settlement)))

(begin
    (var-set next-bet-id u1)
    (var-set platform-active true)
    (var-set total-volume u0)
    (var-set total-bet-count u0)
)