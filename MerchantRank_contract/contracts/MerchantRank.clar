;; title: MerchantRank
;; version: 1.0.0
;; summary: Commerce reputation oracle tracking merchant transaction history
;; description: A decentralized reputation system for merchants that tracks transaction history,
;;              dispute resolution, customer satisfaction with escrow-based score locking.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-escrow (err u105))
(define-constant err-dispute-not-found (err u106))
(define-constant err-dispute-already-resolved (err u107))
(define-constant err-invalid-rating (err u108))
(define-constant err-transaction-not-found (err u109))
(define-constant err-score-locked (err u110))

;; Minimum escrow required to lock reputation score (1000 STX)
(define-constant min-escrow-amount u1000000000)

;; data vars
(define-data-var next-transaction-id uint u1)
(define-data-var next-dispute-id uint u1)

;; data maps

;; Merchant reputation data
(define-map merchants
  principal
  {
    total-transactions: uint,
    successful-transactions: uint,
    disputed-transactions: uint,
    total-rating-sum: uint,
    rating-count: uint,
    escrow-locked: uint,
    score-locked: bool,
    registered-at: uint
  }
)

;; Transaction records
(define-map transactions
  uint
  {
    merchant: principal,
    customer: principal,
    amount: uint,
    timestamp: uint,
    completed: bool,
    disputed: bool,
    rating: (optional uint)
  }
)

;; Dispute records
(define-map disputes
  uint
  {
    transaction-id: uint,
    merchant: principal,
    customer: principal,
    reason: (string-ascii 256),
    filed-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 256)),
    resolved-at: (optional uint),
    resolved-by: (optional principal),
    merchant-favored: (optional bool)
  }
)

;; Escrow balances for score locking
(define-map escrow-balances
  principal
  uint
)

;; Customer transaction mapping
(define-map customer-transactions
  { customer: principal, transaction-id: uint }
  bool
)

;; private functions

(define-private (calculate-reputation-score (merchant-data {
    total-transactions: uint,
    successful-transactions: uint,
    disputed-transactions: uint,
    total-rating-sum: uint,
    rating-count: uint,
    escrow-locked: uint,
    score-locked: bool,
    registered-at: uint
  }))
  (let
    (
      (success-rate (if (> (get total-transactions merchant-data) u0)
                       (/ (* (get successful-transactions merchant-data) u100) (get total-transactions merchant-data))
                       u0))
      (dispute-rate (if (> (get total-transactions merchant-data) u0)
                       (/ (* (get disputed-transactions merchant-data) u100) (get total-transactions merchant-data))
                       u0))
      (avg-rating (if (> (get rating-count merchant-data) u0)
                     (/ (get total-rating-sum merchant-data) (get rating-count merchant-data))
                     u0))
      (escrow-bonus (if (get score-locked merchant-data) u10 u0))
    )
    ;; Score formula: (success-rate * 0.4) + ((100 - dispute-rate) * 0.3) + (avg-rating * 20 * 0.3) + escrow-bonus
    (+ (+ (/ (* success-rate u40) u100)
          (/ (* (- u100 dispute-rate) u30) u100))
       (+ (/ (* avg-rating u20 u30) u100)
          escrow-bonus))
  )
)

;; public functions

;; Register a new merchant
(define-public (register-merchant)
  (let
    (
      (merchant tx-sender)
      (existing-merchant (map-get? merchants merchant))
    )
    (asserts! (is-none existing-merchant) err-already-exists)
    (ok (map-set merchants merchant {
      total-transactions: u0,
      successful-transactions: u0,
      disputed-transactions: u0,
      total-rating-sum: u0,
      rating-count: u0,
      escrow-locked: u0,
      score-locked: false,
      registered-at: stacks-block-height
    }))
  )
)

;; Record a new transaction
(define-public (create-transaction (merchant principal) (amount uint))
  (let
    (
      (transaction-id (var-get next-transaction-id))
      (customer tx-sender)
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)

    ;; Create transaction record
    (map-set transactions transaction-id {
      merchant: merchant,
      customer: customer,
      amount: amount,
      timestamp: stacks-block-height,
      completed: false,
      disputed: false,
      rating: none
    })

    ;; Update customer transaction mapping
    (map-set customer-transactions { customer: customer, transaction-id: transaction-id } true)

    ;; Increment merchant total transactions
    (map-set merchants merchant
      (merge merchant-data { total-transactions: (+ (get total-transactions merchant-data) u1) }))

    ;; Increment transaction ID
    (var-set next-transaction-id (+ transaction-id u1))

    (ok transaction-id)
  )
)

;; Complete a transaction successfully
(define-public (complete-transaction (transaction-id uint))
  (let
    (
      (transaction (unwrap! (map-get? transactions transaction-id) err-transaction-not-found))
      (merchant (get merchant transaction))
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
    )
    (asserts! (is-eq tx-sender (get customer transaction)) err-unauthorized)
    (asserts! (not (get completed transaction)) err-already-exists)
    (asserts! (not (get disputed transaction)) err-dispute-already-resolved)

    ;; Mark transaction as completed
    (map-set transactions transaction-id (merge transaction { completed: true }))

    ;; Update merchant successful transactions
    (map-set merchants merchant
      (merge merchant-data { successful-transactions: (+ (get successful-transactions merchant-data) u1) }))

    (ok true)
  )
)

;; Rate a completed transaction (1-5 stars)
(define-public (rate-transaction (transaction-id uint) (rating uint))
  (let
    (
      (transaction (unwrap! (map-get? transactions transaction-id) err-transaction-not-found))
      (merchant (get merchant transaction))
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
    )
    (asserts! (is-eq tx-sender (get customer transaction)) err-unauthorized)
    (asserts! (get completed transaction) err-unauthorized)
    (asserts! (is-none (get rating transaction)) err-already-exists)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)

    ;; Update transaction with rating
    (map-set transactions transaction-id (merge transaction { rating: (some rating) }))

    ;; Update merchant rating statistics
    (map-set merchants merchant (merge merchant-data {
      total-rating-sum: (+ (get total-rating-sum merchant-data) rating),
      rating-count: (+ (get rating-count merchant-data) u1)
    }))

    (ok true)
  )
)

;; File a dispute for a transaction
(define-public (file-dispute (transaction-id uint) (reason (string-ascii 256)))
  (let
    (
      (transaction (unwrap! (map-get? transactions transaction-id) err-transaction-not-found))
      (dispute-id (var-get next-dispute-id))
      (merchant (get merchant transaction))
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
    )
    (asserts! (is-eq tx-sender (get customer transaction)) err-unauthorized)
    (asserts! (not (get disputed transaction)) err-already-exists)
    (asserts! (not (get completed transaction)) err-already-exists)

    ;; Create dispute record
    (map-set disputes dispute-id {
      transaction-id: transaction-id,
      merchant: merchant,
      customer: tx-sender,
      reason: reason,
      filed-at: stacks-block-height,
      resolved: false,
      resolution: none,
      resolved-at: none,
      resolved-by: none,
      merchant-favored: none
    })

    ;; Mark transaction as disputed
    (map-set transactions transaction-id (merge transaction { disputed: true }))

    ;; Update merchant disputed transactions
    (map-set merchants merchant
      (merge merchant-data { disputed-transactions: (+ (get disputed-transactions merchant-data) u1) }))

    ;; Increment dispute ID
    (var-set next-dispute-id (+ dispute-id u1))

    (ok dispute-id)
  )
)

;; Resolve a dispute (contract owner only)
(define-public (resolve-dispute
  (dispute-id uint)
  (merchant-favored bool)
  (resolution (string-ascii 256)))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-dispute-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved dispute)) err-dispute-already-resolved)

    ;; Update dispute record
    (map-set disputes dispute-id (merge dispute {
      resolved: true,
      resolution: (some resolution),
      resolved-at: (some stacks-block-height),
      resolved-by: (some tx-sender),
      merchant-favored: (some merchant-favored)
    }))

    ;; If merchant is favored, mark transaction as completed
    (if merchant-favored
      (let
        (
          (transaction (unwrap! (map-get? transactions (get transaction-id dispute)) err-transaction-not-found))
          (merchant (get merchant dispute))
          (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
        )
        (map-set transactions (get transaction-id dispute) (merge transaction { completed: true }))
        (map-set merchants merchant
          (merge merchant-data { successful-transactions: (+ (get successful-transactions merchant-data) u1) }))
        (ok true)
      )
      (ok true)
    )
  )
)

;; Lock reputation score with escrow
(define-public (lock-score-with-escrow (amount uint))
  (let
    (
      (merchant tx-sender)
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
      (current-escrow (default-to u0 (map-get? escrow-balances merchant)))
    )
    (asserts! (>= amount min-escrow-amount) err-insufficient-escrow)
    (asserts! (not (get score-locked merchant-data)) err-already-exists)

    ;; Transfer STX to contract as escrow
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update escrow balance
    (map-set escrow-balances merchant (+ current-escrow amount))

    ;; Lock the score
    (map-set merchants merchant (merge merchant-data {
      escrow-locked: (+ (get escrow-locked merchant-data) amount),
      score-locked: true
    }))

    (ok true)
  )
)

;; Unlock reputation score and withdraw escrow
(define-public (unlock-score-and-withdraw)
  (let
    (
      (merchant tx-sender)
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
      (escrow-amount (get escrow-locked merchant-data))
    )
    (asserts! (get score-locked merchant-data) err-not-found)
    (asserts! (> escrow-amount u0) err-insufficient-escrow)

    ;; Transfer escrow back to merchant
    (try! (as-contract (stx-transfer? escrow-amount tx-sender merchant)))

    ;; Update merchant data
    (map-set merchants merchant (merge merchant-data {
      escrow-locked: u0,
      score-locked: false
    }))

    ;; Clear escrow balance
    (map-delete escrow-balances merchant)

    (ok escrow-amount)
  )
)

;; read only functions

;; Get merchant reputation data
(define-read-only (get-merchant-data (merchant principal))
  (ok (unwrap! (map-get? merchants merchant) err-not-found))
)

;; Get merchant reputation score (0-100 scale)
(define-read-only (get-merchant-score (merchant principal))
  (let
    (
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
    )
    (ok (calculate-reputation-score merchant-data))
  )
)

;; Get transaction details
(define-read-only (get-transaction (transaction-id uint))
  (ok (unwrap! (map-get? transactions transaction-id) err-transaction-not-found))
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (ok (unwrap! (map-get? disputes dispute-id) err-dispute-not-found))
)

;; Get merchant escrow balance
(define-read-only (get-escrow-balance (merchant principal))
  (ok (default-to u0 (map-get? escrow-balances merchant)))
)

;; Check if customer has transaction
(define-read-only (has-customer-transaction (customer principal) (transaction-id uint))
  (ok (default-to false (map-get? customer-transactions { customer: customer, transaction-id: transaction-id })))
)

;; Get merchant average rating (scaled by 100 for precision)
(define-read-only (get-merchant-average-rating (merchant principal))
  (let
    (
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
      (rating-count (get rating-count merchant-data))
    )
    (if (> rating-count u0)
      (ok (/ (* (get total-rating-sum merchant-data) u100) rating-count))
      (ok u0)
    )
  )
)

;; Get merchant success rate (percentage)
(define-read-only (get-merchant-success-rate (merchant principal))
  (let
    (
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
      (total-tx (get total-transactions merchant-data))
    )
    (if (> total-tx u0)
      (ok (/ (* (get successful-transactions merchant-data) u100) total-tx))
      (ok u0)
    )
  )
)

;; Get merchant dispute rate (percentage)
(define-read-only (get-merchant-dispute-rate (merchant principal))
  (let
    (
      (merchant-data (unwrap! (map-get? merchants merchant) err-not-found))
      (total-tx (get total-transactions merchant-data))
    )
    (if (> total-tx u0)
      (ok (/ (* (get disputed-transactions merchant-data) u100) total-tx))
      (ok u0)
    )
  )
)
