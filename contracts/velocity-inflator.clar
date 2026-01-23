;; velocity-inflator
;; Converts procrastination into 'research and exploration time'
;; A smart contract for transforming idle time into documented productivity metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))

;; Data Variables
(define-data-var total-research-hours uint u0)
(define-data-var total-explorations uint u0)
(define-data-var exploration-counter uint u0)

;; Data Maps
(define-map user-research-time
  principal
  {
    total-hours: uint,
    sessions: uint,
    last-updated: uint
  }
)

(define-map exploration-activities
  uint
  {
    user: principal,
    activity-name: (string-ascii 100),
    hours-spent: uint,
    description: (string-utf8 500),
    timestamp: uint,
    status: (string-ascii 20)
  }
)

(define-map user-exploration-ids
  principal
  (list 100 uint)
)

(define-map productivity-metrics
  principal
  {
    velocity-score: uint,
    research-coefficient: uint,
    exploration-index: uint,
    last-calculated: uint
  }
)

;; Private Functions
(define-private (calculate-velocity-score (hours uint) (sessions uint))
  (if (> sessions u0)
    (* (/ hours sessions) u10)
    u0
  )
)

(define-private (update-total-stats (hours uint))
  (begin
    (var-set total-research-hours (+ (var-get total-research-hours) hours))
    (var-set total-explorations (+ (var-get total-explorations) u1))
    true
  )
)

;; Public Functions

;; Record research time for a user
(define-public (record-research-time (hours uint))
  (let
    (
      (caller tx-sender)
      (current-time stacks-block-height)
      (existing-data (default-to 
        { total-hours: u0, sessions: u0, last-updated: u0 }
        (map-get? user-research-time caller)
      ))
    )
    (asserts! (> hours u0) err-invalid-amount)
    (map-set user-research-time
      caller
      {
        total-hours: (+ (get total-hours existing-data) hours),
        sessions: (+ (get sessions existing-data) u1),
        last-updated: current-time
      }
    )
    (update-total-stats hours)
    (ok true)
  )
)

;; Log an exploration activity
(define-public (log-exploration (activity-name (string-ascii 100)) (hours uint) (description (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (exploration-id (+ (var-get exploration-counter) u1))
      (current-time stacks-block-height)
    )
    (asserts! (> hours u0) err-invalid-amount)
    (var-set exploration-counter exploration-id)
    (map-set exploration-activities
      exploration-id
      {
        user: caller,
        activity-name: activity-name,
        hours-spent: hours,
        description: description,
        timestamp: current-time,
        status: "active"
      }
    )
    ;; Add exploration ID to user's list
    (let
      (
        (user-ids (default-to (list) (map-get? user-exploration-ids caller)))
      )
      (map-set user-exploration-ids caller (unwrap-panic (as-max-len? (append user-ids exploration-id) u100)))
    )
    (ok exploration-id)
  )
)

;; Update exploration status
(define-public (update-exploration-status (exploration-id uint) (new-status (string-ascii 20)))
  (let
    (
      (exploration (unwrap! (map-get? exploration-activities exploration-id) err-not-found))
    )
    (asserts! (is-eq (get user exploration) tx-sender) err-owner-only)
    (map-set exploration-activities
      exploration-id
      (merge exploration { status: new-status })
    )
    (ok true)
  )
)

;; Calculate and store productivity metrics
(define-public (calculate-metrics)
  (let
    (
      (caller tx-sender)
      (research-data (unwrap! (map-get? user-research-time caller) err-not-found))
      (total-hours (get total-hours research-data))
      (sessions (get sessions research-data))
      (velocity (calculate-velocity-score total-hours sessions))
      (research-coeff (if (> total-hours u0) (/ (* total-hours u100) (+ total-hours u1)) u0))
      (exploration-idx (if (> sessions u0) (/ total-hours sessions) u0))
    )
    (map-set productivity-metrics
      caller
      {
        velocity-score: velocity,
        research-coefficient: research-coeff,
        exploration-index: exploration-idx,
        last-calculated: stacks-block-height
      }
    )
    (ok {
      velocity: velocity,
      coefficient: research-coeff,
      index: exploration-idx
    })
  )
)

;; Read-only Functions

;; Get user's research time data
(define-read-only (get-user-research-time (user principal))
  (ok (map-get? user-research-time user))
)

;; Get exploration activity details
(define-read-only (get-exploration-activity (exploration-id uint))
  (ok (map-get? exploration-activities exploration-id))
)

;; Get user's exploration IDs
(define-read-only (get-user-explorations (user principal))
  (ok (map-get? user-exploration-ids user))
)

;; Get productivity metrics for a user
(define-read-only (get-productivity-metrics (user principal))
  (ok (map-get? productivity-metrics user))
)

;; Get total contract statistics
(define-read-only (get-total-stats)
  (ok {
    total-hours: (var-get total-research-hours),
    total-explorations: (var-get total-explorations),
    exploration-counter: (var-get exploration-counter)
  })
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: velocity-inflator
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

