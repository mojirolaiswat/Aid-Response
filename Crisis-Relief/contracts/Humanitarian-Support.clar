;; Humanitarian Aid Distribution Platform Smart Contract
;; A transparent blockchain-based system for managing refugee assistance programs.
;; Enables secure beneficiary registration, donation tracking, resource inventory
;; management, and equitable aid distribution with priority-based allocation.

;; Contract administrator with governance privileges
(define-constant contract-admin tx-sender)

;; Error codes for operation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u1002))
(define-constant ERR-BENEFICIARY-ALREADY-REGISTERED (err u1003))
(define-constant ERR-INVALID-RESOURCE-TYPE (err u1004))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u1005))
(define-constant ERR-INVALID-AMOUNT (err u1006))
(define-constant ERR-DONATION-FAILED (err u1007))
(define-constant ERR-ALREADY-VERIFIED (err u1008))
(define-constant ERR-NOT-VERIFIED (err u1009))
(define-constant ERR-INVALID-PRIORITY-LEVEL (err u1010))
(define-constant ERR-RESOURCE-LIMIT-EXCEEDED (err u1011))
(define-constant ERR-INVALID-INPUT (err u1012))
(define-constant ERR-INVALID-STRING-LENGTH (err u1013))
(define-constant ERR-INVALID-AGE (err u1014))
(define-constant ERR-INVALID-FAMILY-SIZE (err u1015))

;; Platform configuration constants
(define-constant min-donation-amount u1000000)
(define-constant max-allocation-per-request u10000000)
(define-constant valid-resource-types (list "food" "shelter" "medical" "education" "clothing"))
(define-constant max-age u120)
(define-constant max-family-members u50)
(define-constant min-name-chars u1)
(define-constant max-name-chars u50)
(define-constant min-location-chars u1)
(define-constant max-location-chars u100)
(define-constant min-role-chars u1)
(define-constant max-role-chars u20)
(define-constant max-message-chars u200)
(define-constant min-request-amount u1)
(define-constant max-request-amount u1000000)

;; State variables for tracking platform metrics
(define-data-var next-beneficiary-id uint u0)
(define-data-var next-donation-id uint u0)
(define-data-var total-donations uint u0)
(define-data-var total-beneficiaries uint u0)
(define-data-var total-distributions uint u0)
(define-data-var is-paused bool false)

;; Beneficiary registration and profile data
(define-map beneficiary-profiles
  { beneficiary-id: uint }
  {
    wallet-address: principal,
    full-name: (string-ascii 50),
    age-years: uint,
    household-size: uint,
    current-location: (string-ascii 100),
    registered-at-height: uint,
    is-verified: bool,
    urgency-level: uint,
    total-received-value: uint
  }
)

;; Resource inventory tracking by category
(define-map resource-stocks
  { resource-category: (string-ascii 9) }
  {
    units-available: uint,
    units-distributed: uint,
    cost-per-unit: uint
  }
)

;; Aid allocation records for beneficiaries
(define-map allocation-records
  { beneficiary-id: uint, resource-category: (string-ascii 9) }
  {
    quantity-allocated: uint,
    allocated-at-height: uint,
    current-status: (string-ascii 11),
    approved-by: (optional principal)
  }
)

;; Donation transaction ledger
(define-map donation-transactions
  { donation-id: uint }
  {
    donor-address: principal,
    amount-microstx: uint,
    resource-category: (string-ascii 9),
    timestamp-height: uint,
    donor-message: (optional (string-ascii 200))
  }
)

;; Staff member authorization registry
(define-map authorized-staff
  { staff-address: principal }
  { 
    role-description: (string-ascii 20), 
    authorized-at-height: uint 
  }
)

;; Validates if caller has staff authorization
(define-private (is-authorized-staff (caller principal))
  (is-some (map-get? authorized-staff { staff-address: caller }))
)

;; Checks if resource category is supported
(define-private (is-valid-resource-type (resource-name (string-ascii 9)))
  (is-some (index-of valid-resource-types resource-name))
)

;; Validates priority level is within acceptable range
(define-private (is-valid-priority (priority uint))
  (and (>= priority u1) (<= priority u5))
)

;; Validates string length is within bounds
(define-private (is-valid-string-length (input-string (string-ascii 200)) (min-length uint) (max-length uint))
  (let ((string-length (len input-string)))
    (and (>= string-length min-length) (<= string-length max-length))
  )
)

;; Validates age is realistic
(define-private (is-valid-age (age uint))
  (and (> age u0) (<= age max-age))
)

;; Validates family size is reasonable
(define-private (is-valid-family-size (size uint))
  (and (>= size u1) (<= size max-family-members))
)

;; Retrieves beneficiary profile by ID
(define-private (fetch-beneficiary-profile (beneficiary-id uint))
  (map-get? beneficiary-profiles { beneficiary-id: beneficiary-id })
)

;; Validates principal address is not a burn address
(define-private (is-valid-principal (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Validates allocation amount is within limits
(define-private (is-valid-allocation-amount (amount uint))
  (and (>= amount min-request-amount) (<= amount max-request-amount))
)

;; Validates optional message length
(define-private (is-valid-message (message (optional (string-ascii 200))))
  (match message
    content (<= (len content) max-message-chars)
    true
  )
)

;; Calculates allocation with priority and family size multipliers
(define-private (compute-allocation-amount (priority uint) (family-size uint) (base-amount uint))
  (let (
    (priority-multiplier (if (>= priority u4) u2 u1))
    (family-multiplier (if (> family-size u3) u2 u1))
  )
    (* base-amount priority-multiplier family-multiplier)
  )
)

;; Checks if platform is currently active
(define-private (is-platform-active)
  (not (var-get is-paused))
)

;; Adds a new staff member with authorization privileges
(define-public (add-staff-member (staff-wallet principal) (role-title (string-ascii 20)))
  (begin
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal staff-wallet) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length role-title min-role-chars max-role-chars) ERR-INVALID-STRING-LENGTH)
    
    (ok (map-set authorized-staff 
      { staff-address: staff-wallet }
      { role-description: role-title, authorized-at-height: block-height }
    ))
  )
)

;; Registers a new beneficiary in the aid program
(define-public (enroll-beneficiary 
  (name (string-ascii 50))
  (age uint)
  (family-size uint)
  (location (string-ascii 100))
  (priority uint)
)
  (let ((beneficiary-id (+ (var-get next-beneficiary-id) u1)))
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-string-length name min-name-chars max-name-chars) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-valid-age age) ERR-INVALID-AGE)
    (asserts! (is-valid-family-size family-size) ERR-INVALID-FAMILY-SIZE)
    (asserts! (is-valid-string-length location min-location-chars max-location-chars) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-valid-priority priority) ERR-INVALID-PRIORITY-LEVEL)
    (asserts! (is-none (map-get? beneficiary-profiles { beneficiary-id: beneficiary-id })) ERR-BENEFICIARY-ALREADY-REGISTERED)
    
    (map-set beneficiary-profiles
      { beneficiary-id: beneficiary-id }
      {
        wallet-address: tx-sender,
        full-name: name,
        age-years: age,
        household-size: family-size,
        current-location: location,
        registered-at-height: block-height,
        is-verified: false,
        urgency-level: priority,
        total-received-value: u0
      }
    )
    
    (var-set next-beneficiary-id beneficiary-id)
    (var-set total-beneficiaries (+ (var-get total-beneficiaries) u1))
    
    (ok beneficiary-id)
  )
)

;; Marks a beneficiary as verified by authorized staff
(define-public (approve-beneficiary (beneficiary-id uint))
  (let ((profile (unwrap! (fetch-beneficiary-profile beneficiary-id) ERR-BENEFICIARY-NOT-FOUND)))
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (is-authorized-staff tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get is-verified profile)) ERR-ALREADY-VERIFIED)
    
    (ok (map-set beneficiary-profiles
      { beneficiary-id: beneficiary-id }
      (merge profile { is-verified: true })
    ))
  )
)

;; Initializes a new resource category in the inventory system
(define-public (create-resource-category 
  (resource-name (string-ascii 9))
  (unit-cost uint)
)
  (begin
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-resource-type resource-name) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (> unit-cost u0) ERR-INVALID-AMOUNT)
    
    (ok (map-set resource-stocks
      { resource-category: resource-name }
      {
        units-available: u0,
        units-distributed: u0,
        cost-per-unit: unit-cost
      }
    ))
  )
)

;; Processes a donation and adds resources to inventory
(define-public (contribute-resources 
  (resource-type (string-ascii 9))
  (units uint)
  (note (optional (string-ascii 200)))
)
  (let (
    (donation-id (+ (var-get next-donation-id) u1))
    (stock (unwrap! (map-get? resource-stocks { resource-category: resource-type }) ERR-INVALID-RESOURCE-TYPE))
    (donation-value (* units (get cost-per-unit stock)))
  )
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-resource-type resource-type) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (> units u0) ERR-INVALID-AMOUNT)
    (asserts! (>= donation-value min-donation-amount) ERR-INVALID-AMOUNT)
    (asserts! (is-valid-message note) ERR-INVALID-STRING-LENGTH)
    
    (unwrap! (stx-transfer? donation-value tx-sender (as-contract tx-sender)) ERR-DONATION-FAILED)
    
    (map-set donation-transactions
      { donation-id: donation-id }
      {
        donor-address: tx-sender,
        amount-microstx: donation-value,
        resource-category: resource-type,
        timestamp-height: block-height,
        donor-message: note
      }
    )
    
    (map-set resource-stocks
      { resource-category: resource-type }
      (merge stock { units-available: (+ (get units-available stock) units) })
    )
    
    (var-set next-donation-id donation-id)
    (var-set total-donations (+ (var-get total-donations) donation-value))
    
    (ok donation-id)
  )
)

;; Distributes aid resources to a verified beneficiary
(define-public (distribute-aid 
  (beneficiary-id uint)
  (resource-type (string-ascii 9))
  (requested-amount uint)
)
  (begin
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-resource-type resource-type) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (is-valid-allocation-amount requested-amount) ERR-INVALID-AMOUNT)
    (asserts! (is-authorized-staff tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    (let (
      (profile (unwrap! (fetch-beneficiary-profile beneficiary-id) ERR-BENEFICIARY-NOT-FOUND))
      (stock (unwrap! (map-get? resource-stocks { resource-category: resource-type }) ERR-INVALID-RESOURCE-TYPE))
      (calculated-amount (compute-allocation-amount 
        (get urgency-level profile)
        (get household-size profile)
        requested-amount))
      (final-amount (if (<= calculated-amount max-allocation-per-request) calculated-amount requested-amount))
    )
      (asserts! (get is-verified profile) ERR-NOT-VERIFIED)
      (asserts! (>= (get units-available stock) final-amount) ERR-INSUFFICIENT-RESOURCES)
      
      (map-set allocation-records
        { beneficiary-id: beneficiary-id, resource-category: resource-type }
        {
          quantity-allocated: final-amount,
          allocated-at-height: block-height,
          current-status: "approved",
          approved-by: (some tx-sender)
        }
      )
      
      (map-set resource-stocks
        { resource-category: resource-type }
        (merge stock {
          units-available: (- (get units-available stock) final-amount),
          units-distributed: (+ (get units-distributed stock) final-amount)
        })
      )
      
      (map-set beneficiary-profiles
        { beneficiary-id: beneficiary-id }
        (merge profile {
          total-received-value: (+ (get total-received-value profile) (* final-amount (get cost-per-unit stock)))
        })
      )
      
      (var-set total-distributions (+ (var-get total-distributions) u1))
      
      (ok final-amount)
    )
  )
)

;; Marks an allocation as delivered
(define-public (mark-delivered 
  (beneficiary-id uint)
  (resource-type (string-ascii 9))
)
  (let ((record (unwrap! (map-get? allocation-records { beneficiary-id: beneficiary-id, resource-category: resource-type }) ERR-BENEFICIARY-NOT-FOUND)))
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-resource-type resource-type) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (is-authorized-staff tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    (ok (map-set allocation-records
      { beneficiary-id: beneficiary-id, resource-category: resource-type }
      (merge record { current-status: "distributed" })
    ))
  )
)

;; Retrieves beneficiary profile information
(define-read-only (fetch-profile (beneficiary-id uint))
  (begin
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (ok (map-get? beneficiary-profiles { beneficiary-id: beneficiary-id }))
  )
)

;; Retrieves resource inventory data
(define-read-only (fetch-stock-status (resource-type (string-ascii 9)))
  (begin
    (asserts! (is-valid-resource-type resource-type) ERR-INVALID-RESOURCE-TYPE)
    (ok (map-get? resource-stocks { resource-category: resource-type }))
  )
)

;; Retrieves allocation information
(define-read-only (fetch-allocation (beneficiary-id uint) (resource-type (string-ascii 9)))
  (begin
    (asserts! (> beneficiary-id u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-resource-type resource-type) ERR-INVALID-RESOURCE-TYPE)
    (ok (map-get? allocation-records { beneficiary-id: beneficiary-id, resource-category: resource-type }))
  )
)

;; Retrieves donation transaction details
(define-read-only (fetch-donation (donation-id uint))
  (begin
    (asserts! (> donation-id u0) ERR-INVALID-INPUT)
    (ok (map-get? donation-transactions { donation-id: donation-id }))
  )
)

;; Retrieves platform statistics
(define-read-only (fetch-stats)
  (ok {
    total-donations: (var-get total-donations),
    total-beneficiaries: (var-get total-beneficiaries),
    total-distributions: (var-get total-distributions),
    next-beneficiary-id: (var-get next-beneficiary-id),
    next-donation-id: (var-get next-donation-id),
    is-paused: (var-get is-paused)
  })
)

;; Checks if an address has staff authorization
(define-read-only (verify-staff-status (staff-wallet principal))
  (begin
    (asserts! (is-valid-principal staff-wallet) ERR-INVALID-INPUT)
    (ok (is-some (map-get? authorized-staff { staff-address: staff-wallet })))
  )
)

;; Returns list of supported resource categories
(define-read-only (fetch-resource-types)
  (ok valid-resource-types)
)

;; Returns platform pause status
(define-read-only (fetch-pause-status)
  (ok (var-get is-paused))
)

;; Toggles platform pause state
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (ok (var-set is-paused (not (var-get is-paused))))
  )
)

;; Removes staff member authorization
(define-public (remove-staff-member (staff-wallet principal))
  (begin
    (asserts! (is-platform-active) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal staff-wallet) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? authorized-staff { staff-address: staff-wallet })) ERR-BENEFICIARY-NOT-FOUND)
    
    (ok (map-delete authorized-staff { staff-address: staff-wallet }))
  )
)