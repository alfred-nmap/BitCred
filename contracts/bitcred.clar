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