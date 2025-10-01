;; title: lesson-generator
;; version: 1.0.0
;; summary: Smart contract for creating, managing, and enrolling in language lessons
;; description: Handles lesson templates, enrollments, and completion tracking for an AI-powered language tutor

;; constants
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-enrolled (err u102))
(define-constant err-not-enrolled (err u103))
(define-constant err-lesson-not-published (err u104))
(define-constant err-invalid-score (err u105))
(define-constant err-lesson-exists (err u106))
(define-constant err-invalid-difficulty (err u107))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var lesson-id-nonce uint u0)

;; data maps
(define-map lessons
  { lesson-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    difficulty: uint,
    metadata-hash: (string-ascii 64),
    creator: principal,
    is-published: bool,
    created-at: uint
  }
)

(define-map lesson-enrollments
  { lesson-id: uint, learner: principal }
  {
    enrolled-at: uint,
    completed: bool,
    score: uint,
    completed-at: (optional uint)
  }
)

(define-map learner-lesson-count
  { learner: principal }
  { total-lessons: uint, completed-lessons: uint }
)

(define-map lesson-stats
  { lesson-id: uint }
  { total-enrollments: uint, total-completions: uint, average-score: uint }
)

;; public functions
(define-public (create-lesson (title (string-ascii 100)) (description (string-ascii 500)) (difficulty uint) (metadata-hash (string-ascii 64)))
  (let
    (
      (lesson-id (+ (var-get lesson-id-nonce) u1))
    )
    (asserts! (and (>= difficulty u1) (<= difficulty u5)) err-invalid-difficulty)
    (asserts! (> (len title) u0) err-not-found)
    (asserts! (> (len metadata-hash) u0) err-not-found)
    
    (map-set lessons
      { lesson-id: lesson-id }
      {
        title: title,
        description: description,
        difficulty: difficulty,
        metadata-hash: metadata-hash,
        creator: tx-sender,
        is-published: false,
        created-at: stacks-block-height
      }
    )
    
    (map-set lesson-stats
      { lesson-id: lesson-id }
      { total-enrollments: u0, total-completions: u0, average-score: u0 }
    )
    
    (var-set lesson-id-nonce lesson-id)
    (ok lesson-id)
  )
)

(define-public (publish-lesson (lesson-id uint))
  (let
    (
      (lesson-data (unwrap! (map-get? lessons { lesson-id: lesson-id }) err-not-found))
    )
    (asserts! (is-eq (get creator lesson-data) tx-sender) err-owner-only)
    
    (map-set lessons
      { lesson-id: lesson-id }
      (merge lesson-data { is-published: true })
    )
    (ok true)
  )
)

(define-public (enroll-in-lesson (lesson-id uint))
  (let
    (
      (lesson-data (unwrap! (map-get? lessons { lesson-id: lesson-id }) err-not-found))
      (existing-enrollment (map-get? lesson-enrollments { lesson-id: lesson-id, learner: tx-sender }))
      (current-stats (default-to { total-lessons: u0, completed-lessons: u0 }
                                 (map-get? learner-lesson-count { learner: tx-sender })))
      (lesson-stats-data (default-to { total-enrollments: u0, total-completions: u0, average-score: u0 }
                                    (map-get? lesson-stats { lesson-id: lesson-id })))
    )
    (asserts! (get is-published lesson-data) err-lesson-not-published)
    (asserts! (is-none existing-enrollment) err-already-enrolled)
    
    (map-set lesson-enrollments
      { lesson-id: lesson-id, learner: tx-sender }
      {
        enrolled-at: stacks-block-height,
        completed: false,
        score: u0,
        completed-at: none
      }
    )
    
    (map-set learner-lesson-count
      { learner: tx-sender }
      {
        total-lessons: (+ (get total-lessons current-stats) u1),
        completed-lessons: (get completed-lessons current-stats)
      }
    )
    
    (map-set lesson-stats
      { lesson-id: lesson-id }
      {
        total-enrollments: (+ (get total-enrollments lesson-stats-data) u1),
        total-completions: (get total-completions lesson-stats-data),
        average-score: (get average-score lesson-stats-data)
      }
    )
    
    (ok true)
  )
)

(define-public (submit-lesson-result (lesson-id uint) (score uint))
  (let
    (
      (enrollment-data (unwrap! (map-get? lesson-enrollments { lesson-id: lesson-id, learner: tx-sender }) err-not-enrolled))
      (current-stats (default-to { total-lessons: u0, completed-lessons: u0 }
                                 (map-get? learner-lesson-count { learner: tx-sender })))
      (lesson-stats-data (default-to { total-enrollments: u0, total-completions: u0, average-score: u0 }
                                    (map-get? lesson-stats { lesson-id: lesson-id })))
      (new-completions (+ (get total-completions lesson-stats-data) u1))
      (current-total-score (* (get average-score lesson-stats-data) (get total-completions lesson-stats-data)))
      (new-average (if (> new-completions u0) (/ (+ current-total-score score) new-completions) u0))
    )
    (asserts! (<= score u100) err-invalid-score)
    (asserts! (not (get completed enrollment-data)) err-not-found)
    
    (map-set lesson-enrollments
      { lesson-id: lesson-id, learner: tx-sender }
      (merge enrollment-data {
        completed: true,
        score: score,
        completed-at: (some stacks-block-height)
      })
    )
    
    (map-set learner-lesson-count
      { learner: tx-sender }
      {
        total-lessons: (get total-lessons current-stats),
        completed-lessons: (+ (get completed-lessons current-stats) u1)
      }
    )
    
    (map-set lesson-stats
      { lesson-id: lesson-id }
      {
        total-enrollments: (get total-enrollments lesson-stats-data),
        total-completions: new-completions,
        average-score: new-average
      }
    )
    
    (ok true)
  )
)

(define-public (update-lesson-metadata (lesson-id uint) (new-metadata-hash (string-ascii 64)))
  (let
    (
      (lesson-data (unwrap! (map-get? lessons { lesson-id: lesson-id }) err-not-found))
    )
    (asserts! (is-eq (get creator lesson-data) tx-sender) err-owner-only)
    (asserts! (> (len new-metadata-hash) u0) err-not-found)
    
    (map-set lessons
      { lesson-id: lesson-id }
      (merge lesson-data { metadata-hash: new-metadata-hash })
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-lesson (lesson-id uint))
  (map-get? lessons { lesson-id: lesson-id })
)

(define-read-only (get-enrollment (lesson-id uint) (learner principal))
  (map-get? lesson-enrollments { lesson-id: lesson-id, learner: learner })
)

(define-read-only (get-learner-stats (learner principal))
  (default-to { total-lessons: u0, completed-lessons: u0 }
             (map-get? learner-lesson-count { learner: learner }))
)

(define-read-only (get-lesson-stats (lesson-id uint))
  (default-to { total-enrollments: u0, total-completions: u0, average-score: u0 }
             (map-get? lesson-stats { lesson-id: lesson-id }))
)

(define-read-only (get-current-lesson-id)
  (var-get lesson-id-nonce)
)

(define-read-only (is-learner-enrolled (lesson-id uint) (learner principal))
  (is-some (map-get? lesson-enrollments { lesson-id: lesson-id, learner: learner }))
)

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-learner-completion-rate (learner principal))
  (let
    (
      (stats (get-learner-stats learner))
    )
    (if (> (get total-lessons stats) u0)
        (/ (* (get completed-lessons stats) u100) (get total-lessons stats))
        u0)
  )
)

