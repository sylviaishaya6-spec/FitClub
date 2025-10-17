;; Gym Membership Contract - Token-based Gym Access Management
;; This contract manages gym memberships using FitTokens for service access

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u200))
(define-constant ERR_NOT_AUTHORIZED (err u201))
(define-constant ERR_INVALID_AMOUNT (err u202))
(define-constant ERR_MEMBER_NOT_FOUND (err u203))
(define-constant ERR_MEMBER_EXISTS (err u204))
(define-constant ERR_SERVICE_NOT_FOUND (err u205))
(define-constant ERR_INSUFFICIENT_TOKENS (err u206))
(define-constant ERR_INVALID_SERVICE (err u207))
(define-constant ERR_MEMBERSHIP_EXPIRED (err u208))
(define-constant ERR_INVALID_DATE (err u209))
(define-constant ERR_ACCESS_DENIED (err u210))

;; Service types and pricing
(define-constant SERVICE_BASIC_ACCESS "basic-access")
(define-constant SERVICE_PERSONAL_TRAINING "personal-training")
(define-constant SERVICE_GROUP_CLASS "group-class")
(define-constant SERVICE_PREMIUM_EQUIPMENT "premium-equipment")
(define-constant SERVICE_POOL_ACCESS "pool-access")

;; Default service costs in FitTokens
(define-constant DEFAULT_BASIC_ACCESS_COST u10000000) ;; 10 tokens with 6 decimals
(define-constant DEFAULT_PERSONAL_TRAINING_COST u50000000) ;; 50 tokens
(define-constant DEFAULT_GROUP_CLASS_COST u25000000) ;; 25 tokens
(define-constant DEFAULT_PREMIUM_EQUIPMENT_COST u15000000) ;; 15 tokens
(define-constant DEFAULT_POOL_ACCESS_COST u20000000) ;; 20 tokens

;; Membership tiers
(define-constant TIER_BASIC u1)
(define-constant TIER_PREMIUM u2)
(define-constant TIER_VIP u3)

;; Data variables
(define-data-var total-members uint u0)
(define-data-var total-visits uint u0)
(define-data-var contract-active bool true)
(define-data-var membership-fee uint u50000000) ;; 50 tokens to register

;; Data maps
(define-map members principal {
  name: (string-ascii 50),
  email: (string-ascii 100),
  tier: uint,
  registration-date: uint,
  expiration-date: uint,
  total-visits: uint,
  active: bool
})

(define-map service-pricing (string-ascii 20) uint)
(define-map member-service-usage {member: principal, service: (string-ascii 20)} uint)
(define-map daily-checkins {member: principal, date: uint} bool)
(define-map authorized-trainers principal bool)
(define-map gym-stats (string-ascii 20) uint)

;; Events
(define-private (emit-member-registered (member principal) (name (string-ascii 50)))
  (print {event: "member-registered", member: member, name: name})
)

(define-private (emit-service-used (member principal) (service (string-ascii 20)) (cost uint))
  (print {event: "service-used", member: member, service: service, cost: cost})
)

(define-private (emit-membership-renewed (member principal) (new-expiration uint))
  (print {event: "membership-renewed", member: member, expiration: new-expiration})
)

;; Authorization functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-trainer)
  (default-to false (map-get? authorized-trainers tx-sender))
)


;; Utility functions
(define-private (get-current-time)
  stacks-block-height ;; Using block height as time proxy
)

(define-private (is-member-active (member principal))
  (match (map-get? members member)
    member-data (and (get active member-data) (> (get expiration-date member-data) (get-current-time)))
    false
  )
)

(define-private (get-service-cost (service (string-ascii 20)))
  (default-to u0 (map-get? service-pricing service))
)

(define-private (increment-stat (stat-name (string-ascii 20)))
  (map-set gym-stats stat-name (+ (default-to u0 (map-get? gym-stats stat-name)) u1))
)

;; Read-only functions
(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-total-visits)
  (ok (var-get total-visits))
)

(define-read-only (is-member (member principal))
  (is-some (map-get? members member))
)

(define-read-only (is-membership-active (member principal))
  (ok (is-member-active member))
)

(define-read-only (get-service-price (service (string-ascii 20)))
  (ok (get-service-cost service))
)

(define-read-only (get-member-usage (member principal) (service (string-ascii 20)))
  (ok (default-to u0 (map-get? member-service-usage {member: member, service: service})))
)

(define-read-only (get-membership-fee)
  (ok (var-get membership-fee))
)

(define-read-only (has-checked-in-today (member principal))
  (ok (default-to false (map-get? daily-checkins {member: member, date: (get-current-time)})))
)

(define-read-only (get-gym-stat (stat-name (string-ascii 20)))
  (ok (default-to u0 (map-get? gym-stats stat-name)))
)

;; Member registration
(define-public (register-member (name (string-ascii 50)) (email (string-ascii 100)))
  (begin
    (asserts! (var-get contract-active) ERR_NOT_AUTHORIZED)
    (asserts! (not (is-some (map-get? members tx-sender))) ERR_MEMBER_EXISTS)
    (asserts! (> (len name) u0) ERR_INVALID_AMOUNT)
    (asserts! (> (len email) u0) ERR_INVALID_AMOUNT)
    
    ;; Create member record
    (let ((current-time (get-current-time))
          (expiration-time (+ current-time u144))) ;; ~1 day membership initially
      
      (map-set members tx-sender {
        name: name,
        email: email,
        tier: TIER_BASIC,
        registration-date: current-time,
        expiration-date: expiration-time,
        total-visits: u0,
        active: true
      })
      
      ;; Update stats
      (var-set total-members (+ (var-get total-members) u1))
      (increment-stat "registrations")
      
      ;; Emit event
      (emit-member-registered tx-sender name)
      
      (ok true)
    )
  )
)

;; Use gym service
(define-public (use-service (service (string-ascii 20)) (token-cost uint))
  (begin
    (asserts! (var-get contract-active) ERR_NOT_AUTHORIZED)
    (asserts! (is-member-active tx-sender) ERR_MEMBERSHIP_EXPIRED)
    
    ;; Verify service cost matches expected price
    (let ((expected-cost (get-service-cost service)))
      (asserts! (> expected-cost u0) ERR_SERVICE_NOT_FOUND)
      (asserts! (is-eq token-cost expected-cost) ERR_INVALID_AMOUNT)
      
      ;; Update member stats
      (let ((member-data (unwrap! (map-get? members tx-sender) ERR_MEMBER_NOT_FOUND))
            (current-usage (default-to u0 (map-get? member-service-usage {member: tx-sender, service: service}))))
        
        ;; Update member visit count
        (map-set members tx-sender (merge member-data {total-visits: (+ (get total-visits member-data) u1)}))
        
        ;; Update service usage
        (map-set member-service-usage {member: tx-sender, service: service} (+ current-usage u1))
        
        ;; Update global stats
        (var-set total-visits (+ (var-get total-visits) u1))
        (increment-stat service)
        
        ;; Mark daily check-in
        (map-set daily-checkins {member: tx-sender, date: (get-current-time)} true)
        
        ;; Emit event
        (emit-service-used tx-sender service token-cost)
        
        (ok true)
      )
    )
  )
)

;; Renew membership
(define-public (renew-membership (duration-blocks uint))
  (begin
    (asserts! (var-get contract-active) ERR_NOT_AUTHORIZED)
    (asserts! (is-some (map-get? members tx-sender)) ERR_MEMBER_NOT_FOUND)
    (asserts! (> duration-blocks u0) ERR_INVALID_AMOUNT)
    
    ;; Update member expiration (simplified without token payment for now)
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR_MEMBER_NOT_FOUND))
          (current-expiration (get expiration-date member-data))
          (current-time (get-current-time))
          (base-time (if (> current-expiration current-time) current-expiration current-time))
          (new-expiration (+ base-time duration-blocks)))
      
      (map-set members tx-sender (merge member-data {
        expiration-date: new-expiration,
        active: true
      }))
      
      ;; Emit event
      (emit-membership-renewed tx-sender new-expiration)
      
      (ok new-expiration)
    )
  )
)

;; Admin functions
(define-public (update-service-pricing (service (string-ascii 20)) (new-cost uint))
  (begin
    (asserts! (or (is-owner) (is-authorized-trainer)) ERR_OWNER_ONLY)
    (asserts! (> new-cost u0) ERR_INVALID_AMOUNT)
    (map-set service-pricing service new-cost)
    (ok true)
  )
)

(define-public (set-membership-fee (new-fee uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (> new-fee u0) ERR_INVALID_AMOUNT)
    (var-set membership-fee new-fee)
    (ok true)
  )
)

(define-public (upgrade-member-tier (member principal) (new-tier uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (and (>= new-tier TIER_BASIC) (<= new-tier TIER_VIP)) ERR_INVALID_AMOUNT)
    
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
      (map-set members member (merge member-data {tier: new-tier}))
      (ok true)
    )
  )
)

(define-public (suspend-member (member principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
      (map-set members member (merge member-data {active: false}))
      (ok true)
    )
  )
)

(define-public (reactivate-member (member principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
      (map-set members member (merge member-data {active: true}))
      (ok true)
    )
  )
)

(define-public (add-authorized-trainer (trainer principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-set authorized-trainers trainer true)
    (ok true)
  )
)

(define-public (remove-authorized-trainer (trainer principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-delete authorized-trainers trainer)
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set contract-active false)
    (ok true)
  )
)

(define-public (resume-contract)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set contract-active true)
    (ok true)
  )
)

;; Initialize contract with default service pricing
(define-public (initialize-services)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    ;; Set default service costs
    (map-set service-pricing SERVICE_BASIC_ACCESS DEFAULT_BASIC_ACCESS_COST)
    (map-set service-pricing SERVICE_PERSONAL_TRAINING DEFAULT_PERSONAL_TRAINING_COST)
    (map-set service-pricing SERVICE_GROUP_CLASS DEFAULT_GROUP_CLASS_COST)
    (map-set service-pricing SERVICE_PREMIUM_EQUIPMENT DEFAULT_PREMIUM_EQUIPMENT_COST)
    (map-set service-pricing SERVICE_POOL_ACCESS DEFAULT_POOL_ACCESS_COST)
    
    ;; Initialize stats
    (map-set gym-stats "total-services" u5)
    (map-set gym-stats "registrations" u0)
    
    (ok true)
  )
)

;; title: gym-membership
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

