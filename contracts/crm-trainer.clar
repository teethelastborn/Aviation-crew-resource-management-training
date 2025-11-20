;; CRM Trainer Contract
;; Conduct CRM training, evaluate teamwork, improve communication, coordinate simulations, and enhance flight safety culture

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-course-full (err u105))
(define-constant err-not-enrolled (err u106))
(define-constant err-already-certified (err u107))

;; Data Variables
(define-data-var course-id-nonce uint u0)
(define-data-var enrollment-id-nonce uint u0)
(define-data-var assessment-id-nonce uint u0)
(define-data-var simulation-id-nonce uint u0)
(define-data-var certificate-id-nonce uint u0)

;; Data Maps

;; Training Courses
(define-map courses
    uint
    {
        title: (string-ascii 100),
        instructor: principal,
        duration-hours: uint,
        max-participants: uint,
        current-participants: uint,
        status: (string-ascii 20),
        created-at: uint
    }
)

;; Enrollments
(define-map enrollments
    uint
    {
        course-id: uint,
        participant: principal,
        enrolled-at: uint,
        completion-status: (string-ascii 20),
        completion-date: (optional uint)
    }
)

;; Participant enrollment tracking
(define-map participant-courses
    {participant: principal, course-id: uint}
    bool
)

;; Competency Assessments
(define-map assessments
    uint
    {
        enrollment-id: uint,
        participant: principal,
        assessor: principal,
        teamwork-score: uint,
        communication-score: uint,
        decision-making-score: uint,
        leadership-score: uint,
        overall-score: uint,
        assessment-date: uint,
        notes: (string-ascii 200)
    }
)

;; Simulations
(define-map simulations
    uint
    {
        course-id: uint,
        scenario-name: (string-ascii 100),
        coordinator: principal,
        scheduled-date: uint,
        status: (string-ascii 20),
        participants-count: uint
    }
)

;; Simulation Participation
(define-map simulation-participants
    {simulation-id: uint, participant: principal}
    {
        performance-rating: uint,
        role: (string-ascii 50),
        feedback: (string-ascii 200)
    }
)

;; Certificates
(define-map certificates
    uint
    {
        participant: principal,
        course-id: uint,
        issue-date: uint,
        expiry-date: uint,
        certificate-hash: (buff 32),
        status: (string-ascii 20)
    }
)

;; Authorized instructors
(define-map authorized-instructors principal bool)

;; Read-only functions

(define-read-only (get-course (course-id uint))
    (map-get? courses course-id)
)

(define-read-only (get-enrollment (enrollment-id uint))
    (map-get? enrollments enrollment-id)
)

(define-read-only (get-assessment (assessment-id uint))
    (map-get? assessments assessment-id)
)

(define-read-only (get-simulation (simulation-id uint))
    (map-get? simulations simulation-id)
)

(define-read-only (get-certificate (certificate-id uint))
    (map-get? certificates certificate-id)
)

(define-read-only (is-authorized-instructor (instructor principal))
    (default-to false (map-get? authorized-instructors instructor))
)

(define-read-only (is-participant-enrolled (participant principal) (course-id uint))
    (default-to false (map-get? participant-courses {participant: participant, course-id: course-id}))
)

(define-read-only (get-simulation-participant (simulation-id uint) (participant principal))
    (map-get? simulation-participants {simulation-id: simulation-id, participant: participant})
)

;; Public functions

;; Authorize instructor
(define-public (authorize-instructor (instructor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-instructors instructor true))
    )
)

;; Revoke instructor authorization
(define-public (revoke-instructor (instructor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-instructors instructor false))
    )
)

;; Create training course
(define-public (create-course (title (string-ascii 100)) (duration-hours uint) (max-participants uint))
    (let
        (
            (new-course-id (+ (var-get course-id-nonce) u1))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (map-set courses new-course-id
            {
                title: title,
                instructor: tx-sender,
                duration-hours: duration-hours,
                max-participants: max-participants,
                current-participants: u0,
                status: "active",
                created-at: block-height
            }
        )
        (var-set course-id-nonce new-course-id)
        (ok new-course-id)
    )
)

;; Enroll participant in course
(define-public (enroll-participant (course-id uint) (participant principal))
    (let
        (
            (course (unwrap! (map-get? courses course-id) err-not-found))
            (new-enrollment-id (+ (var-get enrollment-id-nonce) u1))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (asserts! (is-eq (get status course) "active") err-invalid-status)
        (asserts! (< (get current-participants course) (get max-participants course)) err-course-full)
        (asserts! (not (is-participant-enrolled participant course-id)) err-already-exists)
        
        (map-set enrollments new-enrollment-id
            {
                course-id: course-id,
                participant: participant,
                enrolled-at: block-height,
                completion-status: "enrolled",
                completion-date: none
            }
        )
        (map-set participant-courses {participant: participant, course-id: course-id} true)
        (map-set courses course-id (merge course {current-participants: (+ (get current-participants course) u1)}))
        (var-set enrollment-id-nonce new-enrollment-id)
        (ok new-enrollment-id)
    )
)

;; Record competency assessment
(define-public (record-assessment 
    (enrollment-id uint)
    (teamwork-score uint)
    (communication-score uint)
    (decision-making-score uint)
    (leadership-score uint)
    (notes (string-ascii 200))
)
    (let
        (
            (enrollment (unwrap! (map-get? enrollments enrollment-id) err-not-found))
            (new-assessment-id (+ (var-get assessment-id-nonce) u1))
            (overall-score (/ (+ teamwork-score communication-score decision-making-score leadership-score) u4))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (map-set assessments new-assessment-id
            {
                enrollment-id: enrollment-id,
                participant: (get participant enrollment),
                assessor: tx-sender,
                teamwork-score: teamwork-score,
                communication-score: communication-score,
                decision-making-score: decision-making-score,
                leadership-score: leadership-score,
                overall-score: overall-score,
                assessment-date: block-height,
                notes: notes
            }
        )
        (var-set assessment-id-nonce new-assessment-id)
        (ok new-assessment-id)
    )
)

;; Create simulation
(define-public (create-simulation (course-id uint) (scenario-name (string-ascii 100)) (scheduled-date uint))
    (let
        (
            (course (unwrap! (map-get? courses course-id) err-not-found))
            (new-simulation-id (+ (var-get simulation-id-nonce) u1))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (map-set simulations new-simulation-id
            {
                course-id: course-id,
                scenario-name: scenario-name,
                coordinator: tx-sender,
                scheduled-date: scheduled-date,
                status: "scheduled",
                participants-count: u0
            }
        )
        (var-set simulation-id-nonce new-simulation-id)
        (ok new-simulation-id)
    )
)

;; Record simulation participation
(define-public (record-simulation-participation
    (simulation-id uint)
    (participant principal)
    (performance-rating uint)
    (role (string-ascii 50))
    (feedback (string-ascii 200))
)
    (let
        (
            (simulation (unwrap! (map-get? simulations simulation-id) err-not-found))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (asserts! (is-participant-enrolled participant (get course-id simulation)) err-not-enrolled)
        (map-set simulation-participants {simulation-id: simulation-id, participant: participant}
            {
                performance-rating: performance-rating,
                role: role,
                feedback: feedback
            }
        )
        (map-set simulations simulation-id (merge simulation {participants-count: (+ (get participants-count simulation) u1)}))
        (ok true)
    )
)

;; Issue certificate
(define-public (issue-certificate (participant principal) (course-id uint) (expiry-date uint) (certificate-hash (buff 32)))
    (let
        (
            (new-certificate-id (+ (var-get certificate-id-nonce) u1))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (asserts! (is-participant-enrolled participant course-id) err-not-enrolled)
        (map-set certificates new-certificate-id
            {
                participant: participant,
                course-id: course-id,
                issue-date: block-height,
                expiry-date: expiry-date,
                certificate-hash: certificate-hash,
                status: "active"
            }
        )
        (var-set certificate-id-nonce new-certificate-id)
        (ok new-certificate-id)
    )
)

;; Mark course completion
(define-public (complete-enrollment (enrollment-id uint))
    (let
        (
            (enrollment (unwrap! (map-get? enrollments enrollment-id) err-not-found))
        )
        (asserts! (is-authorized-instructor tx-sender) err-unauthorized)
        (map-set enrollments enrollment-id (merge enrollment 
            {
                completion-status: "completed",
                completion-date: (some block-height)
            }
        ))
        (ok true)
    )
)

;; Update course status
(define-public (update-course-status (course-id uint) (new-status (string-ascii 20)))
    (let
        (
            (course (unwrap! (map-get? courses course-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get instructor course)) err-unauthorized)
        (map-set courses course-id (merge course {status: new-status}))
        (ok true)
    )
)
