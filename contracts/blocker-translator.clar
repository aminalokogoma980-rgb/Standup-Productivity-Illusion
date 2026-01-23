;; blocker-translator
;; Rebrands 'I didn't start' as 'waiting for clarification on requirements'
;; A smart contract for managing and translating project blockers into professional narratives

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-priority (err u204))

;; Blocker categories
(define-constant category-requirements "requirements-clarification")
(define-constant category-dependencies "external-dependencies")
(define-constant category-resources "resource-allocation")
(define-constant category-technical "technical-investigation")

;; Data Variables
(define-data-var blocker-counter uint u0)
(define-data-var total-blockers-resolved uint u0)
(define-data-var total-clarifications uint u0)

;; Data Maps
(define-map project-blockers
  uint
  {
    owner: principal,
    original-status: (string-utf8 200),
    translated-status: (string-utf8 200),
    category: (string-ascii 50),
    priority: uint,
    created-at: uint,
    resolved-at: (optional uint),
    is-resolved: bool
  }
)

(define-map user-blocker-ids
  principal
  (list 100 uint)
)

(define-map blocker-dependencies
  uint
  {
    blocker-id: uint,
    dependency-description: (string-utf8 300),
    team-involved: (string-ascii 100),
    estimated-resolution: uint
  }
)

(define-map user-statistics
  principal
  {
    total-blockers: uint,
    resolved-blockers: uint,
    active-blockers: uint,
    clarifications-requested: uint,
    last-updated: uint
  }
)

(define-map clarification-requests
  uint
  {
    blocker-id: uint,
    requester: principal,
    request-details: (string-utf8 500),
    requested-at: uint,
    status: (string-ascii 20)
  }
)

;; Private Functions

(define-private (translate-status (original (string-utf8 200)) (category (string-ascii 50)))
  (if (is-eq category category-requirements)
    u"Awaiting stakeholder clarification on acceptance criteria and success metrics"
    (if (is-eq category category-dependencies)
      u"Monitoring external service integration - blocked by third-party API availability"
      (if (is-eq category category-resources)
        u"Strategic resource planning in progress - coordinating with team leads"
        u"Conducting deep technical analysis to ensure optimal architecture decisions"
      )
    )
  )
)

(define-private (increment-user-blockers (user principal))
  (let
    (
      (stats (default-to
        { total-blockers: u0, resolved-blockers: u0, active-blockers: u0, clarifications-requested: u0, last-updated: u0 }
        (map-get? user-statistics user)
      ))
    )
    (map-set user-statistics
      user
      (merge stats {
        total-blockers: (+ (get total-blockers stats) u1),
        active-blockers: (+ (get active-blockers stats) u1),
        last-updated: stacks-block-height
      })
    )
  )
)

;; Public Functions

;; Create a new blocker with automatic translation
(define-public (create-blocker (original-status (string-utf8 200)) (category (string-ascii 50)) (priority uint))
  (let
    (
      (caller tx-sender)
      (blocker-id (+ (var-get blocker-counter) u1))
      (translated (translate-status original-status category))
    )
    (asserts! (<= priority u5) err-invalid-priority)
    (asserts! (> (len original-status) u0) err-invalid-input)
    (var-set blocker-counter blocker-id)
    (map-set project-blockers
      blocker-id
      {
        owner: caller,
        original-status: original-status,
        translated-status: translated,
        category: category,
        priority: priority,
        created-at: stacks-block-height,
        resolved-at: none,
        is-resolved: false
      }
    )
    ;; Add to user's blocker list
    (let
      (
        (user-ids (default-to (list) (map-get? user-blocker-ids caller)))
      )
      (map-set user-blocker-ids caller (unwrap-panic (as-max-len? (append user-ids blocker-id) u100)))
    )
    (increment-user-blockers caller)
    (ok blocker-id)
  )
)

;; Add dependency details to a blocker
(define-public (add-dependency (blocker-id uint) (description (string-utf8 300)) (team (string-ascii 100)) (eta uint))
  (let
    (
      (blocker (unwrap! (map-get? project-blockers blocker-id) err-not-found))
    )
    (asserts! (is-eq (get owner blocker) tx-sender) err-unauthorized)
    (map-set blocker-dependencies
      blocker-id
      {
        blocker-id: blocker-id,
        dependency-description: description,
        team-involved: team,
        estimated-resolution: eta
      }
    )
    (ok true)
  )
)

;; Request clarification for a blocker
(define-public (request-clarification (blocker-id uint) (request-details (string-utf8 500)))
  (let
    (
      (blocker (unwrap! (map-get? project-blockers blocker-id) err-not-found))
      (caller tx-sender)
    )
    (asserts! (is-eq (get owner blocker) caller) err-unauthorized)
    (var-set total-clarifications (+ (var-get total-clarifications) u1))
    (map-set clarification-requests
      blocker-id
      {
        blocker-id: blocker-id,
        requester: caller,
        request-details: request-details,
        requested-at: stacks-block-height,
        status: "pending"
      }
    )
    ;; Update user statistics
    (let
      (
        (stats (unwrap! (map-get? user-statistics caller) err-not-found))
      )
      (map-set user-statistics
        caller
        (merge stats {
          clarifications-requested: (+ (get clarifications-requested stats) u1),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

;; Resolve a blocker
(define-public (resolve-blocker (blocker-id uint))
  (let
    (
      (blocker (unwrap! (map-get? project-blockers blocker-id) err-not-found))
      (caller tx-sender)
    )
    (asserts! (is-eq (get owner blocker) caller) err-unauthorized)
    (asserts! (not (get is-resolved blocker)) err-invalid-input)
    (map-set project-blockers
      blocker-id
      (merge blocker {
        is-resolved: true,
        resolved-at: (some stacks-block-height)
      })
    )
    (var-set total-blockers-resolved (+ (var-get total-blockers-resolved) u1))
    ;; Update user statistics
    (let
      (
        (stats (unwrap! (map-get? user-statistics caller) err-not-found))
      )
      (map-set user-statistics
        caller
        (merge stats {
          resolved-blockers: (+ (get resolved-blockers stats) u1),
          active-blockers: (- (get active-blockers stats) u1),
          last-updated: stacks-block-height
        })
      )
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get blocker details
(define-read-only (get-blocker (blocker-id uint))
  (ok (map-get? project-blockers blocker-id))
)

;; Get user's blocker IDs
(define-read-only (get-user-blockers (user principal))
  (ok (map-get? user-blocker-ids user))
)

;; Get blocker dependency information
(define-read-only (get-blocker-dependency (blocker-id uint))
  (ok (map-get? blocker-dependencies blocker-id))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-statistics user))
)

;; Get clarification request details
(define-read-only (get-clarification-request (blocker-id uint))
  (ok (map-get? clarification-requests blocker-id))
)

;; Get contract-wide statistics
(define-read-only (get-contract-stats)
  (ok {
    total-blockers: (var-get blocker-counter),
    resolved-blockers: (var-get total-blockers-resolved),
    total-clarifications: (var-get total-clarifications)
  })
)

;; Get contract owner
(define-read-only (get-owner)
  (ok contract-owner)
)

;; title: blocker-translator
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

