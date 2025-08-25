;; Stakeholder Engagement Contract
;; Facilitates communication between stakeholders and management, collects feedback, and provides transparency reporting

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-INPUT (err u401))
(define-constant ERR-RECORD-NOT-FOUND (err u402))
(define-constant ERR-ALREADY-EXISTS (err u403))
(define-constant ERR-INVALID-STATUS (err u404))
(define-constant ERR-ENGAGEMENT-CLOSED (err u405))

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var next-engagement-id uint u1)
(define-data-var next-feedback-id uint u1)
(define-data-var total-stakeholders uint u0)

;; Data Maps
(define-map authorized-moderators principal bool)

(define-map stakeholder-registry
  principal
  {
    stakeholder-type: (string-ascii 50),    ;; "investor", "employee", "customer", "community", "supplier"
    registration-date: uint,
    engagement-level: (string-ascii 20),    ;; "active", "inactive", "blocked"
    total-engagements: uint,
    last-activity: uint
  }
)

(define-map engagement-sessions
  uint  ;; engagement-id
  {
    company: principal,
    session-title: (string-ascii 100),
    session-type: (string-ascii 50),        ;; "town-hall", "survey", "consultation", "feedback"
    start-date: uint,
    end-date: uint,
    target-stakeholders: (string-ascii 100), ;; Comma-separated stakeholder types
    participation-count: uint,
    status: (string-ascii 20),              ;; "planned", "active", "completed", "cancelled"
    created-by: principal,
    created-at: uint
  }
)

(define-map stakeholder-feedback
  uint  ;; feedback-id
  {
    engagement-id: uint,
    stakeholder: principal,
    feedback-type: (string-ascii 50),       ;; "concern", "suggestion", "complaint", "praise"
    feedback-category: (string-ascii 50),   ;; "environmental", "social", "governance", "general"
    feedback-text: (string-ascii 500),
    priority-level: (string-ascii 20),      ;; "low", "medium", "high", "critical"
    status: (string-ascii 20),              ;; "submitted", "reviewed", "responded", "resolved"
    submitted-at: uint,
    response-text: (string-ascii 500),
    responded-at: uint,
    responded-by: principal
  }
)

(define-map transparency-reports
  {company: principal, report-period: uint}
  {
    report-title: (string-ascii 100),
    report-type: (string-ascii 50),         ;; "quarterly", "annual", "special"
    environmental-summary: (string-ascii 500),
    social-summary: (string-ascii 500),
    governance-summary: (string-ascii 500),
    stakeholder-engagement-summary: (string-ascii 500),
    published-date: uint,
    public-access: bool,
    download-count: uint
  }
)

(define-map communication-channels
  {company: principal, channel-type: (string-ascii 50)}
  {
    channel-name: (string-ascii 100),
    channel-description: (string-ascii 200),
    is-active: bool,
    moderator: principal,
    participant-count: uint,
    last-activity: uint,
    created-at: uint
  }
)

(define-map stakeholder-surveys
  {company: principal, survey-id: uint}
  {
    survey-title: (string-ascii 100),
    survey-description: (string-ascii 300),
    target-audience: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    total-responses: uint,
    average-satisfaction: uint,             ;; Score out of 100
    key-findings: (string-ascii 500),
    status: (string-ascii 20)               ;; "draft", "active", "completed", "archived"
  }
)

;; Authorization Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

(define-public (authorize-moderator (moderator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-set authorized-moderators moderator true)
    (ok true)
  )
)

(define-public (revoke-moderator (moderator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-delete authorized-moderators moderator)
    (ok true)
  )
)

;; Stakeholder Registration Functions
(define-public (register-stakeholder
  (stakeholder principal)
  (stakeholder-type (string-ascii 50))
)
  (begin
    (asserts! (is-none (map-get? stakeholder-registry stakeholder)) ERR-ALREADY-EXISTS)

    (map-set stakeholder-registry
      stakeholder
      {
        stakeholder-type: stakeholder-type,
        registration-date: block-height,
        engagement-level: "active",
        total-engagements: u0,
        last-activity: block-height
      }
    )

    (var-set total-stakeholders (+ (var-get total-stakeholders) u1))
    (ok true)
  )
)

(define-public (update-stakeholder-status
  (stakeholder principal)
  (engagement-level (string-ascii 20))
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
      (existing-stakeholder (map-get? stakeholder-registry stakeholder))
    )
    (asserts! is-authorized ERR-NOT-AUTHORIZED)
    (asserts! (is-some existing-stakeholder) ERR-RECORD-NOT-FOUND)

    (map-set stakeholder-registry
      stakeholder
      (merge (unwrap-panic existing-stakeholder) {engagement-level: engagement-level})
    )
    (ok true)
  )
)

;; Engagement Session Functions
(define-public (create-engagement-session
  (company principal)
  (session-title (string-ascii 100))
  (session-type (string-ascii 50))
  (start-date uint)
  (end-date uint)
  (target-stakeholders (string-ascii 100))
)
  (let
    (
      (engagement-id (var-get next-engagement-id))
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
    )
    (asserts! (or is-authorized (is-eq tx-sender company)) ERR-NOT-AUTHORIZED)
    (asserts! (> end-date start-date) ERR-INVALID-INPUT)
    (asserts! (> start-date block-height) ERR-INVALID-INPUT)

    (map-set engagement-sessions
      engagement-id
      {
        company: company,
        session-title: session-title,
        session-type: session-type,
        start-date: start-date,
        end-date: end-date,
        target-stakeholders: target-stakeholders,
        participation-count: u0,
        status: "planned",
        created-by: tx-sender,
        created-at: block-height
      }
    )

    (var-set next-engagement-id (+ engagement-id u1))
    (ok engagement-id)
  )
)

(define-public (update-engagement-status
  (engagement-id uint)
  (new-status (string-ascii 20))
  (participation-count uint)
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
      (existing-session (map-get? engagement-sessions engagement-id))
    )
    (asserts! is-authorized ERR-NOT-AUTHORIZED)
    (asserts! (is-some existing-session) ERR-RECORD-NOT-FOUND)

    (map-set engagement-sessions
      engagement-id
      (merge (unwrap-panic existing-session)
        {
          status: new-status,
          participation-count: participation-count
        }
      )
    )
    (ok true)
  )
)

;; Feedback Functions
(define-public (submit-feedback
  (engagement-id uint)
  (feedback-type (string-ascii 50))
  (feedback-category (string-ascii 50))
  (feedback-text (string-ascii 500))
  (priority-level (string-ascii 20))
)
  (let
    (
      (feedback-id (var-get next-feedback-id))
      (engagement-session (map-get? engagement-sessions engagement-id))
      (stakeholder-data (map-get? stakeholder-registry tx-sender))
    )
    (asserts! (is-some engagement-session) ERR-RECORD-NOT-FOUND)
    (asserts! (is-some stakeholder-data) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get engagement-level (unwrap-panic stakeholder-data)) "active") ERR-NOT-AUTHORIZED)

    (map-set stakeholder-feedback
      feedback-id
      {
        engagement-id: engagement-id,
        stakeholder: tx-sender,
        feedback-type: feedback-type,
        feedback-category: feedback-category,
        feedback-text: feedback-text,
        priority-level: priority-level,
        status: "submitted",
        submitted-at: block-height,
        response-text: "",
        responded-at: u0,
        responded-by: tx-sender  ;; Placeholder, will be updated when responded
      }
    )

    ;; Update stakeholder activity
    (map-set stakeholder-registry
      tx-sender
      (merge (unwrap-panic stakeholder-data)
        {
          total-engagements: (+ (get total-engagements (unwrap-panic stakeholder-data)) u1),
          last-activity: block-height
        }
      )
    )

    (var-set next-feedback-id (+ feedback-id u1))
    (ok feedback-id)
  )
)

(define-public (respond-to-feedback
  (feedback-id uint)
  (response-text (string-ascii 500))
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
      (existing-feedback (map-get? stakeholder-feedback feedback-id))
    )
    (asserts! is-authorized ERR-NOT-AUTHORIZED)
    (asserts! (is-some existing-feedback) ERR-RECORD-NOT-FOUND)

    (map-set stakeholder-feedback
      feedback-id
      (merge (unwrap-panic existing-feedback)
        {
          response-text: response-text,
          status: "responded",
          responded-at: block-height,
          responded-by: tx-sender
        }
      )
    )
    (ok true)
  )
)

;; Transparency Reporting Functions
(define-public (publish-transparency-report
  (company principal)
  (report-period uint)
  (report-title (string-ascii 100))
  (report-type (string-ascii 50))
  (environmental-summary (string-ascii 500))
  (social-summary (string-ascii 500))
  (governance-summary (string-ascii 500))
  (stakeholder-engagement-summary (string-ascii 500))
  (public-access bool)
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
    )
    (asserts! (or is-authorized (is-eq tx-sender company)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? transparency-reports {company: company, report-period: report-period})) ERR-ALREADY-EXISTS)

    (map-set transparency-reports
      {company: company, report-period: report-period}
      {
        report-title: report-title,
        report-type: report-type,
        environmental-summary: environmental-summary,
        social-summary: social-summary,
        governance-summary: governance-summary,
        stakeholder-engagement-summary: stakeholder-engagement-summary,
        published-date: block-height,
        public-access: public-access,
        download-count: u0
      }
    )
    (ok true)
  )
)

(define-public (increment-report-downloads (company principal) (report-period uint))
  (let
    (
      (existing-report (map-get? transparency-reports {company: company, report-period: report-period}))
    )
    (asserts! (is-some existing-report) ERR-RECORD-NOT-FOUND)
    (asserts! (get public-access (unwrap-panic existing-report)) ERR-NOT-AUTHORIZED)

    (map-set transparency-reports
      {company: company, report-period: report-period}
      (merge (unwrap-panic existing-report)
        {download-count: (+ (get download-count (unwrap-panic existing-report)) u1)}
      )
    )
    (ok true)
  )
)

;; Communication Channel Functions
(define-public (create-communication-channel
  (company principal)
  (channel-type (string-ascii 50))
  (channel-name (string-ascii 100))
  (channel-description (string-ascii 200))
  (moderator principal)
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
    )
    (asserts! (or is-authorized (is-eq tx-sender company)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? communication-channels {company: company, channel-type: channel-type})) ERR-ALREADY-EXISTS)

    (map-set communication-channels
      {company: company, channel-type: channel-type}
      {
        channel-name: channel-name,
        channel-description: channel-description,
        is-active: true,
        moderator: moderator,
        participant-count: u0,
        last-activity: block-height,
        created-at: block-height
      }
    )
    (ok true)
  )
)

;; Survey Functions
(define-public (create-stakeholder-survey
  (company principal)
  (survey-id uint)
  (survey-title (string-ascii 100))
  (survey-description (string-ascii 300))
  (target-audience (string-ascii 100))
  (start-date uint)
  (end-date uint)
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
    )
    (asserts! (or is-authorized (is-eq tx-sender company)) ERR-NOT-AUTHORIZED)
    (asserts! (> end-date start-date) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? stakeholder-surveys {company: company, survey-id: survey-id})) ERR-ALREADY-EXISTS)

    (map-set stakeholder-surveys
      {company: company, survey-id: survey-id}
      {
        survey-title: survey-title,
        survey-description: survey-description,
        target-audience: target-audience,
        start-date: start-date,
        end-date: end-date,
        total-responses: u0,
        average-satisfaction: u0,
        key-findings: "",
        status: "draft"
      }
    )
    (ok true)
  )
)

(define-public (update-survey-results
  (company principal)
  (survey-id uint)
  (total-responses uint)
  (average-satisfaction uint)
  (key-findings (string-ascii 500))
  (status (string-ascii 20))
)
  (let
    (
      (is-authorized (default-to false (map-get? authorized-moderators tx-sender)))
      (existing-survey (map-get? stakeholder-surveys {company: company, survey-id: survey-id}))
    )
    (asserts! (or is-authorized (is-eq tx-sender company)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some existing-survey) ERR-RECORD-NOT-FOUND)
    (asserts! (<= average-satisfaction u100) ERR-INVALID-INPUT)

    (map-set stakeholder-surveys
      {company: company, survey-id: survey-id}
      (merge (unwrap-panic existing-survey)
        {
          total-responses: total-responses,
          average-satisfaction: average-satisfaction,
          key-findings: key-findings,
          status: status
        }
      )
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-stakeholder-info (stakeholder principal))
  (map-get? stakeholder-registry stakeholder)
)

(define-read-only (get-engagement-session (engagement-id uint))
  (map-get? engagement-sessions engagement-id)
)

(define-read-only (get-feedback (feedback-id uint))
  (map-get? stakeholder-feedback feedback-id)
)

(define-read-only (get-transparency-report (company principal) (report-period uint))
  (map-get? transparency-reports {company: company, report-period: report-period})
)

(define-read-only (get-communication-channel (company principal) (channel-type (string-ascii 50)))
  (map-get? communication-channels {company: company, channel-type: channel-type})
)

(define-read-only (get-stakeholder-survey (company principal) (survey-id uint))
  (map-get? stakeholder-surveys {company: company, survey-id: survey-id})
)

(define-read-only (get-total-stakeholders)
  (var-get total-stakeholders)
)

(define-read-only (is-authorized-moderator (moderator principal))
  (default-to false (map-get? authorized-moderators moderator))
)
