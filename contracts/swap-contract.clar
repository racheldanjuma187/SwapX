;; SwapX - Tokenized Asset Swap Contract
;; A decentralized platform for direct peer-to-peer tokenized asset exchanges

;; ========================================
;; CONSTANTS AND ERROR CODES
;; ========================================

;; Error codes
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-asset (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-proposal-not-found (err u104))
(define-constant err-proposal-expired (err u105))
(define-constant err-already-accepted (err u106))
(define-constant err-invalid-swap (err u107))
(define-constant err-self-swap (err u108))
(define-constant err-proposal-not-pending (err u109))
(define-constant err-invalid-amount (err u110))

;; Constants
(define-constant contract-owner tx-sender)
(define-constant max-proposals-per-user u10)
(define-constant default-proposal-expiry u144) ;; ~24 hours in blocks
(define-constant min-asset-amount u1)
(define-constant max-platform-fee u1000) ;; 10% max fee (in basis points)

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Platform state
(define-data-var platform-fee uint u100) ;; 1% default fee (in basis points)
(define-data-var next-asset-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var total-fees-collected uint u0)
(define-data-var admin-address principal contract-owner)

;; ========================================
;; DATA MAPS
;; ========================================

;; Asset registry
(define-map assets
    { asset-id: uint }
    {
        owner: principal,
        asset-type: (string-ascii 64),
        amount: uint,
        metadata: (string-ascii 256),
        status: (string-ascii 32),
        created-at: uint
    }
)

;; User asset balances
(define-map user-assets
    { owner: principal, asset-id: uint }
    { balance: uint }
)

;; Asset ownership tracking
(define-map asset-owners
    { owner: principal }
    { asset-ids: (list 100 uint), count: uint }
)

;; Swap proposals
(define-map swap-proposals
    { proposal-id: uint }
    {
        proposer: principal,
        offered-asset-id: uint,
        offered-amount: uint,
        requested-asset-type: (string-ascii 64),
        requested-amount: uint,
        counterparty: (optional principal),
        status: (string-ascii 32),
        created-at: uint,
        expires-at: uint
    }
)

;; User proposal tracking
(define-map user-proposals
    { user: principal }
    { proposal-ids: (list 10 uint), count: uint }
)

;; Escrow balances
(define-map escrow-balances
    { user: principal, asset-id: uint }
    { amount: uint }
)

;; Platform statistics
(define-map platform-stats
    { key: (string-ascii 32) }
    { value: uint }
)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Check if caller is admin
(define-private (is-admin (caller principal))
    (is-eq caller (var-get admin-address))
)

;; Check if asset exists
(define-private (asset-exists (asset-id uint))
    (is-some (map-get? assets { asset-id: asset-id }))
)

;; Check if proposal exists
(define-private (proposal-exists (proposal-id uint))
    (is-some (map-get? swap-proposals { proposal-id: proposal-id }))
)

;; Check if proposal is expired
(define-private (is-proposal-expired (expires-at uint))
    (> stacks-block-height expires-at)
)

;; Calculate platform fee
(define-private (calculate-fee (amount uint))
    (/ (* amount (var-get platform-fee)) u10000)
)

;; Update user asset list
(define-private (add-asset-to-user (owner principal) (asset-id uint))
    (let
        (
            (current-assets (default-to { asset-ids: (list), count: u0 } 
                                       (map-get? asset-owners { owner: owner })))
            (new-list (unwrap! (as-max-len? 
                                 (append (get asset-ids current-assets) asset-id) 
                                 u100) 
                               (err u999)))
        )
        (map-set asset-owners
            { owner: owner }
            { asset-ids: new-list, count: (+ (get count current-assets) u1) }
        )
        (ok true)
    )
)

;; Update user proposals list
(define-private (add-proposal-to-user (user principal) (proposal-id uint))
    (let
        (
            (current-proposals (default-to { proposal-ids: (list), count: u0 } 
                                         (map-get? user-proposals { user: user })))
            (new-list (unwrap! (as-max-len? 
                                 (append (get proposal-ids current-proposals) proposal-id) 
                                 u10) 
                               (err u999)))
        )
        (map-set user-proposals
            { user: user }
            { proposal-ids: new-list, count: (+ (get count current-proposals) u1) }
        )
        (ok true)
    )
)

;; Transfer asset between users
(define-private (transfer-asset (asset-id uint) (from principal) (to principal) (amount uint))
    (let
        (
            (from-balance (default-to u0 
                                    (get balance (map-get? user-assets { owner: from, asset-id: asset-id }))))
            (to-balance (default-to u0 
                                  (get balance (map-get? user-assets { owner: to, asset-id: asset-id }))))
        )
        (asserts! (>= from-balance amount) err-insufficient-balance)
        
        ;; Update balances
        (map-set user-assets
            { owner: from, asset-id: asset-id }
            { balance: (- from-balance amount) }
        )
        
        (map-set user-assets
            { owner: to, asset-id: asset-id }
            { balance: (+ to-balance amount) }
        )
        
        (ok true)
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Register a new tokenized asset
(define-public (register-asset (asset-type (string-ascii 64)) (amount uint) (metadata (string-ascii 256)))
    (let
        (
            (asset-id (var-get next-asset-id))
            (caller tx-sender)
        )
        ;; Validate inputs
        (asserts! (>= amount min-asset-amount) err-invalid-amount)
        (asserts! (> (len asset-type) u0) err-invalid-asset)
        
        ;; Create asset record
        (map-set assets
            { asset-id: asset-id }
            {
                owner: caller,
                asset-type: asset-type,
                amount: amount,
                metadata: metadata,
                status: "active",
                created-at: stacks-block-height
            }
        )
        
        ;; Set user balance
        (map-set user-assets
            { owner: caller, asset-id: asset-id }
            { balance: amount }
        )
        
        ;; Update user's asset list
        (try! (add-asset-to-user caller asset-id))
        
        ;; Increment next asset ID
        (var-set next-asset-id (+ asset-id u1))
        
        ;; Update platform stats
        (map-set platform-stats
            { key: "total-assets" }
            { value: (+ (default-to u0 (get value (map-get? platform-stats { key: "total-assets" }))) u1) }
        )
        
        (ok asset-id)
    )
)

;; Create a new swap proposal
(define-public (create-swap-proposal (offered-asset-id uint) (offered-amount uint) 
                                   (requested-asset-type (string-ascii 64)) (requested-amount uint))
    (let
        (
            (proposal-id (var-get next-proposal-id))
            (caller tx-sender)
            (user-balance (default-to u0 
                                    (get balance (map-get? user-assets { owner: caller, asset-id: offered-asset-id }))))
            (user-proposal-count (default-to u0 
                                           (get count (map-get? user-proposals { user: caller }))))
        )
        ;; Validate inputs
        (asserts! (asset-exists offered-asset-id) err-invalid-asset)
        (asserts! (>= user-balance offered-amount) err-insufficient-balance)
        (asserts! (> offered-amount u0) err-invalid-amount)
        (asserts! (> requested-amount u0) err-invalid-amount)
        (asserts! (< user-proposal-count max-proposals-per-user) err-not-authorized)
        
        ;; Move offered assets to escrow
        (let
            (
                (current-escrow (default-to u0 
                                          (get amount (map-get? escrow-balances { user: caller, asset-id: offered-asset-id }))))
            )
            (map-set user-assets
                { owner: caller, asset-id: offered-asset-id }
                { balance: (- user-balance offered-amount) }
            )
            
            (map-set escrow-balances
                { user: caller, asset-id: offered-asset-id }
                { amount: (+ current-escrow offered-amount) }
            )
        )
        
        ;; Create proposal
        (map-set swap-proposals
            { proposal-id: proposal-id }
            {
                proposer: caller,
                offered-asset-id: offered-asset-id,
                offered-amount: offered-amount,
                requested-asset-type: requested-asset-type,
                requested-amount: requested-amount,
                counterparty: none,
                status: "pending",
                created-at: stacks-block-height,
                expires-at: (+ stacks-block-height default-proposal-expiry)
            }
        )
        
        ;; Update user's proposal list
        (try! (add-proposal-to-user caller proposal-id))
        
        ;; Increment next proposal ID
        (var-set next-proposal-id (+ proposal-id u1))
        
        ;; Update platform stats
        (map-set platform-stats
            { key: "total-proposals" }
            { value: (+ (default-to u0 (get value (map-get? platform-stats { key: "total-proposals" }))) u1) }
        )
        
        (ok proposal-id)
    )
)

;; Accept a swap proposal
(define-public (accept-swap-proposal (proposal-id uint) (asset-id uint))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? swap-proposals { proposal-id: proposal-id }) err-proposal-not-found))
            (caller-balance (default-to u0 
                                      (get balance (map-get? user-assets { owner: caller, asset-id: asset-id }))))
        )
        ;; Validate proposal
        (asserts! (is-eq (get status proposal) "pending") err-proposal-not-pending)
        (asserts! (not (is-proposal-expired (get expires-at proposal))) err-proposal-expired)
        (asserts! (not (is-eq caller (get proposer proposal))) err-self-swap)
        
        ;; Validate asset compatibility
        (let
            (
                (offered-asset (unwrap! (map-get? assets { asset-id: asset-id }) err-invalid-asset))
            )
            (asserts! (is-eq (get asset-type offered-asset) (get requested-asset-type proposal)) err-invalid-swap)
            (asserts! (>= caller-balance (get requested-amount proposal)) err-insufficient-balance)
        )
        
        ;; Update proposal status
        (map-set swap-proposals
            { proposal-id: proposal-id }
            (merge proposal {
                counterparty: (some caller),
                status: "accepted"
            })
        )
        
        ;; Execute the swap immediately
        (try! (execute-swap-internal proposal-id caller asset-id))
        
        (ok true)
    )
)

;; Execute swap (internal function)
(define-private (execute-swap-internal (proposal-id uint) (counterparty principal) (counterparty-asset-id uint))
    (let
        (
            (proposal (unwrap! (map-get? swap-proposals { proposal-id: proposal-id }) err-proposal-not-found))
            (proposer (get proposer proposal))
            (offered-asset-id (get offered-asset-id proposal))
            (offered-amount (get offered-amount proposal))
            (requested-amount (get requested-amount proposal))
            (fee-amount (calculate-fee offered-amount))
            (net-amount (- offered-amount fee-amount))
        )
        ;; Transfer assets
        (try! (transfer-asset counterparty-asset-id counterparty proposer requested-amount))
        
        ;; Transfer from escrow to counterparty (minus fee)
        (let
            (
                (proposer-escrow (default-to u0 
                                           (get amount (map-get? escrow-balances { user: proposer, asset-id: offered-asset-id }))))
                (counterparty-balance (default-to u0 
                                                (get balance (map-get? user-assets { owner: counterparty, asset-id: offered-asset-id }))))
            )
            ;; Update escrow
            (map-set escrow-balances
                { user: proposer, asset-id: offered-asset-id }
                { amount: (- proposer-escrow offered-amount) }
            )
            
            ;; Transfer to counterparty
            (map-set user-assets
                { owner: counterparty, asset-id: offered-asset-id }
                { balance: (+ counterparty-balance net-amount) }
            )
        )
        
        ;; Collect platform fee
        (var-set total-fees-collected (+ (var-get total-fees-collected) fee-amount))
        
        ;; Update proposal status
        (map-set swap-proposals
            { proposal-id: proposal-id }
            (merge proposal { status: "completed" })
        )
        
        ;; Update platform stats
        (map-set platform-stats
            { key: "completed-swaps" }
            { value: (+ (default-to u0 (get value (map-get? platform-stats { key: "completed-swaps" }))) u1) }
        )
        
        (ok true)
    )
)

;; Cancel a swap proposal
(define-public (cancel-swap-proposal (proposal-id uint))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? swap-proposals { proposal-id: proposal-id }) err-proposal-not-found))
        )
        ;; Validate authorization
        (asserts! (is-eq caller (get proposer proposal)) err-not-authorized)
        (asserts! (is-eq (get status proposal) "pending") err-proposal-not-pending)
        
        ;; Return assets from escrow
        (let
            (
                (asset-id (get offered-asset-id proposal))
                (amount (get offered-amount proposal))
                (current-balance (default-to u0 
                                            (get balance (map-get? user-assets { owner: caller, asset-id: asset-id }))))
                (current-escrow (default-to u0 
                                          (get amount (map-get? escrow-balances { user: caller, asset-id: asset-id }))))
            )
            (map-set user-assets
                { owner: caller, asset-id: asset-id }
                { balance: (+ current-balance amount) }
            )
            
            (map-set escrow-balances
                { user: caller, asset-id: asset-id }
                { amount: (- current-escrow amount) }
            )
        )
        
        ;; Update proposal status
        (map-set swap-proposals
            { proposal-id: proposal-id }
            (merge proposal { status: "cancelled" })
        )
        
        (ok true)
    )
)

;; Withdraw available assets
(define-public (withdraw-asset (asset-id uint) (amount uint))
    (let
        (
            (caller tx-sender)
            (current-balance (default-to u0 
                                       (get balance (map-get? user-assets { owner: caller, asset-id: asset-id }))))
        )
        ;; Validate withdrawal
        (asserts! (asset-exists asset-id) err-invalid-asset)
        (asserts! (>= current-balance amount) err-insufficient-balance)
        (asserts! (> amount u0) err-invalid-amount)
        
        ;; Update balance
        (map-set user-assets
            { owner: caller, asset-id: asset-id }
            { balance: (- current-balance amount) }
        )
        
        ;; Update platform stats
        (map-set platform-stats
            { key: "total-withdrawals" }
            { value: (+ (default-to u0 (get value (map-get? platform-stats { key: "total-withdrawals" }))) amount) }
        )
        
        (ok true)
    )
)

;; ========================================
;; ADMIN FUNCTIONS
;; ========================================

;; Set platform fee (admin only)
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-admin tx-sender) err-owner-only)
        (asserts! (<= new-fee max-platform-fee) err-invalid-amount)
        (var-set platform-fee new-fee)
        (ok true)
    )
)

;; Collect platform fees (admin only)
(define-public (collect-fees)
    (let
        (
            (caller tx-sender)
            (fees (var-get total-fees-collected))
        )
        (asserts! (is-admin caller) err-owner-only)
        (asserts! (> fees u0) err-insufficient-balance)
        
        (var-set total-fees-collected u0)
        (ok fees)
    )
)

;; Update admin address (admin only)
(define-public (update-admin (new-admin principal))
    (begin
        (asserts! (is-admin tx-sender) err-owner-only)
        (var-set admin-address new-admin)
        (ok true)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get asset information
(define-read-only (get-asset-info (asset-id uint))
    (map-get? assets { asset-id: asset-id })
)

;; Get swap proposal details
(define-read-only (get-swap-proposal (proposal-id uint))
    (map-get? swap-proposals { proposal-id: proposal-id })
)

;; Get user asset balance
(define-read-only (get-user-asset-balance (owner principal) (asset-id uint))
    (default-to u0 (get balance (map-get? user-assets { owner: owner, asset-id: asset-id })))
)

;; Get user's assets
(define-read-only (get-user-assets (owner principal))
    (map-get? asset-owners { owner: owner })
)

;; Get user's proposals
(define-read-only (get-user-proposals (user principal))
    (map-get? user-proposals { user: user })
)

;; Get escrow balance
(define-read-only (get-escrow-balance (user principal) (asset-id uint))
    (default-to u0 (get amount (map-get? escrow-balances { user: user, asset-id: asset-id })))
)

;; Get platform fees info
(define-read-only (get-platform-fees)
    {
        current-fee: (var-get platform-fee),
        total-collected: (var-get total-fees-collected),
        admin: (var-get admin-address)
    }
)

;; Get platform statistics
(define-read-only (get-platform-stats (key (string-ascii 32)))
    (map-get? platform-stats { key: key })
)

;; Get next available IDs
(define-read-only (get-next-ids)
    {
        next-asset-id: (var-get next-asset-id),
        next-proposal-id: (var-get next-proposal-id)
    }
)
