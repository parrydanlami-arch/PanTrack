;; PanTrack Alert System Contract
;; Manages automated alerts, notifications, and health authority communications

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_ALERT_NOT_FOUND (err u201))
(define-constant ERR_INVALID_ALERT_TYPE (err u202))
(define-constant ERR_INVALID_PRIORITY (err u203))
(define-constant ERR_PREFERENCES_NOT_FOUND (err u204))
(define-constant ERR_INVALID_NOTIFICATION_TYPE (err u205))
(define-constant ERR_ALERT_ALREADY_ACKNOWLEDGED (err u206))
(define-constant ERR_INVALID_HEALTH_ID (err u207))

;; Alert types
(define-constant ALERT_EXPOSURE u1)
(define-constant ALERT_QUARANTINE u2)
(define-constant ALERT_TEST_REMINDER u3)
(define-constant ALERT_VACCINATION u4)
(define-constant ALERT_HEALTH_UPDATE u5)
(define-constant ALERT_EMERGENCY u6)

;; Priority levels
(define-constant PRIORITY_LOW u1)
(define-constant PRIORITY_MEDIUM u2)
(define-constant PRIORITY_HIGH u3)
(define-constant PRIORITY_CRITICAL u4)

;; Notification channels
(define-constant CHANNEL_SMS u1)
(define-constant CHANNEL_EMAIL u2)
(define-constant CHANNEL_PUSH u3)
(define-constant CHANNEL_ALL u4)

;; Data structures
(define-map alerts
  { alert-id: uint }
  {
    health-id: (string-ascii 64),
    alert-type: uint,
    title: (string-ascii 100),
    message: (string-ascii 500),
    priority: uint,
    created-at: uint,
    expires-at: uint,
    is-acknowledged: bool,
    acknowledged-at: uint,
    created-by: principal,
    channel: uint
  }
)

(define-map notification-preferences
  { health-id: (string-ascii 64) }
  {
    sms-enabled: bool,
    email-enabled: bool,
    push-enabled: bool,
    quiet-hours-start: uint,
    quiet-hours-end: uint,
    alert-types-enabled: (list 10 uint),
    priority-threshold: uint,
    language-preference: (string-ascii 10)
  }
)

(define-map alert-history
  { health-id: (string-ascii 64), date: uint }
  {
    total-alerts: uint,
    high-priority-alerts: uint,
    acknowledged-alerts: uint,
    missed-alerts: uint,
    response-time-avg: uint
  }
)

(define-map health-authority-alerts
  { authority-id: principal, alert-id: uint }
  {
    broadcast-type: uint,
    affected-area: (string-ascii 100),
    severity-level: uint,
    alert-content: (string-ascii 1000),
    target-demographics: (string-ascii 200),
    created-at: uint,
    is-active: bool
  }
)

(define-map escalation-rules
  { rule-id: uint }
  {
    alert-type: uint,
    initial-priority: uint,
    escalation-time: uint,
    escalated-priority: uint,
    escalation-channel: uint,
    is-active: bool
  }
)

(define-map alert-analytics
  { date: uint }
  {
    total-alerts-sent: uint,
    total-acknowledged: uint,
    average-response-time: uint,
    critical-alerts: uint,
    system-performance: uint
  }
)

;; Variables
(define-data-var next-alert-id uint u1)
(define-data-var next-rule-id uint u1)
(define-data-var total-alerts-sent uint u0)
(define-data-var system-alerts-enabled bool true)
(define-data-var emergency-broadcast-active bool false)
(define-data-var default-alert-expiry uint u144) ;; ~24 hours in blocks

;; Authorization functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-health-authority)
  ;; Simplified check - in production, would verify against authorized health authorities
  (is-contract-owner)
)

(define-private (is-authorized-for-health-id (health-id (string-ascii 64)))
  ;; Simplified authorization - in production, would verify ownership
  true
)

;; Alert creation functions
(define-public (create-alert 
  (health-id (string-ascii 64))
  (alert-type uint)
  (title (string-ascii 100))
  (message (string-ascii 500))
  (priority uint)
  (channel uint)
)
  (let (
    (alert-id (var-get next-alert-id))
    (expires-at (+ burn-block-height (var-get default-alert-expiry)))
  )
    (asserts! (<= alert-type ALERT_EMERGENCY) ERR_INVALID_ALERT_TYPE)
    (asserts! (<= priority PRIORITY_CRITICAL) ERR_INVALID_PRIORITY)
    (asserts! (> (len health-id) u0) ERR_INVALID_HEALTH_ID)
    
    ;; Check if system alerts are enabled
    (asserts! (var-get system-alerts-enabled) (err u208))
    
    ;; Create the alert
    (map-set alerts
      { alert-id: alert-id }
      {
        health-id: health-id,
        alert-type: alert-type,
        title: title,
        message: message,
        priority: priority,
        created-at: burn-block-height,
        expires-at: expires-at,
        is-acknowledged: false,
        acknowledged-at: u0,
        created-by: tx-sender,
        channel: channel
      }
    )
    
    ;; Update counters
    (var-set next-alert-id (+ alert-id u1))
    (var-set total-alerts-sent (+ (var-get total-alerts-sent) u1))
    
    ;; Update daily analytics
    (unwrap-panic (update-daily-analytics))
    
    ;; Setup escalation if high priority
    (if (>= priority PRIORITY_HIGH)
      (begin (unwrap-panic (setup-alert-escalation alert-id alert-type priority)) true)
      true
    )
    
    (ok alert-id)
  )
)

;; Exposure alert generation
(define-public (generate-exposure-alert 
  (health-id (string-ascii 64))
  (exposure-location (string-ascii 100))
  (exposure-time uint)
  (risk-level uint)
)
  (let (
    (title "COVID-19 Exposure Alert")
    (message (concat 
      "You may have been exposed to COVID-19 at " 
      (concat exposure-location 
        ". Please monitor for symptoms and consider testing.")))
    (priority (if (>= risk-level u3) PRIORITY_HIGH PRIORITY_MEDIUM))
  )
    (try! (create-alert health-id ALERT_EXPOSURE title message priority CHANNEL_ALL))
    (ok "Exposure alert created")
  )
)

;; Quarantine alert generation
(define-public (generate-quarantine-alert 
  (health-id (string-ascii 64))
  (quarantine-duration uint)
  (reason (string-ascii 200))
)
  (let (
    (title "Quarantine Notice")
    (message (concat 
      "You are required to quarantine for the next "
      (concat (uint-to-ascii quarantine-duration)
        (concat " blocks. Reason: " reason))))
    (priority PRIORITY_HIGH)
  )
    (try! (create-alert health-id ALERT_QUARANTINE title message priority CHANNEL_ALL))
    (ok "Quarantine alert created")
  )
)

;; Test reminder alerts
(define-public (generate-test-reminder 
  (health-id (string-ascii 64))
  (recommended-test-date uint)
)
  (let (
    (title "COVID-19 Test Reminder")
    (message "Based on your recent exposure history, we recommend getting tested for COVID-19.")
    (priority PRIORITY_MEDIUM)
  )
    (try! (create-alert health-id ALERT_TEST_REMINDER title message priority CHANNEL_PUSH))
    (ok "Test reminder created")
  )
)

;; Vaccination alerts
(define-public (generate-vaccination-alert 
  (health-id (string-ascii 64))
  (vaccine-type (string-ascii 50))
  (appointment-info (string-ascii 200))
)
  (let (
    (title "Vaccination Appointment")
    (message (concat 
      "Your " 
      (concat vaccine-type 
        (concat " vaccination appointment: " appointment-info))))
    (priority PRIORITY_MEDIUM)
  )
    (try! (create-alert health-id ALERT_VACCINATION title message priority CHANNEL_SMS))
    (ok "Vaccination alert created")
  )
)

;; Notification preferences management
(define-public (set-notification-preferences 
  (health-id (string-ascii 64))
  (sms-enabled bool)
  (email-enabled bool)
  (push-enabled bool)
  (priority-threshold uint)
  (language (string-ascii 10))
)
  (begin
    (asserts! (is-authorized-for-health-id health-id) ERR_UNAUTHORIZED)
    (asserts! (<= priority-threshold PRIORITY_CRITICAL) ERR_INVALID_PRIORITY)
    
    (map-set notification-preferences
      { health-id: health-id }
      {
        sms-enabled: sms-enabled,
        email-enabled: email-enabled,
        push-enabled: push-enabled,
        quiet-hours-start: u22, ;; Default 10 PM
        quiet-hours-end: u7,    ;; Default 7 AM
        alert-types-enabled: (list ALERT_EXPOSURE ALERT_QUARANTINE ALERT_TEST_REMINDER ALERT_VACCINATION),
        priority-threshold: priority-threshold,
        language-preference: language
      }
    )
    
    (ok "Preferences updated")
  )
)

;; Alert acknowledgment
(define-public (acknowledge-alert 
  (health-id (string-ascii 64))
  (alert-id uint)
)
  (let (
    (alert-data (unwrap! (map-get? alerts { alert-id: alert-id }) ERR_ALERT_NOT_FOUND))
  )
    (asserts! (is-authorized-for-health-id health-id) ERR_UNAUTHORIZED)
    (asserts! (is-eq health-id (get health-id alert-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-acknowledged alert-data)) ERR_ALERT_ALREADY_ACKNOWLEDGED)
    
    ;; Update alert as acknowledged
    (map-set alerts
      { alert-id: alert-id }
      (merge alert-data {
        is-acknowledged: true,
        acknowledged-at: burn-block-height
      })
    )
    
    ;; Update user's alert history
    (unwrap-panic (update-user-alert-history health-id))
    
    (ok "Alert acknowledged")
  )
)

;; Health authority broadcast
(define-public (create-health-authority-broadcast 
  (broadcast-type uint)
  (affected-area (string-ascii 100))
  (severity-level uint)
  (alert-content (string-ascii 1000))
  (target-demographics (string-ascii 200))
)
  (let (
    (alert-id (var-get next-alert-id))
  )
    (asserts! (is-health-authority) ERR_UNAUTHORIZED)
    (asserts! (<= severity-level PRIORITY_CRITICAL) ERR_INVALID_PRIORITY)
    
    (map-set health-authority-alerts
      { authority-id: tx-sender, alert-id: alert-id }
      {
        broadcast-type: broadcast-type,
        affected-area: affected-area,
        severity-level: severity-level,
        alert-content: alert-content,
        target-demographics: target-demographics,
        created-at: burn-block-height,
        is-active: true
      }
    )
    
    ;; Set emergency broadcast flag if critical
    (if (is-eq severity-level PRIORITY_CRITICAL)
      (var-set emergency-broadcast-active true)
      true
    )
    
    (var-set next-alert-id (+ alert-id u1))
    (ok alert-id)
  )
)

;; Alert escalation setup
(define-private (setup-alert-escalation 
  (alert-id uint)
  (alert-type uint)
  (current-priority uint)
)
  (let (
    (rule-id (var-get next-rule-id))
    (escalation-time u72) ;; ~12 hours
    (escalated-priority PRIORITY_CRITICAL)
  )
    (map-set escalation-rules
      { rule-id: rule-id }
      {
        alert-type: alert-type,
        initial-priority: current-priority,
        escalation-time: escalation-time,
        escalated-priority: escalated-priority,
        escalation-channel: CHANNEL_ALL,
        is-active: true
      }
    )
    
    (var-set next-rule-id (+ rule-id u1))
    (ok rule-id)
  )
)

;; Analytics and reporting
(define-private (update-daily-analytics)
  (let (
    (today-key burn-block-height) ;; Simplified - would use day-based key in production
    (current-stats (default-to 
      { total-alerts-sent: u0, total-acknowledged: u0, average-response-time: u0, critical-alerts: u0, system-performance: u100 }
      (map-get? alert-analytics { date: today-key })
    ))
  )
    (map-set alert-analytics
      { date: today-key }
      (merge current-stats {
        total-alerts-sent: (+ (get total-alerts-sent current-stats) u1)
      })
    )
    (ok true)
  )
)

(define-private (update-user-alert-history (health-id (string-ascii 64)))
  (let (
    (today-key burn-block-height) ;; Simplified
    (current-history (default-to 
      { total-alerts: u0, high-priority-alerts: u0, acknowledged-alerts: u0, missed-alerts: u0, response-time-avg: u0 }
      (map-get? alert-history { health-id: health-id, date: today-key })
    ))
  )
    (map-set alert-history
      { health-id: health-id, date: today-key }
      (merge current-history {
        acknowledged-alerts: (+ (get acknowledged-alerts current-history) u1)
      })
    )
    (ok true)
  )
)

;; Helper function to convert uint to ascii
(define-private (uint-to-ascii (value uint))
  ;; Simplified conversion - in production would implement proper uint to string conversion
  (if (< value u10)
    (if (is-eq value u0) "0"
    (if (is-eq value u1) "1"
    (if (is-eq value u2) "2"
    (if (is-eq value u3) "3"
    (if (is-eq value u4) "4"
    (if (is-eq value u5) "5"
    (if (is-eq value u6) "6"
    (if (is-eq value u7) "7"
    (if (is-eq value u8) "8"
    (if (is-eq value u9) "9"
    "unknown"))))))))))
    "10+")
)

;; Read-only functions
(define-read-only (get-alert (alert-id uint))
  (map-get? alerts { alert-id: alert-id })
)

(define-read-only (get-active-alerts (health-id (string-ascii 64)))
  ;; Simplified - in production would filter by health-id and active status
  (map-get? alerts { alert-id: u1 })
)

(define-read-only (get-notification-preferences (health-id (string-ascii 64)))
  (map-get? notification-preferences { health-id: health-id })
)

(define-read-only (get-alert-history (health-id (string-ascii 64)) (date uint))
  (map-get? alert-history { health-id: health-id, date: date })
)

(define-read-only (get-system-status)
  {
    alerts-enabled: (var-get system-alerts-enabled),
    emergency-active: (var-get emergency-broadcast-active),
    total-alerts-sent: (var-get total-alerts-sent),
    next-alert-id: (var-get next-alert-id)
  }
)

(define-read-only (get-alert-analytics (date uint))
  (map-get? alert-analytics { date: date })
)

;; Admin functions
(define-public (toggle-system-alerts)
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set system-alerts-enabled (not (var-get system-alerts-enabled)))
    (ok (var-get system-alerts-enabled))
  )
)

(define-public (set-emergency-status (active bool))
  (begin
    (asserts! (is-health-authority) ERR_UNAUTHORIZED)
    (var-set emergency-broadcast-active active)
    (ok active)
  )
)

(define-public (update-default-expiry (new-expiry uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (> new-expiry u0) (err u209))
    (var-set default-alert-expiry new-expiry)
    (ok new-expiry)
  )
)

;; title: alert-system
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

