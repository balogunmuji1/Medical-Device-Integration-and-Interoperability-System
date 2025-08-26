;; Medical Device Data Exchange Contract
;; Manages secure data exchange between devices and healthcare systems

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-EXCHANGE-NOT-FOUND (err u401))
(define-constant ERR-INVALID-PERMISSION (err u402))
(define-constant ERR-DATA-NOT-FOUND (err u403))
(define-constant ERR-ENCRYPTION-REQUIRED (err u404))
(define-constant ERR-INVALID-RECIPIENT (err u405))
(define-constant ERR-EXCHANGE-EXPIRED (err u406))

;; Permission levels
(define-constant PERMISSION-READ u1)
(define-constant PERMISSION-WRITE u2)
(define-constant PERMISSION-ADMIN u3)
(define-constant PERMISSION-FULL u4)

;; Data classification levels
(define-constant CLASS-PUBLIC u1)
(define-constant CLASS-INTERNAL u2)
(define-constant CLASS-CONFIDENTIAL u3)
(define-constant CLASS-RESTRICTED u4)

;; Exchange status
(define-constant STATUS-PENDING u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-FAILED u4)
(define-constant STATUS-CANCELLED u5)

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Data exchange sessions
(define-map data-exchanges
  { exchange-id: (string-ascii 64) }
  {
    source-device: (string-ascii 64),
    target-system: (string-ascii 100),
    data-type: (string-ascii 50),
    data-classification: uint,
    encryption-required: bool,
    compression-enabled: bool,
    data-hash: (string-ascii 64),
    data-size: uint,
    initiated-by: principal,
    initiated-at: uint,
    completed-at: uint,
    status: uint,
    error-message: (string-ascii 200),
    expiry-time: uint
  }
)

;; Access permissions
(define-map access-permissions
  { device-id: (string-ascii 64), recipient: principal }
  {
    permission-level: uint,
    data-types-allowed: (string-ascii 200),
    granted-by: principal,
    granted-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Data sharing agreements
(define-map sharing-agreements
  { agreement-id: (string-ascii 64) }
  {
    provider: principal,
    consumer: principal,
    device-id: (string-ascii 64),
    data-types: (string-ascii 200),
    purpose: (string-ascii 300),
    retention-period: uint,
    encryption-required: bool,
    audit-required: bool,
    created-at: uint,
    signed-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Audit trail
(define-map audit-trail
  { audit-id: (string-ascii 64) }
  {
    exchange-id: (string-ascii 64),
    action: (string-ascii 50),
    actor: principal,
    timestamp: uint,
    ip-address: (string-ascii 45),
    user-agent: (string-ascii 200),
    data-accessed: (string-ascii 100),
    success: bool,
    details: (string-ascii 300)
  }
)

;; External system registry
(define-map external-systems
  { system-id: (string-ascii 64) }
  {
    name: (string-ascii 100),
    endpoint-url: (string-ascii 200),
    api-version: (string-ascii 20),
    authentication-type: (string-ascii 50),
    encryption-standard: (string-ascii 50),
    compliance-certifications: (string-ascii 200),
    registered-by: principal,
    registered-at: uint,
    last-verified: uint,
    is-trusted: bool
  }
)

;; Counters
(define-data-var exchange-count uint u0)
(define-data-var audit-count uint u0)

;; Read-only functions

(define-read-only (get-data-exchange (exchange-id (string-ascii 64)))
  (map-get? data-exchanges { exchange-id: exchange-id })
)

(define-read-only (get-access-permission (device-id (string-ascii 64)) (recipient principal))
  (map-get? access-permissions { device-id: device-id, recipient: recipient })
)

(define-read-only (get-sharing-agreement (agreement-id (string-ascii 64)))
  (map-get? sharing-agreements { agreement-id: agreement-id })
)

(define-read-only (get-audit-record (audit-id (string-ascii 64)))
  (map-get? audit-trail { audit-id: audit-id })
)

(define-read-only (get-external-system (system-id (string-ascii 64)))
  (map-get? external-systems { system-id: system-id })
)

(define-read-only (get-exchange-count)
  (var-get exchange-count)
)

(define-read-only (get-audit-count)
  (var-get audit-count)
)

(define-read-only (is-valid-permission (permission uint))
  (and (>= permission PERMISSION-READ) (<= permission PERMISSION-FULL))
)

(define-read-only (is-valid-classification (classification uint))
  (and (>= classification CLASS-PUBLIC) (<= classification CLASS-RESTRICTED))
)

(define-read-only (is-valid-status (status uint))
  (and (>= status STATUS-PENDING) (<= status STATUS-CANCELLED))
)

(define-read-only (has-access-permission (device-id (string-ascii 64)) (user principal) (required-permission uint))
  (match (map-get? access-permissions { device-id: device-id, recipient: user })
    some-permission (and (get is-active some-permission)
                        (>= (get permission-level some-permission) required-permission)
                        (> (get expires-at some-permission) block-height))
    false)
)

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Public functions

(define-public (register-external-system
  (system-id (string-ascii 64))
  (name (string-ascii 100))
  (endpoint-url (string-ascii 200))
  (api-version (string-ascii 20))
  (authentication-type (string-ascii 50))
  (encryption-standard (string-ascii 50))
  (compliance-certifications (string-ascii 200)))

  (begin
    (map-set external-systems
      { system-id: system-id }
      {
        name: name,
        endpoint-url: endpoint-url,
        api-version: api-version,
        authentication-type: authentication-type,
        encryption-standard: encryption-standard,
        compliance-certifications: compliance-certifications,
        registered-by: tx-sender,
        registered-at: block-height,
        last-verified: block-height,
        is-trusted: false
      }
    )
    (ok system-id)
  )
)

(define-public (grant-access-permission
  (device-id (string-ascii 64))
  (recipient principal)
  (permission-level uint)
  (data-types-allowed (string-ascii 200))
  (expires-at uint))

  (begin
    (asserts! (is-valid-permission permission-level) ERR-INVALID-PERMISSION)
    (asserts! (> expires-at block-height) ERR-EXCHANGE-EXPIRED)

    (map-set access-permissions
      { device-id: device-id, recipient: recipient }
      {
        permission-level: permission-level,
        data-types-allowed: data-types-allowed,
        granted-by: tx-sender,
        granted-at: block-height,
        expires-at: expires-at,
        is-active: true
      }
    )
    (ok true)
  )
)

(define-public (revoke-access-permission (device-id (string-ascii 64)) (recipient principal))
  (let ((permission (unwrap! (map-get? access-permissions { device-id: device-id, recipient: recipient }) ERR-INVALID-PERMISSION)))
    (asserts! (is-eq tx-sender (get granted-by permission)) ERR-NOT-AUTHORIZED)

    (map-set access-permissions
      { device-id: device-id, recipient: recipient }
      (merge permission { is-active: false })
    )
    (ok true)
  )
)

(define-public (create-sharing-agreement
  (agreement-id (string-ascii 64))
  (consumer principal)
  (device-id (string-ascii 64))
  (data-types (string-ascii 200))
  (purpose (string-ascii 300))
  (retention-period uint)
  (encryption-required bool)
  (expires-at uint))

  (begin
    (asserts! (> expires-at block-height) ERR-EXCHANGE-EXPIRED)

    (map-set sharing-agreements
      { agreement-id: agreement-id }
      {
        provider: tx-sender,
        consumer: consumer,
        device-id: device-id,
        data-types: data-types,
        purpose: purpose,
        retention-period: retention-period,
        encryption-required: encryption-required,
        audit-required: true,
        created-at: block-height,
        signed-at: u0,
        expires-at: expires-at,
        is-active: false
      }
    )
    (ok agreement-id)
  )
)

(define-public (sign-sharing-agreement (agreement-id (string-ascii 64)))
  (let ((agreement (unwrap! (map-get? sharing-agreements { agreement-id: agreement-id }) ERR-DATA-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get consumer agreement)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-active agreement)) ERR-INVALID-PERMISSION)

    (map-set sharing-agreements
      { agreement-id: agreement-id }
      (merge agreement {
        signed-at: block-height,
        is-active: true
      })
    )
    (ok true)
  )
)

(define-public (initiate-data-exchange
  (exchange-id (string-ascii 64))
  (source-device (string-ascii 64))
  (target-system (string-ascii 100))
  (data-type (string-ascii 50))
  (data-classification uint)
  (data-hash (string-ascii 64))
  (data-size uint)
  (expiry-time uint))

  (begin
    (asserts! (is-valid-classification data-classification) ERR-INVALID-PERMISSION)
    (asserts! (> expiry-time block-height) ERR-EXCHANGE-EXPIRED)
    (asserts! (has-access-permission source-device tx-sender PERMISSION-READ) ERR-NOT-AUTHORIZED)

    (let ((encryption-required (>= data-classification CLASS-CONFIDENTIAL)))
      (map-set data-exchanges
        { exchange-id: exchange-id }
        {
          source-device: source-device,
          target-system: target-system,
          data-type: data-type,
          data-classification: data-classification,
          encryption-required: encryption-required,
          compression-enabled: (> data-size u1000000),
          data-hash: data-hash,
          data-size: data-size,
          initiated-by: tx-sender,
          initiated-at: block-height,
          completed-at: u0,
          status: STATUS-PENDING,
          error-message: "",
          expiry-time: expiry-time
        }
      )

      (var-set exchange-count (+ (var-get exchange-count) u1))
      (ok exchange-id)
    )
  )
)

(define-public (complete-data-exchange (exchange-id (string-ascii 64)) (success bool) (error-message (string-ascii 200)))
  (let ((exchange (unwrap! (map-get? data-exchanges { exchange-id: exchange-id }) ERR-EXCHANGE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get initiated-by exchange)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status exchange) STATUS-PENDING) ERR-INVALID-PERMISSION)

    (map-set data-exchanges
      { exchange-id: exchange-id }
      (merge exchange {
        completed-at: block-height,
        status: (if success STATUS-COMPLETED STATUS-FAILED),
        error-message: error-message
      })
    )
    (ok true)
  )
)

(define-public (create-audit-record
  (audit-id (string-ascii 64))
  (exchange-id (string-ascii 64))
  (action (string-ascii 50))
  (ip-address (string-ascii 45))
  (user-agent (string-ascii 200))
  (data-accessed (string-ascii 100))
  (success bool)
  (details (string-ascii 300)))

  (begin
    (map-set audit-trail
      { audit-id: audit-id }
      {
        exchange-id: exchange-id,
        action: action,
        actor: tx-sender,
        timestamp: block-height,
        ip-address: ip-address,
        user-agent: user-agent,
        data-accessed: data-accessed,
        success: success,
        details: details
      }
    )

    (var-set audit-count (+ (var-get audit-count) u1))
    (ok audit-id)
  )
)

(define-public (verify-external-system (system-id (string-ascii 64)) (is-trusted bool))
  (let ((system (unwrap! (map-get? external-systems { system-id: system-id }) ERR-DATA-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)

    (map-set external-systems
      { system-id: system-id }
      (merge system {
        last-verified: block-height,
        is-trusted: is-trusted
      })
    )
    (ok true)
  )
)

;; Admin functions

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (emergency-revoke-agreement (agreement-id (string-ascii 64)))
  (let ((agreement (unwrap! (map-get? sharing-agreements { agreement-id: agreement-id }) ERR-DATA-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)

    (map-set sharing-agreements
      { agreement-id: agreement-id }
      (merge agreement { is-active: false })
    )
    (ok true)
  )
)
