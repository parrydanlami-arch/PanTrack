;; PanTrack Pandemic Tracker Contract
;; Core functionality for tracking individuals, health status, contacts, and quarantine management

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INDIVIDUAL_NOT_FOUND (err u101))
(define-constant ERR_INVALID_HEALTH_STATUS (err u102))
(define-constant ERR_INVALID_CONTACT_DATA (err u103))
(define-constant ERR_ALREADY_REGISTERED (err u104))
(define-constant ERR_INVALID_RISK_LEVEL (err u105))
(define-constant ERR_QUARANTINE_PERIOD_INVALID (err u106))

;; Health status constants
(define-constant STATUS_HEALTHY u0)
(define-constant STATUS_INFECTED u1)
(define-constant STATUS_RECOVERED u2)
(define-constant STATUS_VACCINATED u3)
(define-constant STATUS_QUARANTINED u4)

;; Risk levels
(define-constant RISK_LOW u1)
(define-constant RISK_MEDIUM u2)
(define-constant RISK_HIGH u3)
(define-constant RISK_CRITICAL u4)

;; Quarantine periods (in blocks)
(define-constant QUARANTINE_PERIOD_STANDARD u2016) ;; ~14 days
(define-constant QUARANTINE_PERIOD_EXTENDED u2880) ;; ~20 days

;; Data structures
(define-map individuals
  { health-id: (string-ascii 64) }
  {
    owner: principal,
    name: (string-ascii 100),
    age: uint,
    location: (string-ascii 100),
    health-status: uint,
    vaccination-status: bool,
    last-test-date: uint,
    test-result: bool,
    registration-date: uint,
    is-active: bool
  }
)

(define-map health-history
  { health-id: (string-ascii 64), timestamp: uint }
  {
    previous-status: uint,
    new-status: uint,
    notes: (string-ascii 200),
    reporter: principal
  }
)

(define-map contact-records
  { contact-id: uint }
  {
    individual-1: (string-ascii 64),
    individual-2: (string-ascii 64),
    contact-time: uint,
    duration: uint,
    risk-level: uint,
    location: (string-ascii 100),
    reported-by: principal,
    is-verified: bool
  }
)

(define-map quarantine-status
  { health-id: (string-ascii 64) }
  {
    is-quarantined: bool,
    quarantine-start: uint,
    quarantine-end: uint,
    quarantine-type: uint,
    compliance-score: uint,
    violations: uint
  }
)

(define-map exposure-calculations
  { health-id: (string-ascii 64), calculation-date: uint }
  {
    total-exposures: uint,
    high-risk-exposures: uint,
    risk-score: uint,
    recommendation: (string-ascii 100)
  }
)

;; Variables
(define-data-var next-contact-id uint u1)
(define-data-var total-individuals uint u0)
(define-data-var total-infected uint u0)
(define-data-var total-recovered uint u0)
(define-data-var system-active bool true)

;; Authorization functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized (health-id (string-ascii 64)))
  (match (map-get? individuals { health-id: health-id })
    individual (or (is-eq tx-sender (get owner individual)) (is-contract-owner))
    false
  )
)

;; Registration functions
(define-public (register-individual 
  (health-id (string-ascii 64)) 
  (name (string-ascii 100)) 
  (age uint) 
  (location (string-ascii 100))
)
  (let (
    (existing-individual (map-get? individuals { health-id: health-id }))
  )
    (asserts! (is-none existing-individual) ERR_ALREADY_REGISTERED)
    (asserts! (> age u0) (err u107))
    (asserts! (< age u150) (err u108))
    
    (map-set individuals
      { health-id: health-id }
      {
        owner: tx-sender,
        name: name,
        age: age,
        location: location,
        health-status: STATUS_HEALTHY,
        vaccination-status: false,
        last-test-date: u0,
        test-result: false,
        registration-date: burn-block-height,
        is-active: true
      }
    )
    
    (var-set total-individuals (+ (var-get total-individuals) u1))
    (ok health-id)
  )
)

;; Health status management
(define-public (update-health-status 
  (health-id (string-ascii 64)) 
  (new-status uint) 
  (test-result bool) 
  (notes (string-ascii 200))
)
  (let (
    (individual (unwrap! (map-get? individuals { health-id: health-id }) ERR_INDIVIDUAL_NOT_FOUND))
    (current-status (get health-status individual))
  )
    (asserts! (is-authorized health-id) ERR_UNAUTHORIZED)
    (asserts! (<= new-status STATUS_QUARANTINED) ERR_INVALID_HEALTH_STATUS)
    
    ;; Update health history
    (map-set health-history
      { health-id: health-id, timestamp: burn-block-height }
      {
        previous-status: current-status,
        new-status: new-status,
        notes: notes,
        reporter: tx-sender
      }
    )
    
    ;; Update individual record
    (map-set individuals
      { health-id: health-id }
      (merge individual {
        health-status: new-status,
        last-test-date: burn-block-height,
        test-result: test-result
      })
    )
    
    ;; Update global counters
    (if (and (is-eq current-status STATUS_HEALTHY) (is-eq new-status STATUS_INFECTED))
      (var-set total-infected (+ (var-get total-infected) u1))
      (if (and (is-eq current-status STATUS_INFECTED) (is-eq new-status STATUS_RECOVERED))
        (begin
          (var-set total-recovered (+ (var-get total-recovered) u1))
          (var-set total-infected (- (var-get total-infected) u1))
        )
        true
      )
    )
    
    ;; Auto-quarantine if infected
    (if (is-eq new-status STATUS_INFECTED)
      (begin (try! (initiate-quarantine health-id QUARANTINE_PERIOD_STANDARD)) true)
      true
    )
    
    (ok new-status)
  )
)

;; Contact tracing
(define-public (record-contact 
  (health-id-1 (string-ascii 64)) 
  (health-id-2 (string-ascii 64)) 
  (contact-time uint) 
  (duration uint) 
  (risk-level uint) 
  (location (string-ascii 100))
)
  (let (
    (contact-id (var-get next-contact-id))
    (individual-1 (map-get? individuals { health-id: health-id-1 }))
    (individual-2 (map-get? individuals { health-id: health-id-2 }))
  )
    (asserts! (is-some individual-1) ERR_INDIVIDUAL_NOT_FOUND)
    (asserts! (is-some individual-2) ERR_INDIVIDUAL_NOT_FOUND)
    (asserts! (not (is-eq health-id-1 health-id-2)) ERR_INVALID_CONTACT_DATA)
    (asserts! (<= risk-level RISK_CRITICAL) ERR_INVALID_RISK_LEVEL)
    (asserts! (> duration u0) ERR_INVALID_CONTACT_DATA)
    
    (map-set contact-records
      { contact-id: contact-id }
      {
        individual-1: health-id-1,
        individual-2: health-id-2,
        contact-time: contact-time,
        duration: duration,
        risk-level: risk-level,
        location: location,
        reported-by: tx-sender,
        is-verified: false
      }
    )
    
    (var-set next-contact-id (+ contact-id u1))
    
    ;; Trigger exposure calculation for both individuals
    (try! (calculate-exposure-risk health-id-1))
    (try! (calculate-exposure-risk health-id-2))
    
    (ok contact-id)
  )
)

;; Quarantine management
(define-public (initiate-quarantine 
  (health-id (string-ascii 64)) 
  (quarantine-duration uint)
)
  (let (
    (individual (unwrap! (map-get? individuals { health-id: health-id }) ERR_INDIVIDUAL_NOT_FOUND))
    (quarantine-end (+ burn-block-height quarantine-duration))
  )
    (asserts! (is-authorized health-id) ERR_UNAUTHORIZED)
    (asserts! (> quarantine-duration u0) ERR_QUARANTINE_PERIOD_INVALID)
    
    (map-set quarantine-status
      { health-id: health-id }
      {
        is-quarantined: true,
        quarantine-start: burn-block-height,
        quarantine-end: quarantine-end,
        quarantine-type: u1, ;; Standard quarantine
        compliance-score: u100,
        violations: u0
      }
    )
    
    ;; Update individual status to quarantined
    (map-set individuals
      { health-id: health-id }
      (merge individual { health-status: STATUS_QUARANTINED })
    )
    
    (ok quarantine-end)
  )
)

;; Risk calculation
(define-public (calculate-exposure-risk (health-id (string-ascii 64)))
  (let (
    (individual (unwrap! (map-get? individuals { health-id: health-id }) ERR_INDIVIDUAL_NOT_FOUND))
    (risk-data (calculate-risk-score health-id))
  )
    (asserts! (is-authorized health-id) ERR_UNAUTHORIZED)
    
    (map-set exposure-calculations
      { health-id: health-id, calculation-date: burn-block-height }
      {
        total-exposures: (get total-exposures risk-data),
        high-risk-exposures: (get high-risk-exposures risk-data),
        risk-score: (get risk-score risk-data),
        recommendation: (get recommendation risk-data)
      }
    )
    
    ;; Auto-quarantine if high risk
    (if (>= (get risk-score risk-data) u80)
      (begin (try! (initiate-quarantine health-id QUARANTINE_PERIOD_EXTENDED)) true)
      true
    )
    
    (ok (get risk-score risk-data))
  )
)

;; Helper function to calculate risk score
(define-private (calculate-risk-score (health-id (string-ascii 64)))
  (let (
    (base-score u0)
    (exposure-count (count-exposures health-id))
    (high-risk-count (count-high-risk-exposures health-id))
    (calculated-score (+ base-score (* exposure-count u10) (* high-risk-count u25)))
    (final-score (if (> calculated-score u100) u100 calculated-score))
  )
    {
      total-exposures: exposure-count,
      high-risk-exposures: high-risk-count,
      risk-score: final-score,
      recommendation: (if (>= final-score u80) 
                       "Immediate quarantine required" 
                       (if (>= final-score u40) 
                         "Self-monitor and test" 
                         "Continue normal activities"))
    }
  )
)

;; Helper functions
(define-private (count-exposures (health-id (string-ascii 64)))
  ;; Simplified exposure counting - in real implementation, would iterate through contact records
  u3
)

(define-private (count-high-risk-exposures (health-id (string-ascii 64)))
  ;; Simplified high-risk exposure counting
  u1
)

;; Read-only functions
(define-read-only (get-individual-info (health-id (string-ascii 64)))
  (map-get? individuals { health-id: health-id })
)

(define-read-only (get-quarantine-status (health-id (string-ascii 64)))
  (map-get? quarantine-status { health-id: health-id })
)

(define-read-only (get-exposure-risk (health-id (string-ascii 64)))
  (map-get? exposure-calculations { health-id: health-id, calculation-date: burn-block-height })
)

(define-read-only (get-contact-record (contact-id uint))
  (map-get? contact-records { contact-id: contact-id })
)

(define-read-only (get-health-history (health-id (string-ascii 64)) (timestamp uint))
  (map-get? health-history { health-id: health-id, timestamp: timestamp })
)

(define-read-only (get-system-stats)
  {
    total-individuals: (var-get total-individuals),
    total-infected: (var-get total-infected),
    total-recovered: (var-get total-recovered),
    system-active: (var-get system-active),
    current-block: burn-block-height
  }
)

(define-read-only (is-quarantine-active (health-id (string-ascii 64)))
  (match (map-get? quarantine-status { health-id: health-id })
    quarantine-info
      (and 
        (get is-quarantined quarantine-info)
        (< burn-block-height (get quarantine-end quarantine-info))
      )
    false
  )
)

;; Admin functions
(define-public (toggle-system-status)
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

(define-public (update-vaccination-status 
  (health-id (string-ascii 64)) 
  (vaccinated bool)
)
  (let (
    (individual (unwrap! (map-get? individuals { health-id: health-id }) ERR_INDIVIDUAL_NOT_FOUND))
  )
    (asserts! (is-authorized health-id) ERR_UNAUTHORIZED)
    
    (map-set individuals
      { health-id: health-id }
      (merge individual { vaccination-status: vaccinated })
    )
    
    (ok vaccinated)
  )
)

;; title: pandemic-tracker
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

