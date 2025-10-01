;; title: progress-tracker
;; version: 1.0.0
;; summary: Smart contract for tracking learner progress and providing insights
;; description: Records progress snapshots, aggregates statistics, and provides analytics for language learning progress

;; constants
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-duplicate-entry (err u204))
(define-constant err-invalid-score (err u205))
(define-constant err-invalid-skill-level (err u206))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var snapshot-id-nonce uint u0)

;; data maps
(define-map progress-snapshots
  { snapshot-id: uint }
  {
    learner: principal,
    skill-level: uint,
    total-lessons-completed: uint,
    total-study-time: uint,
    average-score: uint,
    language-focus: (string-ascii 50),
    strengths: (list 5 (string-ascii 30)),
    weaknesses: (list 5 (string-ascii 30)),
    created-at: uint,
    metadata-hash: (string-ascii 64)
  }
)

(define-map learner-latest-snapshot
  { learner: principal }
  { latest-snapshot-id: uint, total-snapshots: uint }
)

(define-map daily-activity
  { learner: principal, date: uint }
  {
    lessons-completed: uint,
    study-time: uint,
    average-score: uint,
    active: bool
  }
)

(define-map skill-progression
  { learner: principal, skill-type: (string-ascii 30) }
  {
    current-level: uint,
    progress-points: uint,
    last-updated: uint,
    milestone-reached: bool
  }
)

(define-map learner-achievements
  { learner: principal, achievement-type: (string-ascii 50) }
  {
    unlocked-at: uint,
    value: uint,
    description: (string-ascii 200)
  }
)

;; public functions
(define-public (create-progress-snapshot 
    (skill-level uint) 
    (total-lessons-completed uint) 
    (total-study-time uint) 
    (average-score uint)
    (language-focus (string-ascii 50))
    (strengths (list 5 (string-ascii 30)))
    (weaknesses (list 5 (string-ascii 30)))
    (metadata-hash (string-ascii 64))
  )
  (let
    (
      (snapshot-id (+ (var-get snapshot-id-nonce) u1))
      (current-learner-data (default-to { latest-snapshot-id: u0, total-snapshots: u0 }
                                       (map-get? learner-latest-snapshot { learner: tx-sender })))
    )
    (asserts! (and (>= skill-level u1) (<= skill-level u10)) err-invalid-skill-level)
    (asserts! (<= average-score u100) err-invalid-score)
    (asserts! (> (len language-focus) u0) err-invalid-input)
    (asserts! (> (len metadata-hash) u0) err-invalid-input)
    
    (map-set progress-snapshots
      { snapshot-id: snapshot-id }
      {
        learner: tx-sender,
        skill-level: skill-level,
        total-lessons-completed: total-lessons-completed,
        total-study-time: total-study-time,
        average-score: average-score,
        language-focus: language-focus,
        strengths: strengths,
        weaknesses: weaknesses,
        created-at: stacks-block-height,
        metadata-hash: metadata-hash
      }
    )
    
    (map-set learner-latest-snapshot
      { learner: tx-sender }
      {
        latest-snapshot-id: snapshot-id,
        total-snapshots: (+ (get total-snapshots current-learner-data) u1)
      }
    )
    
    (var-set snapshot-id-nonce snapshot-id)
    (ok snapshot-id)
  )
)

(define-public (update-daily-activity (date uint) (lessons-completed uint) (study-time uint) (average-score uint))
  (begin
    (asserts! (<= average-score u100) err-invalid-score)
    (asserts! (> date u0) err-invalid-input)
    
    (map-set daily-activity
      { learner: tx-sender, date: date }
      {
        lessons-completed: lessons-completed,
        study-time: study-time,
        average-score: average-score,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (update-skill-progression (skill-type (string-ascii 30)) (current-level uint) (progress-points uint))
  (let
    (
      (existing-skill (map-get? skill-progression { learner: tx-sender, skill-type: skill-type }))
      (milestone-reached (and (is-some existing-skill) 
                             (> current-level (get current-level (unwrap-panic existing-skill)))))
    )
    (asserts! (and (>= current-level u1) (<= current-level u10)) err-invalid-skill-level)
    (asserts! (> (len skill-type) u0) err-invalid-input)
    
    (map-set skill-progression
      { learner: tx-sender, skill-type: skill-type }
      {
        current-level: current-level,
        progress-points: progress-points,
        last-updated: stacks-block-height,
        milestone-reached: milestone-reached
      }
    )
    (ok milestone-reached)
  )
)

(define-public (unlock-achievement (achievement-type (string-ascii 50)) (value uint) (description (string-ascii 200)))
  (let
    (
      (existing-achievement (map-get? learner-achievements { learner: tx-sender, achievement-type: achievement-type }))
    )
    (asserts! (is-none existing-achievement) err-duplicate-entry)
    (asserts! (> (len achievement-type) u0) err-invalid-input)
    
    (map-set learner-achievements
      { learner: tx-sender, achievement-type: achievement-type }
      {
        unlocked-at: stacks-block-height,
        value: value,
        description: description
      }
    )
    (ok true)
  )
)

(define-public (batch-update-skills (skill-updates (list 10 { skill-type: (string-ascii 30), level: uint, points: uint })))
  (begin
    (asserts! (> (len skill-updates) u0) err-invalid-input)
    (ok (map batch-update-single-skill skill-updates))
  )
)

;; read only functions
(define-read-only (get-progress-snapshot (snapshot-id uint))
  (map-get? progress-snapshots { snapshot-id: snapshot-id })
)

(define-read-only (get-learner-latest-snapshot (learner principal))
  (let
    (
      (learner-data (map-get? learner-latest-snapshot { learner: learner }))
    )
    (match learner-data
      latest-info (map-get? progress-snapshots { snapshot-id: (get latest-snapshot-id latest-info) })
      none
    )
  )
)

(define-read-only (get-daily-activity (learner principal) (date uint))
  (default-to { lessons-completed: u0, study-time: u0, average-score: u0, active: false }
             (map-get? daily-activity { learner: learner, date: date }))
)

(define-read-only (get-skill-progression (learner principal) (skill-type (string-ascii 30)))
  (default-to { current-level: u1, progress-points: u0, last-updated: u0, milestone-reached: false }
             (map-get? skill-progression { learner: learner, skill-type: skill-type }))
)

(define-read-only (get-learner-achievement (learner principal) (achievement-type (string-ascii 50)))
  (map-get? learner-achievements { learner: learner, achievement-type: achievement-type })
)

(define-read-only (get-learner-snapshot-count (learner principal))
  (default-to { latest-snapshot-id: u0, total-snapshots: u0 }
             (map-get? learner-latest-snapshot { learner: learner }))
)

(define-read-only (get-current-snapshot-id)
  (var-get snapshot-id-nonce)
)

(define-read-only (calculate-learning-streak (learner principal) (start-date uint) (end-date uint))
  (let
    (
      (date-diff (if (>= end-date start-date) (- end-date start-date) u0))
    )
    ;; Simplified streak calculation without recursive function
    (if (<= date-diff u30) ;; Max 30 days for performance
        date-diff
        u30)
  )
)

(define-read-only (get-skill-summary (learner principal))
  (let
    (
      (latest-snapshot (get-learner-latest-snapshot learner))
    )
    (match latest-snapshot
      snapshot {
        skill-level: (get skill-level snapshot),
        language-focus: (get language-focus snapshot),
        total-lessons: (get total-lessons-completed snapshot),
        average-score: (get average-score snapshot),
        last-updated: (get created-at snapshot)
      }
      { skill-level: u1, language-focus: "", total-lessons: u0, average-score: u0, last-updated: u0 }
    )
  )
)

(define-read-only (get-progress-trend (learner principal))
  (let
    (
      (latest-data (get-learner-latest-snapshot learner))
      (snapshot-count (get total-snapshots (get-learner-snapshot-count learner)))
    )
    (match latest-data
      current-snapshot {
        current-level: (get skill-level current-snapshot),
        lessons-completed: (get total-lessons-completed current-snapshot),
        study-time: (get total-study-time current-snapshot),
        snapshot-count: snapshot-count,
        trend: (if (> snapshot-count u1) "improving" "new")
      }
      {
        current-level: u1,
        lessons-completed: u0,
        study-time: u0,
        snapshot-count: u0,
        trend: "no-data"
      }
    )
  )
)

;; private functions
(define-private (batch-update-single-skill (skill-update { skill-type: (string-ascii 30), level: uint, points: uint }))
  (update-skill-progression (get skill-type skill-update) (get level skill-update) (get points skill-update))
)

