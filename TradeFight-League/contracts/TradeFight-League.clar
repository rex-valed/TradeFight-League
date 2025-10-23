;; TradeFight League - Paper Trading Competition Contract
;; A decentralized platform for virtual trading competitions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_LEAGUE_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_JOINED (err u102))
(define-constant ERR_LEAGUE_FULL (err u103))
(define-constant ERR_LEAGUE_ENDED (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_LEAGUE_NOT_STARTED (err u107))
(define-constant ERR_INVALID_PRICE (err u108))

;; Data Variables
(define-data-var league-nonce uint u0)

;; Data Maps
(define-map leagues
  uint
  {
    creator: principal,
    name: (string-ascii 50),
    start-block: uint,
    end-block: uint,
    starting-balance: uint,
    max-participants: uint,
    participant-count: uint,
    is-active: bool
  }
)

(define-map participants
  {league-id: uint, user: principal}
  {
    balance: uint,
    portfolio-value: uint,
    trades-count: uint,
    joined-block: uint
  }
)

(define-map positions
  {league-id: uint, user: principal, symbol: (string-ascii 10)}
  {
    quantity: uint,
    avg-price: uint,
    total-invested: uint
  }
)

(define-map trade-history
  {league-id: uint, user: principal, trade-id: uint}
  {
    symbol: (string-ascii 10),
    trade-type: (string-ascii 4),
    quantity: uint,
    price: uint,
    block-height: uint,
    total-value: uint
  }
)

(define-map user-trade-count
  {league-id: uint, user: principal}
  uint
)

;; Read-only functions
(define-read-only (get-league (league-id uint))
  (map-get? leagues league-id)
)

(define-read-only (get-participant (league-id uint) (user principal))
  (map-get? participants {league-id: league-id, user: user})
)

(define-read-only (get-position (league-id uint) (user principal) (symbol (string-ascii 10)))
  (map-get? positions {league-id: league-id, user: user, symbol: symbol})
)

(define-read-only (get-trade (league-id uint) (user principal) (trade-id uint))
  (map-get? trade-history {league-id: league-id, user: user, trade-id: trade-id})
)

(define-read-only (get-user-trade-count (league-id uint) (user principal))
  (default-to u0 (map-get? user-trade-count {league-id: league-id, user: user}))
)

(define-read-only (calculate-portfolio-value (league-id uint) (user principal) (current-prices (list 10 {symbol: (string-ascii 10), price: uint})))
  (let
    (
      (participant-data (unwrap! (get-participant league-id user) (err u0)))
      (cash-balance (get balance participant-data))
      (holdings-value (fold calculate-position-value current-prices {league-id: league-id, user: user, total: u0}))
    )
    (ok (+ cash-balance (get total holdings-value)))
  )
)

(define-private (calculate-position-value (price-data {symbol: (string-ascii 10), price: uint}) (acc {league-id: uint, user: principal, total: uint}))
  (let
    (
      (position (get-position (get league-id acc) (get user acc) (get symbol price-data)))
    )
    (match position
      pos {league-id: (get league-id acc), user: (get user acc), total: (+ (get total acc) (* (get quantity pos) (get price price-data)))}
      acc
    )
  )
)

(define-read-only (is-league-active (league-id uint))
  (match (get-league league-id)
    league (and 
             (get is-active league)
             (>= stacks-block-height (get start-block league))
             (<= stacks-block-height (get end-block league)))
    false
  )
)

;; Public functions
(define-public (create-league (name (string-ascii 50)) (start-block uint) (end-block uint) (starting-balance uint) (max-participants uint))
  (let
    (
      (new-league-id (+ (var-get league-nonce) u1))
    )
    (asserts! (> end-block start-block) ERR_INVALID_AMOUNT)
    (asserts! (> starting-balance u0) ERR_INVALID_AMOUNT)
    (asserts! (> max-participants u0) ERR_INVALID_AMOUNT)
    
    (map-set leagues new-league-id {
      creator: tx-sender,
      name: name,
      start-block: start-block,
      end-block: end-block,
      starting-balance: starting-balance,
      max-participants: max-participants,
      participant-count: u0,
      is-active: true
    })
    
    (var-set league-nonce new-league-id)
    (ok new-league-id)
  )
)

(define-public (join-league (league-id uint))
  (let
    (
      (league (unwrap! (get-league league-id) ERR_LEAGUE_NOT_FOUND))
      (existing-participant (get-participant league-id tx-sender))
    )
    (asserts! (is-none existing-participant) ERR_ALREADY_JOINED)
    (asserts! (get is-active league) ERR_LEAGUE_ENDED)
    (asserts! (< (get participant-count league) (get max-participants league)) ERR_LEAGUE_FULL)
    (asserts! (< stacks-block-height (get end-block league)) ERR_LEAGUE_ENDED)
    
    (map-set participants 
      {league-id: league-id, user: tx-sender}
      {
        balance: (get starting-balance league),
        portfolio-value: (get starting-balance league),
        trades-count: u0,
        joined-block: stacks-block-height
      }
    )
    
    (map-set leagues league-id 
      (merge league {participant-count: (+ (get participant-count league) u1)})
    )
    
    (ok true)
  )
)

(define-public (execute-buy (league-id uint) (symbol (string-ascii 10)) (quantity uint) (price uint))
  (let
    (
      (league (unwrap! (get-league league-id) ERR_LEAGUE_NOT_FOUND))
      (participant (unwrap! (get-participant league-id tx-sender) ERR_NOT_AUTHORIZED))
      (total-cost (* quantity price))
      (current-position (get-position league-id tx-sender symbol))
      (trade-count (get-user-trade-count league-id tx-sender))
    )
    (asserts! (is-league-active league-id) ERR_LEAGUE_NOT_STARTED)
    (asserts! (> quantity u0) ERR_INVALID_AMOUNT)
    (asserts! (> price u0) ERR_INVALID_PRICE)
    (asserts! (>= (get balance participant) total-cost) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update participant balance
    (map-set participants
      {league-id: league-id, user: tx-sender}
      (merge participant {
        balance: (- (get balance participant) total-cost),
        trades-count: (+ (get trades-count participant) u1)
      })
    )
    
    ;; Update or create position
    (match current-position
      pos (map-set positions
            {league-id: league-id, user: tx-sender, symbol: symbol}
            {
              quantity: (+ (get quantity pos) quantity),
              avg-price: (/ (+ (get total-invested pos) total-cost) (+ (get quantity pos) quantity)),
              total-invested: (+ (get total-invested pos) total-cost)
            })
      (map-set positions
        {league-id: league-id, user: tx-sender, symbol: symbol}
        {
          quantity: quantity,
          avg-price: price,
          total-invested: total-cost
        })
    )
    
    ;; Record trade
    (map-set trade-history
      {league-id: league-id, user: tx-sender, trade-id: trade-count}
      {
        symbol: symbol,
        trade-type: "BUY",
        quantity: quantity,
        price: price,
        block-height: stacks-block-height,
        total-value: total-cost
      }
    )
    
    (map-set user-trade-count {league-id: league-id, user: tx-sender} (+ trade-count u1))
    
    (ok true)
  )
)

(define-public (execute-sell (league-id uint) (symbol (string-ascii 10)) (quantity uint) (price uint))
  (let
    (
      (league (unwrap! (get-league league-id) ERR_LEAGUE_NOT_FOUND))
      (participant (unwrap! (get-participant league-id tx-sender) ERR_NOT_AUTHORIZED))
      (position (unwrap! (get-position league-id tx-sender symbol) ERR_INSUFFICIENT_BALANCE))
      (total-value (* quantity price))
      (trade-count (get-user-trade-count league-id tx-sender))
    )
    (asserts! (is-league-active league-id) ERR_LEAGUE_NOT_STARTED)
    (asserts! (> quantity u0) ERR_INVALID_AMOUNT)
    (asserts! (> price u0) ERR_INVALID_PRICE)
    (asserts! (>= (get quantity position) quantity) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update participant balance
    (map-set participants
      {league-id: league-id, user: tx-sender}
      (merge participant {
        balance: (+ (get balance participant) total-value),
        trades-count: (+ (get trades-count participant) u1)
      })
    )
    
    ;; Update position
    (if (is-eq (get quantity position) quantity)
      (map-delete positions {league-id: league-id, user: tx-sender, symbol: symbol})
      (map-set positions
        {league-id: league-id, user: tx-sender, symbol: symbol}
        (merge position {
          quantity: (- (get quantity position) quantity),
          total-invested: (- (get total-invested position) (* quantity (get avg-price position)))
        })
      )
    )
    
    ;; Record trade
    (map-set trade-history
      {league-id: league-id, user: tx-sender, trade-id: trade-count}
      {
        symbol: symbol,
        trade-type: "SELL",
        quantity: quantity,
        price: price,
        block-height: stacks-block-height,
        total-value: total-value
      }
    )
    
    (map-set user-trade-count {league-id: league-id, user: tx-sender} (+ trade-count u1))
    
    (ok true)
  )
)

(define-public (update-portfolio-value (league-id uint) (new-value uint))
  (let
    (
      (participant (unwrap! (get-participant league-id tx-sender) ERR_NOT_AUTHORIZED))
    )
    (map-set participants
      {league-id: league-id, user: tx-sender}
      (merge participant {portfolio-value: new-value})
    )
    (ok true)
  )
)

(define-public (end-league (league-id uint))
  (let
    (
      (league (unwrap! (get-league league-id) ERR_LEAGUE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get creator league)) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active league) ERR_LEAGUE_ENDED)
    
    (map-set leagues league-id (merge league {is-active: false}))
    (ok true)
  )
)