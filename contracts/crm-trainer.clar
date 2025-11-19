;; title: crm-trainer
;; version: 1.0.0
;; summary: Aviation Crew Resource Management Training Contract
;; description: Conducts CRM training, evaluates teamwork, improves communication, coordinates simulations, and enhances flight safety culture

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-score (err u105))
(define-constant err-already-completed (err u106))

;; Status constants
(define-constant status-scheduled u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-certified u4)

;; Data Variables
(define-data-var training-counter uint u0)
(define-data-var evaluation-counter uint u0)
(define-data-var simulation-counter uint u0)

;; Data Maps
(define-map training-sessions
  uint
  {
    course-name: (string-ascii 100),
    instructor: principal,
    start-block: uint,
    duration-hours: uint,
    status: uint,
    participants-count: uint
  }
)

(define-map crew-attendance
  { session-id: uint, crew-member: principal }
  {
    attended: bool,
    completion-block: (optional uint),
    certificate-issued: bool
  }
)

(define-map teamwork-evaluations
  uint
  {
    session-id: uint,
    crew-member: principal,
    evaluator: principal,
    coordination-score: uint,
    communication-score: uint,
    leadership-score: uint,
    decision-making-score: uint,
    evaluation-block: uint,
    notes: (string-ascii 300)
  }
)

(define-map communication-assessments
  { session-id: uint, crew-member: principal }
  {
    assertiveness: uint,
    clarity: uint,
    listening: uint,
    briefing-quality: uint,
    assessment-block: uint
  }
)

(define-map simulator-sessions
  uint
  {
    scenario-name: (string-ascii 100),
    crew-members: uint,
    facilitator: principal,
    start-block: uint,
    status: uint,
    debrief-completed: bool
  }
)

(define-map safety-culture-metrics
  { organization-id: (string-ascii 50), metric-period: uint }
  {
    reporting-incidents: uint,
    training-participation: uint,
    safety-suggestions: uint,
    just-culture-score: uint,
    measurement-block: uint
  }
)

(define-map trainer-roles
  principal
  { is-trainer: bool, certified-block: uint }
)

(define-map administrator-roles
  principal
  { is-admin: bool, assigned-block: uint }
)

;; Initialize
(map-set administrator-roles contract-owner { is-admin: true, assigned-block: block-height })

;; Private Functions
(define-private (is-administrator (user principal))
  (default-to false (get is-admin (map-get? administrator-roles user)))
)

(define-private (is-trainer (user principal))
  (default-to false (get is-trainer (map-get? trainer-roles user)))
)

(define-private (is-authorized-trainer (user principal))
  (or (is-administrator user) (is-trainer user))
)

;; Public Functions

;; Role Management
(define-public (add-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrator-roles admin { is-admin: true, assigned-block: block-height }))
  )
)

(define-public (certify-trainer (trainer principal))
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (ok (map-set trainer-roles trainer { is-trainer: true, certified-block: block-height }))
  )
)

;; Training Session Management
(define-public (schedule-training-session
  (course-name (string-ascii 100))
  (duration-hours uint)
  (participants-count uint)
)
  (let
    (
      (session-id (+ (var-get training-counter) u1))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (map-set training-sessions session-id
      {
        course-name: course-name,
        instructor: tx-sender,
        start-block: block-height,
        duration-hours: duration-hours,
        status: status-scheduled,
        participants-count: participants-count
      }
    )
    (var-set training-counter session-id)
    (ok session-id)
  )
)

(define-public (update-session-status (session-id uint) (new-status uint))
  (let
    (
      (session (unwrap! (map-get? training-sessions session-id) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (map-set training-sessions session-id (merge session { status: new-status }))
    (ok true)
  )
)

(define-public (record-attendance (session-id uint) (crew-member principal))
  (let
    (
      (session (unwrap! (map-get? training-sessions session-id) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (map-set crew-attendance { session-id: session-id, crew-member: crew-member }
      {
        attended: true,
        completion-block: (some block-height),
        certificate-issued: false
      }
    )
    (ok true)
  )
)

(define-public (issue-certificate (session-id uint) (crew-member principal))
  (let
    (
      (attendance (unwrap! (map-get? crew-attendance { session-id: session-id, crew-member: crew-member }) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (asserts! (get attended attendance) err-unauthorized)
    (map-set crew-attendance { session-id: session-id, crew-member: crew-member }
      (merge attendance { certificate-issued: true })
    )
    (ok true)
  )
)

;; Teamwork Evaluation
(define-public (submit-teamwork-evaluation
  (session-id uint)
  (crew-member principal)
  (coordination-score uint)
  (communication-score uint)
  (leadership-score uint)
  (decision-making-score uint)
  (notes (string-ascii 300))
)
  (let
    (
      (eval-id (+ (var-get evaluation-counter) u1))
      (session (unwrap! (map-get? training-sessions session-id) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (asserts! (and (<= coordination-score u100) (<= communication-score u100) 
                   (<= leadership-score u100) (<= decision-making-score u100)) err-invalid-score)
    (map-set teamwork-evaluations eval-id
      {
        session-id: session-id,
        crew-member: crew-member,
        evaluator: tx-sender,
        coordination-score: coordination-score,
        communication-score: communication-score,
        leadership-score: leadership-score,
        decision-making-score: decision-making-score,
        evaluation-block: block-height,
        notes: notes
      }
    )
    (var-set evaluation-counter eval-id)
    (ok eval-id)
  )
)

;; Communication Assessment
(define-public (assess-communication
  (session-id uint)
  (crew-member principal)
  (assertiveness uint)
  (clarity uint)
  (listening uint)
  (briefing-quality uint)
)
  (let
    (
      (session (unwrap! (map-get? training-sessions session-id) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (asserts! (and (<= assertiveness u100) (<= clarity u100) 
                   (<= listening u100) (<= briefing-quality u100)) err-invalid-score)
    (map-set communication-assessments { session-id: session-id, crew-member: crew-member }
      {
        assertiveness: assertiveness,
        clarity: clarity,
        listening: listening,
        briefing-quality: briefing-quality,
        assessment-block: block-height
      }
    )
    (ok true)
  )
)

;; Simulator Session Management
(define-public (schedule-simulator-session
  (scenario-name (string-ascii 100))
  (crew-members uint)
)
  (let
    (
      (sim-id (+ (var-get simulation-counter) u1))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (map-set simulator-sessions sim-id
      {
        scenario-name: scenario-name,
        crew-members: crew-members,
        facilitator: tx-sender,
        start-block: block-height,
        status: status-scheduled,
        debrief-completed: false
      }
    )
    (var-set simulation-counter sim-id)
    (ok sim-id)
  )
)

(define-public (complete-simulation-debrief (sim-id uint))
  (let
    (
      (session (unwrap! (map-get? simulator-sessions sim-id) err-not-found))
    )
    (asserts! (is-authorized-trainer tx-sender) err-unauthorized)
    (map-set simulator-sessions sim-id (merge session { debrief-completed: true, status: status-completed }))
    (ok true)
  )
)

;; Safety Culture Metrics
(define-public (record-safety-metrics
  (organization-id (string-ascii 50))
  (metric-period uint)
  (reporting-incidents uint)
  (training-participation uint)
  (safety-suggestions uint)
  (just-culture-score uint)
)
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (<= just-culture-score u100) err-invalid-score)
    (map-set safety-culture-metrics { organization-id: organization-id, metric-period: metric-period }
      {
        reporting-incidents: reporting-incidents,
        training-participation: training-participation,
        safety-suggestions: safety-suggestions,
        just-culture-score: just-culture-score,
        measurement-block: block-height
      }
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-training-session (session-id uint))
  (ok (map-get? training-sessions session-id))
)

(define-read-only (get-attendance (session-id uint) (crew-member principal))
  (ok (map-get? crew-attendance { session-id: session-id, crew-member: crew-member }))
)

(define-read-only (get-teamwork-evaluation (eval-id uint))
  (ok (map-get? teamwork-evaluations eval-id))
)

(define-read-only (get-communication-assessment (session-id uint) (crew-member principal))
  (ok (map-get? communication-assessments { session-id: session-id, crew-member: crew-member }))
)

(define-read-only (get-simulator-session (sim-id uint))
  (ok (map-get? simulator-sessions sim-id))
)

(define-read-only (get-safety-metrics (organization-id (string-ascii 50)) (metric-period uint))
  (ok (map-get? safety-culture-metrics { organization-id: organization-id, metric-period: metric-period }))
)

(define-read-only (get-total-training-sessions)
  (ok (var-get training-counter))
)

(define-read-only (get-total-evaluations)
  (ok (var-get evaluation-counter))
)

(define-read-only (get-total-simulations)
  (ok (var-get simulation-counter))
)

(define-read-only (is-authorized-user (user principal))
  (ok (is-authorized-trainer user))
)

(define-read-only (calculate-overall-score (eval-id uint))
  (match (map-get? teamwork-evaluations eval-id)
    evaluation
      (ok (some (/ (+ (get coordination-score evaluation)
                      (get communication-score evaluation)
                      (get leadership-score evaluation)
                      (get decision-making-score evaluation)) u4)))
    (ok none)
  )
)

