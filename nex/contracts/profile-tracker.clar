;; Cross-Chain Identity Layer Contract
;; A unified identity system for Stacks ecosystem with cross-chain capabilities

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-IDENTITY-EXISTS (err u101))
(define-constant ERR-IDENTITY-NOT-FOUND (err u102))
(define-constant ERR-INVALID-SIGNATURE (err u103))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u104))
(define-constant ERR-ATTESTATION-EXISTS (err u105))
(define-constant ERR-INVALID-CHAIN (err u106))
(define-constant ERR-SELF-ATTESTATION (err u107))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-REPUTATION u0)
(define-constant MAX-REPUTATION u10000)
(define-constant ATTESTATION-WEIGHT u100)
(define-constant ACTIVITY-WEIGHT u50)

;; Supported chains
(define-constant CHAIN-ETHEREUM u1)
(define-constant CHAIN-SOLANA u2)
(define-constant CHAIN-COSMOS u3)
(define-constant CHAIN-BITCOIN u4)
(define-constant CHAIN-POLYGON u5)

;; Data structures
(define-map identities
    { stacks-address: principal }
    {
        did: (string-ascii 256),
        reputation-score: uint,
        created-at: uint,
        last-updated: uint,
        is-verified: bool,
        metadata-hash: (optional (buff 32))
    }
)

(define-map cross-chain-addresses
    { primary-stacks: principal, chain-id: uint }
    {
        external-address: (string-ascii 128),
        verified: bool,
        verified-at: uint,
        proof-hash: (buff 32)
    }
)

(define-map social-graph
    { from-address: principal, to-address: principal }
    {
        connection-type: uint, ;; 1=follow, 2=trust, 3=verify
        strength: uint,        ;; 1-100
        created-at: uint
    }
)

(define-map attestations
    { attester: principal, subject: principal, claim-type: uint }
    {
        claim-data: (string-ascii 512),
        confidence: uint,      ;; 1-100
        created-at: uint,
        expires-at: (optional uint)
    }
)

(define-map reputation-factors
    { address: principal }
    {
        transaction-count: uint,
        contract-deployments: uint,
        social-attestations: uint,
        cross-chain-verifications: uint,
        age-bonus: uint,
        penalty-points: uint
    }
)

;; Global counters
(define-data-var total-identities uint u0)
(define-data-var total-attestations uint u0)

;; Admin functions
(define-data-var contract-admin principal CONTRACT-OWNER)

(define-read-only (get-admin)
    (var-get contract-admin)
)

(define-public (set-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)

;; Identity Management Functions

(define-public (create-identity (did (string-ascii 256)) (metadata-hash (optional (buff 32))))
    (let (
        (existing-identity (map-get? identities { stacks-address: tx-sender }))
    )
        (asserts! (is-none existing-identity) ERR-IDENTITY-EXISTS)
        (map-set identities
            { stacks-address: tx-sender }
            {
                did: did,
                reputation-score: u100, ;; Starting reputation
                created-at: block-height,
                last-updated: block-height,
                is-verified: false,
                metadata-hash: metadata-hash
            }
        )
        (map-set reputation-factors
            { address: tx-sender }
            {
                transaction-count: u1,
                contract-deployments: u0,
                social-attestations: u0,
                cross-chain-verifications: u0,
                age-bonus: u0,
                penalty-points: u0
            }
        )
        (var-set total-identities (+ (var-get total-identities) u1))
        (ok true)
    )
)

(define-public (update-identity-metadata (metadata-hash (buff 32)))
    (let (
        (identity (unwrap! (map-get? identities { stacks-address: tx-sender }) ERR-IDENTITY-NOT-FOUND))
    )
        (map-set identities
            { stacks-address: tx-sender }
            (merge identity {
                metadata-hash: (some metadata-hash),
                last-updated: block-height
            })
        )
        (ok true)
    )
)

;; Cross-chain address linking
(define-public (link-external-address 
    (chain-id uint) 
    (external-address (string-ascii 128)) 
    (proof-hash (buff 32)))
    (let (
        (identity (unwrap! (map-get? identities { stacks-address: tx-sender }) ERR-IDENTITY-NOT-FOUND))
    )
        (asserts! (or (is-eq chain-id CHAIN-ETHEREUM)
                     (is-eq chain-id CHAIN-SOLANA)
                     (is-eq chain-id CHAIN-COSMOS)
                     (is-eq chain-id CHAIN-BITCOIN)
                     (is-eq chain-id CHAIN-POLYGON)) ERR-INVALID-CHAIN)
        
        (map-set cross-chain-addresses
            { primary-stacks: tx-sender, chain-id: chain-id }
            {
                external-address: external-address,
                verified: false,
                verified-at: block-height,
                proof-hash: proof-hash
            }
        )
        (ok true)
    )
)

(define-public (verify-external-address (user principal) (chain-id uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
        (let (
            (existing-link (unwrap! (map-get? cross-chain-addresses 
                { primary-stacks: user, chain-id: chain-id }) ERR-IDENTITY-NOT-FOUND))
            (rep-factors (default-to 
                { transaction-count: u0, contract-deployments: u0, social-attestations: u0, 
                  cross-chain-verifications: u0, age-bonus: u0, penalty-points: u0 }
                (map-get? reputation-factors { address: user })))
        )
            (map-set cross-chain-addresses
                { primary-stacks: user, chain-id: chain-id }
                (merge existing-link { verified: true, verified-at: block-height })
            )
            ;; Update reputation factors
            (map-set reputation-factors
                { address: user }
                (merge rep-factors { 
                    cross-chain-verifications: (+ (get cross-chain-verifications rep-factors) u1) 
                })
            )
            (try! (update-reputation-score user))
            (ok true)
        )
    )
)

;; Social Graph Functions
(define-public (add-connection (to-address principal) (connection-type uint) (strength uint))
    (let (
        (from-identity (unwrap! (map-get? identities { stacks-address: tx-sender }) ERR-IDENTITY-NOT-FOUND))
        (to-identity (unwrap! (map-get? identities { stacks-address: to-address }) ERR-IDENTITY-NOT-FOUND))
    )
        (asserts! (not (is-eq tx-sender to-address)) ERR-SELF-ATTESTATION)
        (asserts! (and (>= connection-type u1) (<= connection-type u3)) ERR-NOT-AUTHORIZED)
        (asserts! (and (>= strength u1) (<= strength u100)) ERR-NOT-AUTHORIZED)
        
        (map-set social-graph
            { from-address: tx-sender, to-address: to-address }
            {
                connection-type: connection-type,
                strength: strength,
                created-at: block-height
            }
        )
        (ok true)
    )
)

;; Attestation System
(define-public (create-attestation 
    (subject principal) 
    (claim-type uint) 
    (claim-data (string-ascii 512)) 
    (confidence uint)
    (expires-at (optional uint)))
    (let (
        (attester-identity (unwrap! (map-get? identities { stacks-address: tx-sender }) ERR-IDENTITY-NOT-FOUND))
        (subject-identity (unwrap! (map-get? identities { stacks-address: subject }) ERR-IDENTITY-NOT-FOUND))
        (existing-attestation (map-get? attestations 
            { attester: tx-sender, subject: subject, claim-type: claim-type }))
    )
        (asserts! (not (is-eq tx-sender subject)) ERR-SELF-ATTESTATION)
        (asserts! (is-none existing-attestation) ERR-ATTESTATION-EXISTS)
        (asserts! (and (>= confidence u1) (<= confidence u100)) ERR-NOT-AUTHORIZED)
        (asserts! (>= (get reputation-score attester-identity) u500) ERR-INSUFFICIENT-REPUTATION)
        
        (map-set attestations
            { attester: tx-sender, subject: subject, claim-type: claim-type }
            {
                claim-data: claim-data,
                confidence: confidence,
                created-at: block-height,
                expires-at: expires-at
            }
        )
        
        ;; Update subject's reputation factors
        (let (
            (subject-factors (default-to 
                { transaction-count: u0, contract-deployments: u0, social-attestations: u0, 
                  cross-chain-verifications: u0, age-bonus: u0, penalty-points: u0 }
                (map-get? reputation-factors { address: subject })))
        )
            (map-set reputation-factors
                { address: subject }
                (merge subject-factors { 
                    social-attestations: (+ (get social-attestations subject-factors) u1) 
                })
            )
            (try! (update-reputation-score subject))
        )
        
        (var-set total-attestations (+ (var-get total-attestations) u1))
        (ok true)
    )
)

;; Reputation calculation
(define-private (calculate-reputation (address principal))
    (match (map-get? identities { stacks-address: address })
        identity (let (
            (factors (default-to 
                { transaction-count: u0, contract-deployments: u0, social-attestations: u0, 
                  cross-chain-verifications: u0, age-bonus: u0, penalty-points: u0 }
                (map-get? reputation-factors { address: address })))
            (age-bonus (/ (- block-height (get created-at identity)) u1000))
            (base-score u100)
            (transaction-bonus (* (get transaction-count factors) u5))
            (deployment-bonus (* (get contract-deployments factors) u200))
            (attestation-bonus (* (get social-attestations factors) ATTESTATION-WEIGHT))
            (cross-chain-bonus (* (get cross-chain-verifications factors) u300))
            (penalties (* (get penalty-points factors) u50))
            (total-score (+ base-score transaction-bonus deployment-bonus 
                           attestation-bonus cross-chain-bonus age-bonus))
        )
            (if (> total-score penalties)
                (let ((calculated-score (- total-score penalties)))
                    (if (> calculated-score MAX-REPUTATION)
                        MAX-REPUTATION
                        calculated-score
                    )
                )
                MIN-REPUTATION
            )
        )
        u0 ;; Return 0 if identity not found
    )
)

(define-private (update-reputation-score (address principal))
    (let (
        (identity (unwrap! (map-get? identities { stacks-address: address }) ERR-IDENTITY-NOT-FOUND))
        (new-score (calculate-reputation address))
    )
        (map-set identities
            { stacks-address: address }
            (merge identity {
                reputation-score: new-score,
                last-updated: block-height
            })
        )
        (ok new-score)
    )
)

;; Read-only functions
(define-read-only (get-identity (address principal))
    (map-get? identities { stacks-address: address })
)

(define-read-only (get-cross-chain-address (address principal) (chain-id uint))
    (map-get? cross-chain-addresses { primary-stacks: address, chain-id: chain-id })
)

(define-read-only (get-connection (from-address principal) (to-address principal))
    (map-get? social-graph { from-address: from-address, to-address: to-address })
)

(define-read-only (get-attestation (attester principal) (subject principal) (claim-type uint))
    (map-get? attestations { attester: attester, subject: subject, claim-type: claim-type })
)

(define-read-only (get-reputation-factors (address principal))
    (map-get? reputation-factors { address: address })
)

(define-read-only (get-reputation-score (address principal))
    (match (map-get? identities { stacks-address: address })
        identity (some (get reputation-score identity))
        none
    )
)

(define-read-only (is-verified-identity (address principal))
    (match (map-get? identities { stacks-address: address })
        identity (get is-verified identity)
        false
    )
)

(define-read-only (get-total-identities)
    (var-get total-identities)
)

(define-read-only (get-total-attestations)
    (var-get total-attestations)
)

;; Verification functions for admin
(define-public (verify-identity (address principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
        (let (
            (identity (unwrap! (map-get? identities { stacks-address: address }) ERR-IDENTITY-NOT-FOUND))
        )
            (map-set identities
                { stacks-address: address }
                (merge identity { is-verified: true, last-updated: block-height })
            )
            (ok true)
        )
    )
)

;; Activity tracking (called by other contracts or off-chain)
(define-public (record-activity (user principal) (activity-type uint))
    (let (
        (factors (default-to 
            { transaction-count: u0, contract-deployments: u0, social-attestations: u0, 
              cross-chain-verifications: u0, age-bonus: u0, penalty-points: u0 }
            (map-get? reputation-factors { address: user })))
    )
        (if (is-eq activity-type u1) ;; Transaction
            (map-set reputation-factors
                { address: user }
                (merge factors { transaction-count: (+ (get transaction-count factors) u1) })
            )
            (if (is-eq activity-type u2) ;; Contract deployment
                (map-set reputation-factors
                    { address: user }
                    (merge factors { contract-deployments: (+ (get contract-deployments factors) u1) })
                )
                true ;; Default case - no action needed
            )
        )
        (try! (update-reputation-score user))
        (ok true)
    )
)
