;; slot-keeper.clar
;; Locks winning tasks with pre-commit nudges and reminders

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-slot-not-found (err u301))
(define-constant err-slot-occupied (err u302))
(define-constant err-slot-not-locked (err u303))
(define-constant err-reminder-not-found (err u304))
(define-constant err-invalid-time (err u305))
(define-constant err-task-not-assigned (err u306))
(define-constant err-already-completed (err u307))

;; Data Variables
(define-data-var slot-counter uint u0)
(define-data-var reminder-counter uint u0)
(define-data-var default-reminder-blocks uint u10)

;; Data Maps
(define-map time-slots
  { slot-id: uint }
  {
    start-time: uint,
    end-time: uint,
    duration: uint,
    task-id: (optional uint),
    owner: (optional principal),
    status: (string-ascii 20),
    locked-at: uint
  }
)

(define-map reminders
  { reminder-id: uint }
  {
    slot-id: uint,
    owner: principal,
    reminder-time: uint,
    message: (string-ascii 200),
    sent: bool,
    created-at: uint
  }
)

(define-map commitments
  { slot-id: uint }
  {
    owner: principal,
    committed: bool,
    commit-block: uint,
    completed: bool,
    completion-block: (optional uint)
  }
)

(define-map user-slots
  { owner: principal, slot-id: uint }
  { active: bool }
)

;; Private Functions

(define-private (is-slot-available (slot-id uint))
  (match (map-get? time-slots { slot-id: slot-id })
    slot (is-eq (get status slot) "available")
    true
  )
)

(define-private (calculate-reminder-time (start-time uint) (blocks-before uint))
  (if (> start-time blocks-before)
    (- start-time blocks-before)
    start-time
  )
)

;; Public Functions

(define-public (create-slot (start-time uint) (end-time uint) (duration uint))
  (let
    (
      (new-slot-id (+ (var-get slot-counter) u1))
    )
    (asserts! (> end-time start-time) err-invalid-time)
    (asserts! (> duration u0) err-invalid-time)
    (map-set time-slots
      { slot-id: new-slot-id }
      {
        start-time: start-time,
        end-time: end-time,
        duration: duration,
        task-id: none,
        owner: none,
        status: "available",
        locked-at: u0
      }
    )
    (var-set slot-counter new-slot-id)
    (ok new-slot-id)
  )
)

(define-public (lock-slot (slot-id uint) (task-id uint))
  (let
    (
      (slot (unwrap! (map-get? time-slots { slot-id: slot-id }) err-slot-not-found))
    )
    (asserts! (is-eq (get status slot) "available") err-slot-occupied)
    (map-set time-slots
      { slot-id: slot-id }
      (merge slot {
        task-id: (some task-id),
        owner: (some tx-sender),
        status: "locked",
        locked-at: stacks-block-height
      })
    )
    (map-set user-slots
      { owner: tx-sender, slot-id: slot-id }
      { active: true }
    )
    (map-set commitments
      { slot-id: slot-id }
      {
        owner: tx-sender,
        committed: true,
        commit-block: stacks-block-height,
        completed: false,
        completion-block: none
      }
    )
    (ok true)
  )
)

(define-public (unlock-slot (slot-id uint))
  (let
    (
      (slot (unwrap! (map-get? time-slots { slot-id: slot-id }) err-slot-not-found))
    )
    (asserts! (is-eq (some tx-sender) (get owner slot)) err-owner-only)
    (asserts! (is-eq (get status slot) "locked") err-slot-not-locked)
    (map-set time-slots
      { slot-id: slot-id }
      (merge slot {
        task-id: none,
        owner: none,
        status: "available",
        locked-at: u0
      })
    )
    (map-set user-slots
      { owner: tx-sender, slot-id: slot-id }
      { active: false }
    )
    (ok true)
  )
)

(define-public (schedule-reminder (slot-id uint) (message (string-ascii 200)) (blocks-before uint))
  (let
    (
      (slot (unwrap! (map-get? time-slots { slot-id: slot-id }) err-slot-not-found))
      (new-reminder-id (+ (var-get reminder-counter) u1))
      (reminder-time (calculate-reminder-time (get start-time slot) blocks-before))
    )
    (asserts! (is-eq (some tx-sender) (get owner slot)) err-owner-only)
    (map-set reminders
      { reminder-id: new-reminder-id }
      {
        slot-id: slot-id,
        owner: tx-sender,
        reminder-time: reminder-time,
        message: message,
        sent: false,
        created-at: stacks-block-height
      }
    )
    (var-set reminder-counter new-reminder-id)
    (ok new-reminder-id)
  )
)

(define-public (mark-reminder-sent (reminder-id uint))
  (let
    (
      (reminder (unwrap! (map-get? reminders { reminder-id: reminder-id }) err-reminder-not-found))
    )
    (asserts! (is-eq (get owner reminder) tx-sender) err-owner-only)
    (map-set reminders
      { reminder-id: reminder-id }
      (merge reminder { sent: true })
    )
    (ok true)
  )
)

(define-public (mark-completed (slot-id uint))
  (let
    (
      (slot (unwrap! (map-get? time-slots { slot-id: slot-id }) err-slot-not-found))
      (commitment (unwrap! (map-get? commitments { slot-id: slot-id }) err-task-not-assigned))
    )
    (asserts! (is-eq (get owner commitment) tx-sender) err-owner-only)
    (asserts! (not (get completed commitment)) err-already-completed)
    (map-set commitments
      { slot-id: slot-id }
      (merge commitment {
        completed: true,
        completion-block: (some stacks-block-height)
      })
    )
    (map-set time-slots
      { slot-id: slot-id }
      (merge slot { status: "completed" })
    )
    (ok true)
  )
)

(define-public (set-default-reminder-blocks (blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set default-reminder-blocks blocks)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-slot-info (slot-id uint))
  (ok (map-get? time-slots { slot-id: slot-id }))
)

(define-read-only (get-reminder-info (reminder-id uint))
  (ok (map-get? reminders { reminder-id: reminder-id }))
)

(define-read-only (get-commitment-info (slot-id uint))
  (ok (map-get? commitments { slot-id: slot-id }))
)

(define-read-only (check-slot-status (slot-id uint))
  (match (map-get? time-slots { slot-id: slot-id })
    slot (ok (get status slot))
    (ok "not-found")
  )
)

(define-read-only (is-user-slot-active (owner principal) (slot-id uint))
  (match (map-get? user-slots { owner: owner, slot-id: slot-id })
    slot-info (ok (get active slot-info))
    (ok false)
  )
)

(define-read-only (get-slot-counter)
  (ok (var-get slot-counter))
)

(define-read-only (get-reminder-counter)
  (ok (var-get reminder-counter))
)

(define-read-only (get-default-reminder-blocks)
  (ok (var-get default-reminder-blocks))
)

(define-read-only (is-slot-locked (slot-id uint))
  (match (map-get? time-slots { slot-id: slot-id })
    slot (ok (is-eq (get status slot) "locked"))
    (ok false)
  )
)

;; title: slot-keeper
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

