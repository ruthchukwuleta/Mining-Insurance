;; Mining Operations Insurance Smart Contract
;; Provides automated insurance coverage for mining operations including equipment protection,
;; risk assessment, premium calculations, claims processing, and payout automation.
;; Supports multiple risk levels, monthly premium payments, and authorized claim assessment.

;; Contract owner and error constants
(define-constant contract-owner-address tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-POLICY-NOT-FOUND (err u101))
(define-constant ERR-POLICY-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-CONTRACT-FUNDS (err u103))
(define-constant ERR-POLICY-EXPIRED (err u104))
(define-constant ERR-POLICY-NOT-ACTIVE (err u105))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u106))
(define-constant ERR-INVALID-CLAIM-DATA (err u107))
(define-constant ERR-PREMIUM-PAYMENT-OVERDUE (err u108))
(define-constant ERR-INVALID-AMOUNT-PROVIDED (err u109))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u110))
(define-constant ERR-INVALID-INPUT-DATA (err u111))

;; Contract state variables
(define-data-var next-available-policy-id uint u1)
(define-data-var next-available-claim-id uint u1)
(define-data-var total-contract-balance uint u0)
(define-data-var required-minimum-premium uint u1000000)

;; Insurance policy status options
(define-constant policy-status-active u1)
(define-constant policy-status-expired u2)
(define-constant policy-status-cancelled u3)

;; Insurance claim status options
(define-constant claim-status-pending-review u1)
(define-constant claim-status-approved-for-payout u2)
(define-constant claim-status-rejected-by-assessor u3)
(define-constant claim-status-payment-completed u4)

;; Mining operation risk assessment levels
(define-constant mining-risk-level-low u1)
(define-constant mining-risk-level-medium u2)
(define-constant mining-risk-level-high u3)

;; Insurance policies data structure
(define-map insurance-policy-records
    { insurance-policy-identifier: uint }
    {
        policy-holder-address: principal,
        total-coverage-amount: uint,
        monthly-premium-cost: uint,
        assessed-risk-level: uint,
        coverage-start-block: uint,
        coverage-end-block: uint,
        current-policy-status: uint,
        mining-site-location: (string-ascii 100),
        insured-equipment-value: uint,
        last-premium-payment-block: uint
    }
)

;; Insurance claims data structure
(define-map submitted-insurance-claims
    { insurance-claim-identifier: uint }
    {
        related-policy-identifier: uint,
        claim-submitter-address: principal,
        requested-claim-amount: uint,
        incident-description-text: (string-ascii 500),
        incident-occurrence-block: uint,
        claim-submission-block: uint,
        current-claim-status: uint,
        assigned-claim-assessor: (optional principal),
        approved-payout-amount: uint
    }
)

;; Premium payment history tracking
(define-map premium-payment-history
    { policy-identifier: uint, payment-sequence-number: uint }
    {
        payment-amount-paid: uint,
        payment-processed-block: uint,
        coverage-period-start-block: uint,
        coverage-period-end-block: uint
    }
)

;; Authorized claim assessors registry
(define-map registered-claim-assessors
    { assessor-principal-address: principal }
    { has-assessment-authorization: bool }
)

;; Policy holders and their active policies
(define-map policy-holder-registry
    { holder-principal-address: principal }
    { list-of-active-policies: (list 100 uint) }
)

;; Input validation helper functions
(define-private (validate-string-input (input-text (string-ascii 500)))
    (> (len input-text) u0)
)

(define-private (validate-mining-site-name (site-name (string-ascii 100)))
    (and (> (len site-name) u0) (<= (len site-name) u100))
)

(define-private (validate-policy-id-exists (policy-identifier uint))
    (and (> policy-identifier u0) (< policy-identifier (var-get next-available-policy-id)))
)

(define-private (validate-claim-id-exists (claim-identifier uint))
    (and (> claim-identifier u0) (< claim-identifier (var-get next-available-claim-id)))
)

(define-private (validate-principal-address (user-address principal))
    (not (is-eq user-address (as-contract tx-sender)))
)

;; Premium calculation logic
(define-private (calculate-monthly-premium-cost (coverage-amount uint) (risk-level uint) (coverage-duration uint))
    (let
        (
            (base-premium-rate (/ coverage-amount u100))
            (risk-adjustment-multiplier 
                (if (is-eq risk-level mining-risk-level-low) u1
                (if (is-eq risk-level mining-risk-level-medium) u2 u3)))
            (duration-in-blocks coverage-duration)
        )
        (* base-premium-rate (* risk-adjustment-multiplier (/ duration-in-blocks u2100)))
    )
)

;; Policy status verification
(define-private (verify-policy-is-currently-active (policy-identifier uint))
    (match (map-get? insurance-policy-records { insurance-policy-identifier: policy-identifier })
        policy-information 
        (and 
            (is-eq (get current-policy-status policy-information) policy-status-active)
            (< block-height (get coverage-end-block policy-information))
        )
        false
    )
)

;; Premium payment status verification
(define-private (verify-premium-payments-current (policy-identifier uint))
    (match (map-get? insurance-policy-records { insurance-policy-identifier: policy-identifier })
        policy-information
        (let
            (
                (approximate-blocks-per-month u4320)
                (last-payment-block (get last-premium-payment-block policy-information))
                (payment-grace-period-blocks u1440)
            )
            (< (- block-height last-payment-block) (+ approximate-blocks-per-month payment-grace-period-blocks))
        )
        false
    )
)

;; Add policy to holder's list
(define-private (register-policy-with-holder (holder-address principal) (policy-identifier uint))
    (let
        (
            (existing-policy-list 
                (default-to 
                    (list) 
                    (get list-of-active-policies (map-get? policy-holder-registry { holder-principal-address: holder-address }))
                )
            )
            (updated-policy-list (unwrap! (as-max-len? (append existing-policy-list policy-identifier) u100) (err u999)))
        )
        (begin
            (map-set policy-holder-registry 
                { holder-principal-address: holder-address }
                { list-of-active-policies: updated-policy-list }
            )
            (ok true)
        )
    )
)

;; Create new mining insurance policy
(define-public (create-mining-insurance-policy 
    (desired-coverage-amount uint) 
    (operation-risk-level uint) 
    (coverage-duration-blocks uint) 
    (mining-site-name (string-ascii 100))
    (equipment-total-value uint)
)
    (let
        (
            (validated-site-name mining-site-name)
            (new-policy-identifier (var-get next-available-policy-id))
            (calculated-premium (calculate-monthly-premium-cost desired-coverage-amount operation-risk-level coverage-duration-blocks))
            (coverage-start-block block-height)
            (coverage-end-block (+ block-height coverage-duration-blocks))
        )
        (asserts! (> desired-coverage-amount u0) ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (>= equipment-total-value u0) ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (>= calculated-premium (var-get required-minimum-premium)) ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (or (is-eq operation-risk-level mining-risk-level-low) 
                     (or (is-eq operation-risk-level mining-risk-level-medium) (is-eq operation-risk-level mining-risk-level-high))) 
                 ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (validate-mining-site-name validated-site-name) ERR-INVALID-INPUT-DATA)
        (asserts! (> coverage-duration-blocks u0) ERR-INVALID-AMOUNT-PROVIDED)
        
        (try! (stx-transfer? calculated-premium tx-sender (as-contract tx-sender)))
        
        (map-set insurance-policy-records
            { insurance-policy-identifier: new-policy-identifier }
            {
                policy-holder-address: tx-sender,
                total-coverage-amount: desired-coverage-amount,
                monthly-premium-cost: calculated-premium,
                assessed-risk-level: operation-risk-level,
                coverage-start-block: coverage-start-block,
                coverage-end-block: coverage-end-block,
                current-policy-status: policy-status-active,
                mining-site-location: validated-site-name,
                insured-equipment-value: equipment-total-value,
                last-premium-payment-block: block-height
            }
        )
        
        (try! (register-policy-with-holder tx-sender new-policy-identifier))
        
        (var-set total-contract-balance (+ (var-get total-contract-balance) calculated-premium))
        (var-set next-available-policy-id (+ new-policy-identifier u1))
        
        (ok new-policy-identifier)
    )
)

;; Process monthly premium payment
(define-public (process-monthly-premium-payment (policy-identifier uint))
    (let
        (
            (validated-policy-identifier policy-identifier)
        )
        (asserts! (validate-policy-id-exists validated-policy-identifier) ERR-INVALID-INPUT-DATA)
        
        (match (map-get? insurance-policy-records { insurance-policy-identifier: validated-policy-identifier })
            policy-information
            (let
                (
                    (premium-amount (get monthly-premium-cost policy-information))
                    (policy-holder (get policy-holder-address policy-information))
                )
                (asserts! (is-eq tx-sender policy-holder) ERR-UNAUTHORIZED-ACCESS)
                (asserts! (is-eq (get current-policy-status policy-information) policy-status-active) ERR-POLICY-NOT-ACTIVE)
                (asserts! (< block-height (get coverage-end-block policy-information)) ERR-POLICY-EXPIRED)
                
                (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
                
                (map-set insurance-policy-records
                    { insurance-policy-identifier: validated-policy-identifier }
                    (merge policy-information { last-premium-payment-block: block-height })
                )
                
                (var-set total-contract-balance (+ (var-get total-contract-balance) premium-amount))
                
                (ok true)
            )
            ERR-POLICY-NOT-FOUND
        )
    )
)

;; Submit insurance claim for damages
(define-public (submit-insurance-claim-request 
    (policy-identifier uint) 
    (requested-claim-amount uint) 
    (incident-description (string-ascii 500))
    (incident-block-number uint)
)
    (let
        (
            (validated-policy-identifier policy-identifier)
            (validated-incident-description incident-description)
            (new-claim-identifier (var-get next-available-claim-id))
        )
        (asserts! (validate-policy-id-exists validated-policy-identifier) ERR-INVALID-INPUT-DATA)
        (asserts! (validate-string-input validated-incident-description) ERR-INVALID-INPUT-DATA)
        (asserts! (> requested-claim-amount u0) ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (<= incident-block-number block-height) ERR-INVALID-CLAIM-DATA)
        
        (asserts! (is-some (map-get? insurance-policy-records { insurance-policy-identifier: validated-policy-identifier })) ERR-POLICY-NOT-FOUND)
        (asserts! (verify-policy-is-currently-active validated-policy-identifier) ERR-POLICY-NOT-ACTIVE)
        (asserts! (verify-premium-payments-current validated-policy-identifier) ERR-PREMIUM-PAYMENT-OVERDUE)
        
        (let
            (
                (policy-information (unwrap! (map-get? insurance-policy-records { insurance-policy-identifier: validated-policy-identifier }) ERR-POLICY-NOT-FOUND))
            )
            (asserts! (is-eq tx-sender (get policy-holder-address policy-information)) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (<= requested-claim-amount (get total-coverage-amount policy-information)) ERR-INVALID-AMOUNT-PROVIDED)
            (asserts! (>= incident-block-number (get coverage-start-block policy-information)) ERR-INVALID-CLAIM-DATA)
            (asserts! (<= incident-block-number (get coverage-end-block policy-information)) ERR-INVALID-CLAIM-DATA)
            
            (map-set submitted-insurance-claims
                { insurance-claim-identifier: new-claim-identifier }
                {
                    related-policy-identifier: validated-policy-identifier,
                    claim-submitter-address: tx-sender,
                    requested-claim-amount: requested-claim-amount,
                    incident-description-text: validated-incident-description,
                    incident-occurrence-block: incident-block-number,
                    claim-submission-block: block-height,
                    current-claim-status: claim-status-pending-review,
                    assigned-claim-assessor: none,
                    approved-payout-amount: u0
                }
            )
            
            (var-set next-available-claim-id (+ new-claim-identifier u1))
            (ok new-claim-identifier)
        )
    )
)

;; Grant claim assessment authorization
(define-public (grant-claim-assessor-authorization (assessor-address principal))
    (let
        (
            (validated-assessor-address assessor-address)
        )
        (asserts! (is-eq tx-sender contract-owner-address) ERR-OWNER-ONLY)
        (asserts! (validate-principal-address validated-assessor-address) ERR-INVALID-INPUT-DATA)
        
        (map-set registered-claim-assessors { assessor-principal-address: validated-assessor-address } { has-assessment-authorization: true })
        (ok true)
    )
)

;; Process claim assessment decision
(define-public (process-claim-assessment (claim-identifier uint) (assessment-approved bool) (authorized-payout-amount uint))
    (let
        (
            (validated-claim-identifier claim-identifier)
        )
        (asserts! (validate-claim-id-exists validated-claim-identifier) ERR-INVALID-INPUT-DATA)
        (asserts! (>= authorized-payout-amount u0) ERR-INVALID-AMOUNT-PROVIDED)
        
        (match (map-get? submitted-insurance-claims { insurance-claim-identifier: validated-claim-identifier })
            claim-information
            (begin
                (asserts! (default-to false (get has-assessment-authorization (map-get? registered-claim-assessors { assessor-principal-address: tx-sender }))) ERR-UNAUTHORIZED-ACCESS)
                (asserts! (is-eq (get current-claim-status claim-information) claim-status-pending-review) ERR-CLAIM-ALREADY-PROCESSED)
                
                (let
                    (
                        (updated-claim-status (if assessment-approved claim-status-approved-for-payout claim-status-rejected-by-assessor))
                        (final-payout-amount (if assessment-approved authorized-payout-amount u0))
                    )
                    (asserts! (<= authorized-payout-amount (get requested-claim-amount claim-information)) ERR-INVALID-AMOUNT-PROVIDED)
                    
                    (map-set submitted-insurance-claims
                        { insurance-claim-identifier: validated-claim-identifier }
                        (merge claim-information {
                            current-claim-status: updated-claim-status,
                            assigned-claim-assessor: (some tx-sender),
                            approved-payout-amount: final-payout-amount
                        })
                    )
                    
                    (if (and assessment-approved (> final-payout-amount u0))
                        (execute-approved-claim-payout validated-claim-identifier)
                        (ok true)
                    )
                )
            )
            ERR-POLICY-NOT-FOUND
        )
    )
)

;; Execute payout for approved claims
(define-private (execute-approved-claim-payout (claim-identifier uint))
    (match (map-get? submitted-insurance-claims { insurance-claim-identifier: claim-identifier })
        claim-information
        (begin
            (asserts! (is-eq (get current-claim-status claim-information) claim-status-approved-for-payout) ERR-INVALID-CLAIM-DATA)
            (asserts! (>= (var-get total-contract-balance) (get approved-payout-amount claim-information)) ERR-INSUFFICIENT-CONTRACT-FUNDS)
            
            (try! (as-contract (stx-transfer? (get approved-payout-amount claim-information) tx-sender (get claim-submitter-address claim-information))))
            
            (map-set submitted-insurance-claims
                { insurance-claim-identifier: claim-identifier }
                (merge claim-information { current-claim-status: claim-status-payment-completed })
            )
            
            (var-set total-contract-balance (- (var-get total-contract-balance) (get approved-payout-amount claim-information)))
            
            (ok true)
        )
        ERR-POLICY-NOT-FOUND
    )
)

;; Cancel active insurance policy
(define-public (cancel-active-insurance-policy (policy-identifier uint))
    (let
        (
            (validated-policy-identifier policy-identifier)
        )
        (asserts! (validate-policy-id-exists validated-policy-identifier) ERR-INVALID-INPUT-DATA)
        
        (match (map-get? insurance-policy-records { insurance-policy-identifier: validated-policy-identifier })
            policy-information
            (begin
                (asserts! (is-eq tx-sender (get policy-holder-address policy-information)) ERR-UNAUTHORIZED-ACCESS)
                (asserts! (is-eq (get current-policy-status policy-information) policy-status-active) ERR-POLICY-NOT-ACTIVE)
                
                (map-set insurance-policy-records
                    { insurance-policy-identifier: validated-policy-identifier }
                    (merge policy-information { current-policy-status: policy-status-cancelled })
                )
                
                (ok true)
            )
            ERR-POLICY-NOT-FOUND
        )
    )
)

;; Retrieve specific policy information
(define-read-only (get-insurance-policy-details (policy-identifier uint))
    (map-get? insurance-policy-records { insurance-policy-identifier: policy-identifier })
)

;; Retrieve specific claim information
(define-read-only (get-insurance-claim-details (claim-identifier uint))
    (map-get? submitted-insurance-claims { insurance-claim-identifier: claim-identifier })
)

;; Get policy holder's active policies
(define-read-only (get-policy-holder-active-policies (holder-address principal))
    (get list-of-active-policies (map-get? policy-holder-registry { holder-principal-address: holder-address }))
)

;; Verify assessor authorization status
(define-read-only (verify-assessor-authorization-status (assessor-address principal))
    (default-to false (get has-assessment-authorization (map-get? registered-claim-assessors { assessor-principal-address: assessor-address })))
)

;; Get current contract balance
(define-read-only (get-total-contract-balance)
    (var-get total-contract-balance)
)

;; Get next available policy ID
(define-read-only (get-next-policy-identifier)
    (var-get next-available-policy-id)
)

;; Get next available claim ID
(define-read-only (get-next-claim-identifier)
    (var-get next-available-claim-id)
)

;; Verify policy validity and premium status
(define-read-only (verify-policy-validity-status (policy-identifier uint))
    (let
        (
            (validated-policy-identifier policy-identifier)
        )
        (and (verify-policy-is-currently-active validated-policy-identifier) (verify-premium-payments-current validated-policy-identifier))
    )
)

;; Calculate premium quote for coverage
(define-read-only (calculate-premium-quote (coverage-amount uint) (risk-level uint) (duration-blocks uint))
    (calculate-monthly-premium-cost coverage-amount risk-level duration-blocks)
)

;; Withdraw contract funds (owner only)
(define-public (withdraw-contract-funds (withdrawal-amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner-address) ERR-OWNER-ONLY)
        (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT-PROVIDED)
        (asserts! (<= withdrawal-amount (var-get total-contract-balance)) ERR-INSUFFICIENT-CONTRACT-FUNDS)
        
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender contract-owner-address)))
        (var-set total-contract-balance (- (var-get total-contract-balance) withdrawal-amount))
        
        (ok withdrawal-amount)
    )
)

;; Update minimum premium requirement
(define-public (update-minimum-premium-requirement (new-minimum-amount uint))
    (let
        (
            (validated-minimum-amount new-minimum-amount)
        )
        (asserts! (is-eq tx-sender contract-owner-address) ERR-OWNER-ONLY)
        (asserts! (> validated-minimum-amount u0) ERR-INVALID-AMOUNT-PROVIDED)
        
        (var-set required-minimum-premium validated-minimum-amount)
        (ok true)
    )
)