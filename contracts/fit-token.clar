;; FitToken Contract - Token-based Gym Membership System
;; This contract manages FitTokens used for accessing gym facilities

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u100))
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_BALANCE (err u103))
(define-constant ERR_INVALID_RECIPIENT (err u104))
(define-constant ERR_INVALID_SENDER (err u105))
(define-constant ERR_SELF_TRANSFER (err u106))
(define-constant ERR_PAUSED (err u107))
(define-constant ERR_INVALID_PRICE (err u108))

;; Token configuration
(define-constant TOKEN_NAME "FitToken")
(define-constant TOKEN_SYMBOL "FIT")
(define-constant TOKEN_DECIMALS u6)
(define-constant TOKEN_MAX_SUPPLY u1000000000000) ;; 1 million tokens with 6 decimals
(define-constant INITIAL_TOKEN_PRICE u100) ;; 100 microSTX per token

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var token-price uint INITIAL_TOKEN_PRICE)
(define-data-var contract-paused bool false)
(define-data-var treasury-balance uint u0)

;; Data maps
(define-map token-balances principal uint)
(define-map token-allowances {owner: principal, spender: principal} uint)
(define-map authorized-minters principal bool)

;; Events (using print for clarity logs)
(define-private (emit-transfer (from principal) (to principal) (amount uint))
  (print {event: "transfer", from: from, to: to, amount: amount})
)

(define-private (emit-mint (to principal) (amount uint))
  (print {event: "mint", to: to, amount: amount})
)

(define-private (emit-burn (from principal) (amount uint))
  (print {event: "burn", from: from, amount: amount})
)

;; Authorization functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-minter)
  (default-to false (map-get? authorized-minters tx-sender))
)


;; Utility functions
(define-private (get-balance-or-zero (account principal))
  (default-to u0 (map-get? token-balances account))
)

(define-private (safe-add (a uint) (b uint))
  (let ((result (+ a b)))
    (asserts! (>= result a) ERR_INVALID_AMOUNT)
    (ok result)
  )
)

(define-private (safe-sub (a uint) (b uint))
  (if (>= a b)
    (ok (- a b))
    ERR_INSUFFICIENT_BALANCE
  )
)

(define-private (safe-mul (a uint) (b uint))
  (let ((result (* a b)))
    (asserts! (or (is-eq a u0) (is-eq (/ result a) b)) ERR_INVALID_AMOUNT)
    (ok result)
  )
)

;; Core token functions
(define-read-only (get-name)
  (ok TOKEN_NAME)
)

(define-read-only (get-symbol)
  (ok TOKEN_SYMBOL)
)

(define-read-only (get-decimals)
  (ok TOKEN_DECIMALS)
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-max-supply)
  (ok TOKEN_MAX_SUPPLY)
)

(define-read-only (get-balance (account principal))
  (ok (get-balance-or-zero account))
)

(define-read-only (get-token-price)
  (ok (var-get token-price))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

;; Transfer function
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_PAUSED)
    (asserts! (is-eq tx-sender sender) ERR_NOT_AUTHORIZED)
    (asserts! (not (is-eq sender recipient)) ERR_SELF_TRANSFER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (let ((sender-balance (get-balance-or-zero sender)))
      (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update balances
      (map-set token-balances sender (- sender-balance amount))
      (map-set token-balances recipient (+ (get-balance-or-zero recipient) amount))
      
      ;; Emit transfer event
      (emit-transfer sender recipient amount)
      (ok true)
    )
  )
)

;; Mint tokens (admin only)
(define-public (mint-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_PAUSED)
    (asserts! (or (is-owner) (is-authorized-minter)) ERR_OWNER_ONLY)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (let ((new-total-supply (+ (var-get total-supply) amount)))
      (asserts! (<= new-total-supply TOKEN_MAX_SUPPLY) ERR_INVALID_AMOUNT)
      
      ;; Update state
      (var-set total-supply new-total-supply)
      (map-set token-balances recipient (+ (get-balance-or-zero recipient) amount))
      
      ;; Emit mint event
      (emit-mint recipient amount)
      (ok true)
    )
  )
)

;; Burn tokens
(define-public (burn-tokens (amount uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (let ((sender-balance (get-balance-or-zero tx-sender)))
      (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update state
      (var-set total-supply (- (var-get total-supply) amount))
      (map-set token-balances tx-sender (- sender-balance amount))
      
      ;; Emit burn event
      (emit-burn tx-sender amount)
      (ok true)
    )
  )
)

;; Purchase tokens with STX
(define-public (purchase-tokens (token-amount uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_PAUSED)
    (asserts! (> token-amount u0) ERR_INVALID_AMOUNT)
    
    (let ((stx-cost (try! (safe-mul token-amount (var-get token-price)))))
      ;; Transfer STX from buyer to contract
      (try! (stx-transfer? stx-cost tx-sender (as-contract tx-sender)))
      
      ;; Mint tokens to buyer
      (try! (mint-tokens token-amount tx-sender))
      
      ;; Update treasury
      (var-set treasury-balance (+ (var-get treasury-balance) stx-cost))
      
      (ok token-amount)
    )
  )
)

;; Admin functions
(define-public (set-token-price (new-price uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (> new-price u0) ERR_INVALID_PRICE)
    (var-set token-price new-price)
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (add-authorized-minter (minter principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-set authorized-minters minter true)
    (ok true)
  )
)

(define-public (remove-authorized-minter (minter principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-delete authorized-minters minter)
    (ok true)
  )
)

(define-public (withdraw-treasury (amount uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_BALANCE)
    
    ;; Transfer STX to owner
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    
    ;; Update treasury balance
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    
    (ok amount)
  )
)

;; Emergency admin transfer (for special cases)
(define-public (admin-transfer (amount uint) (from principal) (to principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq from to)) ERR_SELF_TRANSFER)
    
    (let ((from-balance (get-balance-or-zero from)))
      (asserts! (>= from-balance amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update balances
      (map-set token-balances from (- from-balance amount))
      (map-set token-balances to (+ (get-balance-or-zero to) amount))
      
      ;; Emit transfer event
      (emit-transfer from to amount)
      (ok true)
    )
  )
)

;; Initialize contract with initial token allocation
(define-public (initialize-contract)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (is-eq (var-get total-supply) u0) ERR_NOT_AUTHORIZED) ;; Only run once
    
    ;; Mint initial supply to contract owner
    (try! (mint-tokens u100000000000 CONTRACT_OWNER)) ;; 100,000 tokens
    
    (ok true)
  )
)

;; title: fit-token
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

