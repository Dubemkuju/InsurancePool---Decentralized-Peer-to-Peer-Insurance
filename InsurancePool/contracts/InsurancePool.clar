;; InsurancePool - Decentralized Peer-to-Peer Insurance
;; Community-driven insurance with risk pooling and democratic claim voting

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-already-claimed (err u103))
(define-constant err-claim-rejected (err u104))
(define-constant err-policy-expired (err u105))
(define-constant err-already-voted (err u106))

(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var pool-balance uint u0)
(define-data-var total-premiums-collected uint u0)
(define-data-var total-claims-paid uint u0)

(define-map policies
  uint
  {
    holder: principal,
    policy-type: (string-ascii 32),
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    expiry-block: uint,
    active: bool,
    claims-filed: uint
  }
)

(define-map claims
  uint
  {
    policy-id: uint,
    claimant: principal,
    amount-requested: uint,
    description: (string-ascii 256),
    evidence-hash: (string-ascii 64),
    status: (string-ascii 16),
    votes-for: uint,
    votes-against: uint,
    filed-at: uint,
    resolved-at: (optional uint)
  }
)

(define-map claim-votes
  {claim-id: uint, voter: principal}
  {
    vote: bool,
    voting-power: uint,
    voted-at: uint
  }
)

(define-map pool-contributors
  principal
  {
    total-contributed: uint,
    total-earned: uint,
    active-policies: uint,
    claims-voted: uint
  }
)

(define-public (purchase-policy
    (policy-type (string-ascii 32))
    (coverage-amount uint)
    (premium-amount uint)
    (duration-blocks uint))
  (let ((policy-id (var-get next-policy-id)))
    (asserts! (> coverage-amount u0) err-insufficient-funds)
    (asserts! (> premium-amount u0) err-insufficient-funds)

    (map-set policies policy-id {
      holder: tx-sender,
      policy-type: policy-type,
      coverage-amount: coverage-amount,
      premium-paid: premium-amount,
      start-block: block-height,
      expiry-block: (+ block-height duration-blocks),
      active: true,
      claims-filed: u0
    })

    (var-set next-policy-id (+ policy-id u1))
    (var-set pool-balance (+ (var-get pool-balance) premium-amount))
    (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium-amount))

    (let ((contributor (default-to
          {total-contributed: u0, total-earned: u0, active-policies: u0, claims-voted: u0}
          (map-get? pool-contributors tx-sender))))
      (map-set pool-contributors tx-sender
        (merge contributor {
          total-contributed: (+ (get total-contributed contributor) premium-amount),
          active-policies: (+ (get active-policies contributor) u1)
        }))
    )

    (print {event: "policy-purchased", policy-id: policy-id, holder: tx-sender, coverage: coverage-amount})
    (ok policy-id)
  )
)

(define-public (file-claim
    (policy-id uint)
    (amount-requested uint)
    (description (string-ascii 256))
    (evidence-hash (string-ascii 64)))
  (let (
    (policy (unwrap! (map-get? policies policy-id) err-not-found))
    (claim-id (var-get next-claim-id))
  )
    (asserts! (is-eq (get holder policy) tx-sender) err-owner-only)
    (asserts! (get active policy) err-policy-expired)
    (asserts! (>= (get expiry-block policy) block-height) err-policy-expired)
    (asserts! (<= amount-requested (get coverage-amount policy)) err-insufficient-funds)

    (map-set claims claim-id {
      policy-id: policy-id,
      claimant: tx-sender,
      amount-requested: amount-requested,
      description: description,
      evidence-hash: evidence-hash,
      status: "pending",
      votes-for: u0,
      votes-against: u0,
      filed-at: block-height,
      resolved-at: none
    })

    (map-set policies policy-id
      (merge policy {claims-filed: (+ (get claims-filed policy) u1)}))

    (var-set next-claim-id (+ claim-id u1))

    (print {event: "claim-filed", claim-id: claim-id, policy-id: policy-id, amount: amount-requested})
    (ok claim-id)
  )
)

(define-public (vote-on-claim (claim-id uint) (vote-for bool))
  (let (
    (claim (unwrap! (map-get? claims claim-id) err-not-found))
    (contributor (unwrap! (map-get? pool-contributors tx-sender) err-not-found))
    (voting-power (get total-contributed contributor))
  )
    (asserts! (is-eq (get status claim) "pending") err-already-claimed)
    (asserts! (is-none (map-get? claim-votes {claim-id: claim-id, voter: tx-sender})) err-already-voted)
    (asserts! (> voting-power u0) err-insufficient-funds)

    (map-set claim-votes {claim-id: claim-id, voter: tx-sender} {
      vote: vote-for,
      voting-power: voting-power,
      voted-at: block-height
    })

    (map-set claims claim-id
      (merge claim {
        votes-for: (if vote-for (+ (get votes-for claim) voting-power) (get votes-for claim)),
        votes-against: (if vote-for (get votes-against claim) (+ (get votes-against claim) voting-power))
      }))

    (map-set pool-contributors tx-sender
      (merge contributor {claims-voted: (+ (get claims-voted contributor) u1)}))

    (print {event: "claim-voted", claim-id: claim-id, voter: tx-sender, vote: vote-for})
    (ok true)
  )
)

(define-public (resolve-claim (claim-id uint))
  (let (
    (claim (unwrap! (map-get? claims claim-id) err-not-found))
    (policy (unwrap! (map-get? policies (get policy-id claim)) err-not-found))
    (total-votes (+ (get votes-for claim) (get votes-against claim)))
    (approval-threshold (/ (* total-votes u66) u100))
  )
    (asserts! (is-eq (get status claim) "pending") err-already-claimed)
    (asserts! (> total-votes u0) err-insufficient-funds)

    (if (>= (get votes-for claim) approval-threshold)
      (begin
        (map-set claims claim-id
          (merge claim {
            status: "approved",
            resolved-at: (some block-height)
          }))

        (var-set pool-balance (- (var-get pool-balance) (get amount-requested claim)))
        (var-set total-claims-paid (+ (var-get total-claims-paid) (get amount-requested claim)))

        (print {event: "claim-approved", claim-id: claim-id, amount: (get amount-requested claim)})
        (ok true)
      )
      (begin
        (map-set claims claim-id
          (merge claim {
            status: "rejected",
            resolved-at: (some block-height)
          }))

        (print {event: "claim-rejected", claim-id: claim-id})
        (ok false)
      )
    )
  )
)

(define-public (cancel-policy (policy-id uint))
  (let ((policy (unwrap! (map-get? policies policy-id) err-not-found)))
    (asserts! (is-eq (get holder policy) tx-sender) err-owner-only)
    (asserts! (get active policy) err-policy-expired)

    (map-set policies policy-id (merge policy {active: false}))

    (print {event: "policy-cancelled", policy-id: policy-id})
    (ok true)
  )
)

(define-read-only (get-policy (policy-id uint))
  (map-get? policies policy-id)
)

(define-read-only (get-claim (claim-id uint))
  (map-get? claims claim-id)
)

(define-read-only (get-contributor (contributor principal))
  (map-get? pool-contributors contributor)
)

(define-read-only (get-pool-stats)
  (ok {
    pool-balance: (var-get pool-balance),
    total-premiums: (var-get total-premiums-collected),
    total-claims-paid: (var-get total-claims-paid)
  })
)

(define-read-only (get-vote (claim-id uint) (voter principal))
  (map-get? claim-votes {claim-id: claim-id, voter: voter})
)
