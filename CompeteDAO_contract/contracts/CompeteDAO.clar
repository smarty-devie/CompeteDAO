;; title: CompeteDAO
;; version: 1.0.0
;; summary: Player community governance contract for server regulation voting and competition organization
;; description: Features stakes escrow, permission-based voting, and automated reward distribution

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROPOSAL (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-INSUFFICIENT-STAKE (err u104))
(define-constant ERR-NO-STAKE-FOUND (err u105))
(define-constant ERR-PROPOSAL-NOT-ENDED (err u106))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u107))
(define-constant ERR-INVALID-COMPETITION (err u108))
(define-constant ERR-COMPETITION-ENDED (err u109))
(define-constant ERR-NOT-PARTICIPANT (err u110))
(define-constant ERR-ALREADY-REGISTERED (err u111))
(define-constant ERR-REWARD-ALREADY-CLAIMED (err u112))

(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX in micro-STX
(define-constant PROPOSAL-DURATION u1440) ;; ~10 days in blocks (144 blocks/day)

;; data vars
;;
(define-data-var proposal-nonce uint u0)
(define-data-var competition-nonce uint u0)

;; data maps
;;

;; Player stakes for voting power
(define-map player-stakes
    principal
    {
        amount: uint,
        locked-until: uint
    }
)

;; Proposals for server regulation and governance
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        start-block: uint,
        end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        executed: bool,
        proposal-type: (string-ascii 20)
    }
)

;; Track votes per proposal
(define-map proposal-votes
    {proposal-id: uint, voter: principal}
    {vote: bool, weight: uint}
)

;; Competition structure
(define-map competitions
    uint
    {
        organizer: principal,
        name: (string-ascii 100),
        description: (string-utf8 500),
        entry-fee: uint,
        prize-pool: uint,
        start-block: uint,
        end-block: uint,
        max-participants: uint,
        participant-count: uint,
        finalized: bool
    }
)

;; Competition participants
(define-map competition-participants
    {competition-id: uint, participant: principal}
    {
        registered-at: uint,
        score: uint,
        rank: uint,
        reward-claimed: bool
    }
)

;; Permissions for proposal creation
(define-map governance-permissions
    principal
    bool
)

;; public functions
;;

;; Stake tokens to gain voting power
(define-public (stake-tokens (amount uint))
    (let
        (
            (current-stake (default-to {amount: u0, locked-until: u0} (map-get? player-stakes tx-sender)))
        )
        (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (ok (map-set player-stakes tx-sender
            {
                amount: (+ (get amount current-stake) amount),
                locked-until: (+ stacks-block-height PROPOSAL-DURATION)
            }
        ))
    )
)

;; Unstake tokens after lock period
(define-public (unstake-tokens (amount uint))
    (let
        (
            (stake (unwrap! (map-get? player-stakes tx-sender) ERR-NO-STAKE-FOUND))
        )
        (asserts! (<= (get locked-until stake) stacks-block-height) ERR-INSUFFICIENT-STAKE)
        (asserts! (<= amount (get amount stake)) ERR-INSUFFICIENT-STAKE)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (if (is-eq amount (get amount stake))
            (ok (map-delete player-stakes tx-sender))
            (ok (map-set player-stakes tx-sender
                {
                    amount: (- (get amount stake) amount),
                    locked-until: (get locked-until stake)
                }
            ))
        )
    )
)

;; Create a governance proposal (requires permission)
(define-public (create-proposal (title (string-ascii 100)) (description (string-utf8 500)) (proposal-type (string-ascii 20)))
    (let
        (
            (proposal-id (var-get proposal-nonce))
            (has-permission (default-to false (map-get? governance-permissions tx-sender)))
            (stake (map-get? player-stakes tx-sender))
        )
        (asserts! (or has-permission (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (asserts! (is-some stake) ERR-INSUFFICIENT-STAKE)
        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                title: title,
                description: description,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height PROPOSAL-DURATION),
                yes-votes: u0,
                no-votes: u0,
                executed: false,
                proposal-type: proposal-type
            }
        )
        (var-set proposal-nonce (+ proposal-id u1))
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-yes bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-INVALID-PROPOSAL))
            (stake (unwrap! (map-get? player-stakes tx-sender) ERR-INSUFFICIENT-STAKE))
            (voting-power (get amount stake))
        )
        (asserts! (< stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
        (asserts! (is-none (map-get? proposal-votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)

        (map-set proposal-votes {proposal-id: proposal-id, voter: tx-sender}
            {vote: vote-yes, weight: voting-power}
        )

        (map-set proposals proposal-id
            (merge proposal
                {
                    yes-votes: (if vote-yes (+ (get yes-votes proposal) voting-power) (get yes-votes proposal)),
                    no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) voting-power))
                }
            )
        )
        (ok true)
    )
)

;; Execute a proposal after voting period
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-INVALID-PROPOSAL))
        )
        (asserts! (>= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-NOT-ENDED)
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-ALREADY-EXECUTED)
        (asserts! (> (get yes-votes proposal) (get no-votes proposal)) ERR-NOT-AUTHORIZED)

        (map-set proposals proposal-id (merge proposal {executed: true}))
        (ok true)
    )
)

;; Create a competition
(define-public (create-competition
    (name (string-ascii 100))
    (description (string-utf8 500))
    (entry-fee uint)
    (duration uint)
    (max-participants uint))
    (let
        (
            (competition-id (var-get competition-nonce))
        )
        (map-set competitions competition-id
            {
                organizer: tx-sender,
                name: name,
                description: description,
                entry-fee: entry-fee,
                prize-pool: u0,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration),
                max-participants: max-participants,
                participant-count: u0,
                finalized: false
            }
        )
        (var-set competition-nonce (+ competition-id u1))
        (ok competition-id)
    )
)

;; Register for a competition
(define-public (register-for-competition (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-INVALID-COMPETITION))
        )
        (asserts! (< stacks-block-height (get end-block competition)) ERR-COMPETITION-ENDED)
        (asserts! (< (get participant-count competition) (get max-participants competition)) ERR-INVALID-COMPETITION)
        (asserts! (is-none (map-get? competition-participants {competition-id: competition-id, participant: tx-sender})) ERR-ALREADY-REGISTERED)

        ;; Transfer entry fee to contract
        (if (> (get entry-fee competition) u0)
            (try! (stx-transfer? (get entry-fee competition) tx-sender (as-contract tx-sender)))
            true
        )

        (map-set competition-participants {competition-id: competition-id, participant: tx-sender}
            {
                registered-at: stacks-block-height,
                score: u0,
                rank: u0,
                reward-claimed: false
            }
        )

        (map-set competitions competition-id
            (merge competition
                {
                    participant-count: (+ (get participant-count competition) u1),
                    prize-pool: (+ (get prize-pool competition) (get entry-fee competition))
                }
            )
        )
        (ok true)
    )
)

;; Update participant score (competition organizer only)
(define-public (update-participant-score (competition-id uint) (participant principal) (score uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-INVALID-COMPETITION))
            (participant-data (unwrap! (map-get? competition-participants {competition-id: competition-id, participant: participant}) ERR-NOT-PARTICIPANT))
        )
        (asserts! (is-eq tx-sender (get organizer competition)) ERR-NOT-AUTHORIZED)
        (map-set competition-participants {competition-id: competition-id, participant: participant}
            (merge participant-data {score: score})
        )
        (ok true)
    )
)

;; Finalize competition and set rankings (organizer only)
(define-public (finalize-competition (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-INVALID-COMPETITION))
        )
        (asserts! (is-eq tx-sender (get organizer competition)) ERR-NOT-AUTHORIZED)
        (asserts! (>= stacks-block-height (get end-block competition)) ERR-PROPOSAL-NOT-ENDED)
        (map-set competitions competition-id (merge competition {finalized: true}))
        (ok true)
    )
)

;; Claim competition reward
(define-public (claim-competition-reward (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-INVALID-COMPETITION))
            (participant-data (unwrap! (map-get? competition-participants {competition-id: competition-id, participant: tx-sender}) ERR-NOT-PARTICIPANT))
            (rank (get rank participant-data))
            (prize-pool (get prize-pool competition))
        )
        (asserts! (get finalized competition) ERR-PROPOSAL-NOT-ENDED)
        (asserts! (not (get reward-claimed participant-data)) ERR-REWARD-ALREADY-CLAIMED)
        (asserts! (> rank u0) ERR-NOT-AUTHORIZED)

        ;; Calculate reward based on rank (simplified distribution)
        (let
            (
                (reward (if (is-eq rank u1)
                    (/ (* prize-pool u50) u100) ;; 50% for 1st place
                    (if (is-eq rank u2)
                        (/ (* prize-pool u30) u100) ;; 30% for 2nd place
                        (if (is-eq rank u3)
                            (/ (* prize-pool u20) u100) ;; 20% for 3rd place
                            u0
                        )
                    )
                ))
            )
            (if (> reward u0)
                (try! (as-contract (stx-transfer? reward tx-sender tx-sender)))
                true
            )
            (map-set competition-participants {competition-id: competition-id, participant: tx-sender}
                (merge participant-data {reward-claimed: true})
            )
            (ok reward)
        )
    )
)

;; Grant governance permissions (contract owner only)
(define-public (grant-governance-permission (user principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set governance-permissions user true))
    )
)

;; Revoke governance permissions (contract owner only)
(define-public (revoke-governance-permission (user principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-delete governance-permissions user))
    )
)

;; Update participant rank (organizer only)
(define-public (update-participant-rank (competition-id uint) (participant principal) (rank uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-INVALID-COMPETITION))
            (participant-data (unwrap! (map-get? competition-participants {competition-id: competition-id, participant: participant}) ERR-NOT-PARTICIPANT))
        )
        (asserts! (is-eq tx-sender (get organizer competition)) ERR-NOT-AUTHORIZED)
        (map-set competition-participants {competition-id: competition-id, participant: participant}
            (merge participant-data {rank: rank})
        )
        (ok true)
    )
)

;; read only functions
;;

;; Get player stake
(define-read-only (get-player-stake (player principal))
    (map-get? player-stakes player)
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? proposal-votes {proposal-id: proposal-id, voter: voter})
)

;; Get competition details
(define-read-only (get-competition (competition-id uint))
    (map-get? competitions competition-id)
)

;; Get participant details
(define-read-only (get-participant (competition-id uint) (participant principal))
    (map-get? competition-participants {competition-id: competition-id, participant: participant})
)

;; Check governance permission
(define-read-only (has-governance-permission (user principal))
    (default-to false (map-get? governance-permissions user))
)

;; Get current proposal nonce
(define-read-only (get-proposal-nonce)
    (var-get proposal-nonce)
)

;; Get current competition nonce
(define-read-only (get-competition-nonce)
    (var-get competition-nonce)
)

;; private functions
;;
