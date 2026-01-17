;; title: CrisisDAO
;; version: 1.0.0
;; summary: Emergency response governance contract for rapid crisis decision-making
;; description: Enables time-weighted voting and expedited execution for disaster coordination

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-VOTING-ENDED (err u105))
(define-constant ERR-VOTING-NOT-ENDED (err u106))
(define-constant ERR-NOT-PASSED (err u107))
(define-constant ERR-ALREADY-EXECUTED (err u108))
(define-constant ERR-INVALID-CRISIS-LEVEL (err u109))
(define-constant ERR-INSUFFICIENT-STAKE (err u110))
(define-constant ERR-ZERO-AMOUNT (err u111))
(define-constant ERR-UNSTAKE-LOCKED (err u112))
(define-constant ERR-CRISIS-NOT-ACTIVE (err u113))
(define-constant ERR-CRISIS-ACTIVE (err u114))

;; Crisis levels (1=Low, 2=Medium, 3=High, 4=Critical)
(define-constant CRISIS-LEVEL-LOW u1)
(define-constant CRISIS-LEVEL-MEDIUM u2)
(define-constant CRISIS-LEVEL-HIGH u3)
(define-constant CRISIS-LEVEL-CRITICAL u4)

;; Voting durations based on crisis level (in blocks, ~10 min per block)
(define-constant VOTING-DURATION-LOW u144)       ;; ~24 hours
(define-constant VOTING-DURATION-MEDIUM u72)     ;; ~12 hours
(define-constant VOTING-DURATION-HIGH u36)       ;; ~6 hours
(define-constant VOTING-DURATION-CRITICAL u6)    ;; ~1 hour

;; Quorum percentages (basis points, 10000 = 100%)
(define-constant QUORUM-NORMAL u2000)            ;; 20% quorum normally
(define-constant QUORUM-CRISIS u1000)            ;; 10% quorum during crisis

;; Approval threshold (basis points)
(define-constant APPROVAL-THRESHOLD u5100)       ;; 51% approval needed

;; Minimum stake to create proposals
(define-constant MIN-PROPOSAL-STAKE u1000000)    ;; 1 STX minimum

;; Time weight multiplier cap (max 3x voting power)
(define-constant MAX-TIME-WEIGHT u300)           ;; 300% = 3x

;; Blocks per weight unit (~30 days)
(define-constant BLOCKS-PER-WEIGHT-UNIT u4320)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Proposal counter
(define-data-var proposal-count uint u0)

;; Global crisis state
(define-data-var active-crisis-level uint u0)
(define-data-var crisis-start-block uint u0)

;; Total staked tokens
(define-data-var total-staked uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Member stakes and registration
(define-map members principal
  {
    staked-amount: uint,
    stake-start-block: uint,
    is-responder: bool
  }
)

;; Proposals
(define-map proposals uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    crisis-level: uint,
    created-at: uint,
    voting-ends-at: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    executed: bool,
    passed: bool,
    action-type: (string-ascii 50)
  }
)

;; Vote records
(define-map votes {proposal-id: uint, voter: principal}
  {
    vote: bool,
    weight: uint,
    voted-at: uint
  }
)

;; Emergency responders (trusted for expedited actions)
(define-map emergency-responders principal bool)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Calculate time-weighted voting power
(define-private (calculate-voting-power (member-data {staked-amount: uint, stake-start-block: uint, is-responder: bool}))
  (let
    (
      (staked-amount (get staked-amount member-data))
      (stake-start (get stake-start-block member-data))
      (blocks-staked (- stacks-block-height stake-start))
      (weight-units (/ blocks-staked BLOCKS-PER-WEIGHT-UNIT))
      ;; Base weight is 100 (1x), add 10% per weight unit, cap at 300 (3x)
      (time-weight (if (> (+ u100 (* weight-units u10)) MAX-TIME-WEIGHT)
                       MAX-TIME-WEIGHT
                       (+ u100 (* weight-units u10))))
    )
    ;; Return weighted voting power
    (/ (* staked-amount time-weight) u100)
  )
)

;; Get voting duration based on crisis level
(define-private (get-voting-duration (crisis-level uint))
  (if (is-eq crisis-level CRISIS-LEVEL-CRITICAL)
      VOTING-DURATION-CRITICAL
      (if (is-eq crisis-level CRISIS-LEVEL-HIGH)
          VOTING-DURATION-HIGH
          (if (is-eq crisis-level CRISIS-LEVEL-MEDIUM)
              VOTING-DURATION-MEDIUM
              VOTING-DURATION-LOW)))
)

;; Get current quorum requirement
(define-private (get-quorum-requirement)
  (if (> (var-get active-crisis-level) u0)
      QUORUM-CRISIS
      QUORUM-NORMAL)
)

;; Check if proposal has passed
(define-private (check-proposal-passed (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) false))
      (votes-for (get votes-for proposal))
      (votes-against (get votes-against proposal))
      (total-votes (+ votes-for votes-against))
      (total-supply (var-get total-staked))
      (quorum (get-quorum-requirement))
    )
    (and
      ;; Check quorum met
      (>= (* total-votes u10000) (* total-supply quorum))
      ;; Check approval threshold met
      (>= (* votes-for u10000) (* total-votes APPROVAL-THRESHOLD))
    )
  )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Stake tokens to become a member
(define-public (stake (amount uint))
  (begin
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (match (map-get? members tx-sender)
      existing-member
        (map-set members tx-sender
          {
            staked-amount: (+ (get staked-amount existing-member) amount),
            stake-start-block: (get stake-start-block existing-member),
            is-responder: (get is-responder existing-member)
          }
        )
      (map-set members tx-sender
        {
          staked-amount: amount,
          stake-start-block: stacks-block-height,
          is-responder: false
        }
      )
    )
    (var-set total-staked (+ (var-get total-staked) amount))
    (ok true)
  )
)

;; Unstake tokens (locked during active crisis for responders)
(define-public (unstake (amount uint))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
      (staked (get staked-amount member-data))
      (is-responder (get is-responder member-data))
    )
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= staked amount) ERR-INSUFFICIENT-STAKE)
    ;; Responders cannot unstake during active crisis
    (asserts! (or (not is-responder) (is-eq (var-get active-crisis-level) u0)) ERR-UNSTAKE-LOCKED)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (if (is-eq staked amount)
        (map-delete members tx-sender)
        (map-set members tx-sender
          {
            staked-amount: (- staked amount),
            stake-start-block: (get stake-start-block member-data),
            is-responder: is-responder
          }
        )
    )
    (var-set total-staked (- (var-get total-staked) amount))
    (ok true)
  )
)

;; Create a proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (crisis-level uint)
    (action-type (string-ascii 50)))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
      (proposal-id (+ (var-get proposal-count) u1))
      (voting-duration (get-voting-duration crisis-level))
    )
    ;; Validate crisis level
    (asserts! (and (>= crisis-level CRISIS-LEVEL-LOW) (<= crisis-level CRISIS-LEVEL-CRITICAL)) ERR-INVALID-CRISIS-LEVEL)
    ;; Check minimum stake
    (asserts! (>= (get staked-amount member-data) MIN-PROPOSAL-STAKE) ERR-INSUFFICIENT-STAKE)

    (map-set proposals proposal-id
      {
        proposer: tx-sender,
        title: title,
        description: description,
        crisis-level: crisis-level,
        created-at: stacks-block-height,
        voting-ends-at: (+ stacks-block-height voting-duration),
        votes-for: u0,
        votes-against: u0,
        total-voters: u0,
        executed: false,
        passed: false,
        action-type: action-type
      }
    )
    (var-set proposal-count proposal-id)
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
      (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-AUTHORIZED))
      (voting-power (calculate-voting-power member-data))
    )
    ;; Check voting period
    (asserts! (<= stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-ENDED)
    ;; Check not already voted
    (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)

    ;; Record vote
    (map-set votes {proposal-id: proposal-id, voter: tx-sender}
      {
        vote: support,
        weight: voting-power,
        voted-at: stacks-block-height
      }
    )

    ;; Update proposal vote counts
    (map-set proposals proposal-id
      (merge proposal
        {
          votes-for: (if support (+ (get votes-for proposal) voting-power) (get votes-for proposal)),
          votes-against: (if support (get votes-against proposal) (+ (get votes-against proposal) voting-power)),
          total-voters: (+ (get total-voters proposal) u1)
        }
      )
    )
    (ok true)
  )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    )
    ;; Check voting has ended
    (asserts! (> stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-NOT-ENDED)
    ;; Check not already executed
    (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)
    ;; Check proposal passed
    (asserts! (check-proposal-passed proposal-id) ERR-NOT-PASSED)

    ;; Mark as executed and passed
    (map-set proposals proposal-id
      (merge proposal
        {
          executed: true,
          passed: true
        }
      )
    )
    (ok true)
  )
)

;; Declare a crisis (only contract owner or emergency responders)
(define-public (declare-crisis (level uint))
  (begin
    (asserts! (or
               (is-eq tx-sender CONTRACT-OWNER)
               (default-to false (map-get? emergency-responders tx-sender)))
             ERR-NOT-AUTHORIZED)
    (asserts! (and (>= level CRISIS-LEVEL-LOW) (<= level CRISIS-LEVEL-CRITICAL)) ERR-INVALID-CRISIS-LEVEL)
    (asserts! (is-eq (var-get active-crisis-level) u0) ERR-CRISIS-ACTIVE)
    (var-set active-crisis-level level)
    (var-set crisis-start-block stacks-block-height)
    (ok true)
  )
)

;; End a crisis
(define-public (end-crisis)
  (begin
    (asserts! (or
               (is-eq tx-sender CONTRACT-OWNER)
               (default-to false (map-get? emergency-responders tx-sender)))
             ERR-NOT-AUTHORIZED)
    (asserts! (> (var-get active-crisis-level) u0) ERR-CRISIS-NOT-ACTIVE)
    (var-set active-crisis-level u0)
    (var-set crisis-start-block u0)
    (ok true)
  )
)

;; Register as emergency responder (requires owner approval)
(define-public (add-emergency-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set emergency-responders responder true)
    (match (map-get? members responder)
      member-data
        (map-set members responder
          (merge member-data {is-responder: true})
        )
      true
    )
    (ok true)
  )
)

;; Remove emergency responder
(define-public (remove-emergency-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-delete emergency-responders responder)
    (match (map-get? members responder)
      member-data
        (map-set members responder
          (merge member-data {is-responder: false})
        )
      true
    )
    (ok true)
  )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get member info
(define-read-only (get-member (member principal))
  (map-get? members member)
)

;; Get member voting power
(define-read-only (get-voting-power (member principal))
  (match (map-get? members member)
    member-data (ok (calculate-voting-power member-data))
    ERR-NOT-AUTHORIZED
  )
)

;; Get vote record
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes {proposal-id: proposal-id, voter: voter})
)

;; Get current crisis level
(define-read-only (get-crisis-level)
  (var-get active-crisis-level)
)

;; Get crisis start block
(define-read-only (get-crisis-start)
  (var-get crisis-start-block)
)

;; Get total staked
(define-read-only (get-total-staked)
  (var-get total-staked)
)

;; Get proposal count
(define-read-only (get-proposal-count)
  (var-get proposal-count)
)

;; Check if address is emergency responder
(define-read-only (is-emergency-responder (address principal))
  (default-to false (map-get? emergency-responders address))
)

;; Check if voting is active for a proposal
(define-read-only (is-voting-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (<= stacks-block-height (get voting-ends-at proposal))
    false
  )
)

;; Get time until voting ends (in blocks)
(define-read-only (get-time-until-voting-ends (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (if (<= stacks-block-height (get voting-ends-at proposal))
          (ok (- (get voting-ends-at proposal) stacks-block-height))
          (ok u0))
    ERR-PROPOSAL-NOT-FOUND
  )
)
