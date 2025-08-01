;; Title: BitCred - Bitcoin-Native Reputation Protocol
;;
;; Summary: 
;; A revolutionary Bitcoin Layer-2 protocol that transforms digital 
;; interactions through verifiable reputation mechanics built on 
;; Stacks blockchain infrastructure.
;;
;; Description:
;; BitCred establishes the first comprehensive reputation economy 
;; native to Bitcoin's ecosystem. By leveraging Stacks' smart contract 
;; capabilities, this protocol creates immutable credential systems 
;; where reputation becomes programmable money. Users earn credibility 
;; through verified actions, building portable trust scores that unlock 
;; economic opportunities across Bitcoin-powered applications.

;; PROTOCOL CONSTANTS & CONFIGURATION

;; Error Codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMETERS (err u101))
(define-constant ERR-IDENTITY-EXISTS (err u102))
(define-constant ERR-IDENTITY-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u104))
(define-constant ERR-MAX-REPUTATION-REACHED (err u105))
(define-constant ERR-INSUFFICIENT-STAKE (err u106))
(define-constant ERR-COOLDOWN-ACTIVE (err u107))
(define-constant ERR-INVALID-ATTESTATION (err u108))
(define-constant ERR-GOVERNANCE-ONLY (err u109))
(define-constant ERR-PAUSED (err u110))
(define-constant ERR-INVALID-STRING (err u111))
(define-constant ERR-INVALID-DURATION (err u112))

;; Protocol Configuration
(define-constant MAX-REPUTATION-SCORE u10000)
(define-constant MIN-REPUTATION-SCORE u0)
(define-constant BOOTSTRAP-REPUTATION u100)
(define-constant DECAY-BLOCKS u144) ;; ~24 hours in blocks
(define-constant MAX-DECAY-RATE u20) ;; Maximum 20% decay
(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX in microSTX
(define-constant COOLDOWN-BLOCKS u6) ;; ~1 hour cooldown
(define-constant MAX-PROPOSAL-DURATION u2016) ;; ~2 weeks max
(define-constant MIN-PROPOSAL-DURATION u144) ;; ~1 day min
(define-constant MAX-ATTESTATION-DURATION u14400) ;; ~100 days max

;; Contract owner for governance
(define-constant CONTRACT-OWNER tx-sender)

;; Allowed attestation types (whitelist approach) - matching (string-ascii 30)
(define-constant VALID-ATTESTATION-TYPES (list 
  "peer-review" "code-audit" "transaction-verify" "dispute-resolve" 
  "community-help" "security-report" "bug-report" "improvement"
))

;; Allowed action types for proposals - matching (string-ascii 30)
(define-constant VALID-PROPOSAL-ACTIONS (list
  "update-multiplier" "add-action-type" "change-governance" 
  "emergency-pause" "protocol-upgrade" "fee-adjustment"
))

;; DATA STRUCTURES

;; Identity Registry
(define-map identities
  { owner: principal }
  {
    did: (string-ascii 50),
    reputation-score: uint,
    weighted-score: uint,
    stake-amount: uint,
    created-at: uint,
    last-updated: uint,
    last-decay: uint,
    activity-count: uint,
    verification-level: uint, ;; 0=basic, 1=verified, 2=premium
  }
)

;; Reputation Actions with Metadata
(define-map reputation-actions
  { action-type: (string-ascii 50) }
  { 
    base-multiplier: uint,
    max-daily-applications: uint,
    verification-required: bool,
    enabled: bool
  }
)

;; Daily Activity Tracking (Sybil Resistance)
(define-map daily-activities
  { owner: principal, day: uint, action-type: (string-ascii 50) }
  { count: uint }
)

;; Cross-Application Attestations
(define-map attestations
  { attester: principal, target: principal }
  {
    reputation-impact: int, ;; Can be negative
    attestation-type: (string-ascii 30),
    created-at: uint,
    expires-at: uint,
  }
)

;; Governance Proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    action-type: (string-ascii 30),
    target-value: uint,
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    expires-at: uint,
    executed: bool,
  }
)

;; Governance Votes
(define-map votes
  { proposal-id: uint, voter: principal }
  { 
    vote: bool, ;; true=for, false=against
    weight: uint,
    cast-at: uint
  }
)

;; Protocol State
(define-data-var protocol-paused bool false)
(define-data-var proposal-counter uint u0)
(define-data-var total-staked uint u0)

;; SECURITY VALIDATION FUNCTIONS

;; Validate string input for malicious content
(define-private (is-valid-string (input (string-ascii 500)))
  (and
    (> (len input) u0)
    (<= (len input) u500)
    ;; Check for basic ASCII printable characters (32-126)
    ;; This is a simplified check - in production, you'd want more robust validation
    (not (is-eq (element-at input u0) (some " "))) ;; No leading spaces
  )
)

;; Validate attestation type against known patterns
(define-private (is-valid-attestation-type (att-type (string-ascii 30)))
  (or
    (is-eq att-type "peer-review")
    (is-eq att-type "code-audit")
    (is-eq att-type "transaction-verify")
    (is-eq att-type "dispute-resolve")
    (is-eq att-type "community-help")
    (is-eq att-type "security-report")
    (is-eq att-type "bug-report")
    (is-eq att-type "improvement")
  )
)

;; Validate proposal action type
(define-private (is-valid-proposal-action (action (string-ascii 30)))
  (or
    (is-eq action "update-multiplier")
    (is-eq action "add-action-type")
    (is-eq action "change-governance")
    (is-eq action "emergency-pause")
    (is-eq action "protocol-upgrade")
    (is-eq action "fee-adjustment")
  )
)

;; Validate duration parameters
(define-private (is-valid-duration (duration uint) (max-duration uint))
  (and
    (> duration u0)
    (<= duration max-duration)
  )
)

;; Validate numerical ranges
(define-private (is-valid-range (value uint) (min-val uint) (max-val uint))
  (and
    (>= value min-val)
    (<= value max-val)
  )
)

;; PRIVATE UTILITY FUNCTIONS

;; Mathematical utility functions
(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)

(define-private (max (a uint) (b uint))
  (if (>= a b) a b)
)

(define-private (abs (n int))
  (if (>= n 0) (to-uint n) (to-uint (- 0 n)))
)

;; Authorization Check
(define-private (is-authorized-user (owner principal))
  (and
    (is-some (map-get? identities { owner: owner }))
    (is-eq owner tx-sender)
    (not (var-get protocol-paused))
  )
)