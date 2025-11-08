;; impact-bidder.clar
;; Scores tasks by long-term leverage and bids on time slots

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-task-not-found (err u101))
(define-constant err-invalid-score (err u102))
(define-constant err-slot-not-available (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-bid-too-low (err u105))
(define-constant err-task-exists (err u106))

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var bid-counter uint u0)
(define-data-var min-bid-amount uint u100)

;; Data Maps
(define-map tasks
  { task-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    impact-score: uint,
    urgency: uint,
    duration: uint,
    created-at: uint,
    status: (string-ascii 20)
  }
)

(define-map task-scores
  { task-id: uint }
  {
    leverage-score: uint,
    time-sensitivity: uint,
    effort-ratio: uint,
    final-score: uint
  }
)

(define-map bids
  { bid-id: uint }
  {
    task-id: uint,
    bidder: principal,
    slot-id: uint,
    bid-amount: uint,
    timestamp: uint,
    status: (string-ascii 20)
  }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

;; Private Functions

(define-private (calculate-leverage-score (impact uint) (effort uint))
  (if (> effort u0)
    (/ (* impact u100) effort)
    u0
  )
)

(define-private (calculate-time-sensitivity (urgency uint) (duration uint))
  (if (> duration u0)
    (/ (* urgency u100) duration)
    u0
  )
)

(define-private (calculate-effort-ratio (duration uint))
  (if (<= duration u60)
    u100
    (if (<= duration u120)
      u75
      (if (<= duration u180)
        u50
        u25
      )
    )
  )
)

(define-private (calculate-final-score (leverage uint) (time-sense uint) (effort-rat uint))
  (/ (+ (* leverage u50) (* time-sense u30) (* effort-rat u20)) u100)
)

;; Public Functions

(define-public (register-task (title (string-ascii 100)) (description (string-ascii 500)) (impact uint) (urgency uint) (duration uint))
  (let
    (
      (new-task-id (+ (var-get task-counter) u1))
    )
    (asserts! (> impact u0) err-invalid-score)
    (asserts! (> urgency u0) err-invalid-score)
    (asserts! (> duration u0) err-invalid-score)
    (map-set tasks
      { task-id: new-task-id }
      {
        owner: tx-sender,
        title: title,
        description: description,
        impact-score: impact,
        urgency: urgency,
        duration: duration,
        created-at: stacks-block-height,
        status: "active"
      }
    )
    (var-set task-counter new-task-id)
    (ok new-task-id)
  )
)

(define-public (calculate-impact-score (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-task-not-found))
      (impact (get impact-score task))
      (urgency (get urgency task))
      (duration (get duration task))
      (leverage (calculate-leverage-score impact duration))
      (time-sense (calculate-time-sensitivity urgency duration))
      (effort-rat (calculate-effort-ratio duration))
      (final (calculate-final-score leverage time-sense effort-rat))
    )
    (map-set task-scores
      { task-id: task-id }
      {
        leverage-score: leverage,
        time-sensitivity: time-sense,
        effort-ratio: effort-rat,
        final-score: final
      }
    )
    (ok final)
  )
)

(define-public (deposit-balance (amount uint))
  (let
    (
      (current-balance (default-to u0 (get balance (map-get? user-balances { user: tx-sender }))))
      (new-balance (+ current-balance amount))
    )
    (map-set user-balances
      { user: tx-sender }
      { balance: new-balance }
    )
    (ok new-balance)
  )
)

(define-public (place-bid (task-id uint) (slot-id uint) (bid-amount uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-task-not-found))
      (user-balance (default-to u0 (get balance (map-get? user-balances { user: tx-sender }))))
      (new-bid-id (+ (var-get bid-counter) u1))
      (task-score (map-get? task-scores { task-id: task-id }))
    )
    (asserts! (is-eq (get owner task) tx-sender) err-owner-only)
    (asserts! (>= bid-amount (var-get min-bid-amount)) err-bid-too-low)
    (asserts! (>= user-balance bid-amount) err-insufficient-balance)
    (map-set bids
      { bid-id: new-bid-id }
      {
        task-id: task-id,
        bidder: tx-sender,
        slot-id: slot-id,
        bid-amount: bid-amount,
        timestamp: stacks-block-height,
        status: "active"
      }
    )
    (map-set user-balances
      { user: tx-sender }
      { balance: (- user-balance bid-amount) }
    )
    (var-set bid-counter new-bid-id)
    (ok new-bid-id)
  )
)

(define-public (update-task-status (task-id uint) (new-status (string-ascii 20)))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-task-not-found))
    )
    (asserts! (is-eq (get owner task) tx-sender) err-owner-only)
    (map-set tasks
      { task-id: task-id }
      (merge task { status: new-status })
    )
    (ok true)
  )
)

(define-public (set-min-bid (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-bid-amount new-min)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-task-info (task-id uint))
  (ok (map-get? tasks { task-id: task-id }))
)

(define-read-only (get-task-score (task-id uint))
  (ok (map-get? task-scores { task-id: task-id }))
)

(define-read-only (get-bid-info (bid-id uint))
  (ok (map-get? bids { bid-id: bid-id }))
)

(define-read-only (get-user-balance (user principal))
  (ok (default-to u0 (get balance (map-get? user-balances { user: user }))))
)

(define-read-only (get-task-counter)
  (ok (var-get task-counter))
)

(define-read-only (get-bid-counter)
  (ok (var-get bid-counter))
)

(define-read-only (get-min-bid)
  (ok (var-get min-bid-amount))
)

;; title: impact-bidder
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

