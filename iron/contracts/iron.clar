;; IronLoan - Decentralized Micro-lending Protocol on Stacks
;; Core lending contract with BTC collateral and automated liquidations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-collateral (err u103))
(define-constant err-loan-not-active (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-loan-not-due (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-below-liquidation (err u108))

;; Collateralization ratio (150% = 150)
(define-constant min-collateral-ratio u150)
;; Liquidation threshold (120% = 120)
(define-constant liquidation-threshold u120)
;; Interest rate per block (0.01% = 10 basis points)
(define-constant interest-rate-per-block u10)

;; Data Variables
(define-data-var next-loan-id uint u1)
(define-data-var total-loans-issued uint u0)
(define-data-var total-volume uint u0)

;; Data Maps
(define-map loans
  uint
  {
    borrower: principal,
    lender: principal,
    collateral-amount: uint,
    loan-amount: uint,
    interest-rate: uint,
    start-block: uint,
    duration-blocks: uint,
    is-active: bool,
    is-repaid: bool
  }
)

(define-map user-loan-ids principal (list 50 uint))

(define-map lending-pool
  principal
  {
    available-amount: uint,
    total-lent: uint,
    total-earned: uint
  }
)

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans loan-id)
)

(define-read-only (get-user-loans (user principal))
  (default-to (list) (map-get? user-loan-ids user))
)

(define-read-only (get-lender-pool (lender principal))
  (map-get? lending-pool lender)
)

(define-read-only (calculate-interest (loan-amount uint) (blocks-elapsed uint))
  (let
    (
      (interest (/ (* (* loan-amount interest-rate-per-block) blocks-elapsed) u10000))
    )
    interest
  )
)

(define-read-only (calculate-total-repayment (loan-id uint))
  (match (map-get? loans loan-id)
    loan
    (let
      (
        (blocks-elapsed (- block-height (get start-block loan)))
        (interest (calculate-interest (get loan-amount loan) blocks-elapsed))
      )
      (ok (+ (get loan-amount loan) interest))
    )
    (err err-not-found)
  )
)

(define-read-only (is-undercollateralized (loan-id uint))
  (match (map-get? loans loan-id)
    loan
    (let
      (
        (current-ratio (/ (* (get collateral-amount loan) u100) (get loan-amount loan)))
      )
      (ok (< current-ratio liquidation-threshold))
    )
    (err err-not-found)
  )
)

;; Public functions

;; Lenders deposit STX into the lending pool
(define-public (deposit-to-pool (amount uint))
  (let
    (
      (current-pool (default-to {available-amount: u0, total-lent: u0, total-earned: u0}
                                 (map-get? lending-pool tx-sender)))
    )
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set lending-pool tx-sender
      {
        available-amount: (+ (get available-amount current-pool) amount),
        total-lent: (get total-lent current-pool),
        total-earned: (get total-earned current-pool)
      }
    )
    (ok true)
  )
)

;; Borrowers request a loan with collateral
(define-public (request-loan (collateral-amount uint) (loan-amount uint) (duration-blocks uint) (lender principal))
  (let
    (
      (loan-id (var-get next-loan-id))
      (collateral-ratio (/ (* collateral-amount u100) loan-amount))
      (lender-pool (unwrap! (map-get? lending-pool lender) err-not-found))
      (user-loans (default-to (list) (map-get? user-loan-ids tx-sender)))
    )
    ;; Check collateral ratio
    (asserts! (>= collateral-ratio min-collateral-ratio) err-insufficient-collateral)
    ;; Check lender has sufficient funds
    (asserts! (>= (get available-amount lender-pool) loan-amount) err-insufficient-funds)
    
    ;; Transfer collateral from borrower to contract
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
    
    ;; Transfer loan amount from contract (lender pool) to borrower
    (try! (as-contract (stx-transfer? loan-amount tx-sender tx-sender)))
    
    ;; Create loan record
    (map-set loans loan-id
      {
        borrower: tx-sender,
        lender: lender,
        collateral-amount: collateral-amount,
        loan-amount: loan-amount,
        interest-rate: interest-rate-per-block,
        start-block: block-height,
        duration-blocks: duration-blocks,
        is-active: true,
        is-repaid: false
      }
    )
    
    ;; Update lender pool
    (map-set lending-pool lender
      {
        available-amount: (- (get available-amount lender-pool) loan-amount),
        total-lent: (+ (get total-lent lender-pool) loan-amount),
        total-earned: (get total-earned lender-pool)
      }
    )
    
    ;; Update user loan tracking
    (map-set user-loan-ids tx-sender (unwrap-panic (as-max-len? (append user-loans loan-id) u50)))
    
    ;; Update global stats
    (var-set next-loan-id (+ loan-id u1))
    (var-set total-loans-issued (+ (var-get total-loans-issued) u1))
    (var-set total-volume (+ (var-get total-volume) loan-amount))
    
    (ok loan-id)
  )
)

;; Borrower repays loan with interest
(define-public (repay-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (repayment-amount (unwrap! (calculate-total-repayment loan-id) err-not-found))
      (interest (- repayment-amount (get loan-amount loan)))
      (lender-pool (unwrap! (map-get? lending-pool (get lender loan)) err-not-found))
    )
    ;; Verify loan is active and caller is borrower
    (asserts! (get is-active loan) err-loan-not-active)
    (asserts! (is-eq tx-sender (get borrower loan)) err-unauthorized)
    
    ;; Transfer repayment from borrower to contract
    (try! (stx-transfer? repayment-amount tx-sender (as-contract tx-sender)))
    
    ;; Return collateral to borrower
    (try! (as-contract (stx-transfer? (get collateral-amount loan) tx-sender (get borrower loan))))
    
    ;; Update loan status
    (map-set loans loan-id (merge loan {is-active: false, is-repaid: true}))
    
    ;; Update lender pool
    (map-set lending-pool (get lender loan)
      {
        available-amount: (+ (get available-amount lender-pool) repayment-amount),
        total-lent: (get total-lent lender-pool),
        total-earned: (+ (get total-earned lender-pool) interest)
      }
    )
    
    (ok repayment-amount)
  )
)

;; Liquidate undercollateralized loan
(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (is-underwater (unwrap! (is-undercollateralized loan-id) err-not-found))
      (lender-pool (unwrap! (map-get? lending-pool (get lender loan)) err-not-found))
    )
    ;; Verify loan is active and undercollateralized
    (asserts! (get is-active loan) err-loan-not-active)
    (asserts! is-underwater err-below-liquidation)
    
    ;; Transfer collateral to lender
    (try! (as-contract (stx-transfer? (get collateral-amount loan) tx-sender (get lender loan))))
    
    ;; Update loan status
    (map-set loans loan-id (merge loan {is-active: false, is-repaid: false}))
    
    ;; Update lender pool (they get collateral, lose the loan amount)
    (map-set lending-pool (get lender loan)
      {
        available-amount: (get available-amount lender-pool),
        total-lent: (- (get total-lent lender-pool) (get loan-amount loan)),
        total-earned: (get total-earned lender-pool)
      }
    )
    
    (ok true)
  )
)

;; Withdraw from lending pool
(define-public (withdraw-from-pool (amount uint))
  (let
    (
      (lender-pool (unwrap! (map-get? lending-pool tx-sender) err-not-found))
    )
    ;; Check sufficient available funds
    (asserts! (>= (get available-amount lender-pool) amount) err-insufficient-funds)
    
    ;; Transfer STX from contract to lender
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    ;; Update pool
    (map-set lending-pool tx-sender
      {
        available-amount: (- (get available-amount lender-pool) amount),
        total-lent: (get total-lent lender-pool),
        total-earned: (get total-earned lender-pool)
      }
    )
    
    (ok true)
  )
)

;; Get protocol stats
(define-read-only (get-protocol-stats)
  {
    total-loans: (var-get total-loans-issued),
    total-volume: (var-get total-volume),
    next-loan-id: (var-get next-loan-id)
  }
)