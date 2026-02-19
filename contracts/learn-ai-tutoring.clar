;; LearnAI Tutoring System - Blockchain-based Adaptive Learning Platform
;; A comprehensive smart contract for managing students, lessons, progress tracking, and achievements

;; ===========================================
;; CONSTANTS
;; ===========================================

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_PREREQUISITES_NOT_MET (err u104))
(define-constant ERR_INSUFFICIENT_SCORE (err u105))
(define-constant ERR_LESSON_NOT_COMPLETED (err u106))

;; System constants
(define-constant MAX_DIFFICULTY u10)
(define-constant MIN_DIFFICULTY u1)
(define-constant PASSING_SCORE u70)
(define-constant MAX_ATTEMPTS u5)
(define-constant CONTRACT_OWNER tx-sender)

;; Achievement types
(define-constant ACHIEVEMENT_BEGINNER u1)
(define-constant ACHIEVEMENT_INTERMEDIATE u2)
(define-constant ACHIEVEMENT_ADVANCED u3)
(define-constant ACHIEVEMENT_EXPERT u4)
(define-constant ACHIEVEMENT_STREAK u5)

;; ===========================================
;; DATA STRUCTURES
;; ===========================================

;; Student profiles with comprehensive tracking
(define-map students
    { student-id: principal }
    {
        name: (string-ascii 50),
        skill-level: uint,
        total-lessons-completed: uint,
        total-score: uint,
        streak-count: uint,
        registration-block: uint,
        last-activity-block: uint,
        preferred-difficulty: uint,
        is-active: bool
    }
)

;; Comprehensive lesson management
(define-map lessons
    { lesson-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        difficulty: uint,
        category: (string-ascii 30),
        content-hash: (string-ascii 64),
        prerequisites: (list 5 uint),
        estimated-time: uint,
        max-score: uint,
        creator: principal,
        created-block: uint,
        is-active: bool
    }
)

;; Detailed progress tracking
(define-map progress-records
    { student-id: principal, lesson-id: uint }
    {
        completion-status: (string-ascii 20),
        score-achieved: uint,
        attempts-made: uint,
        time-spent: uint,
        first-attempt-block: uint,
        completion-block: uint,
        feedback-rating: uint,
        notes: (string-ascii 200)
    }
)

;; Achievement system
(define-map achievements
    { student-id: principal, achievement-type: uint }
    {
        achievement-name: (string-ascii 50),
        earned-block: uint,
        description: (string-ascii 200),
        badge-level: uint
    }
)

;; System counters
(define-data-var lesson-counter uint u0)
(define-data-var total-students uint u0)
(define-data-var total-completions uint u0)

;; Instructor permissions
(define-map instructors
    { instructor-id: principal }
    { is-authorized: bool, specialty: (string-ascii 50) }
)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

;; Helper functions for min and max
(define-private (min-uint (a uint) (b uint))
    (if (< a b) a b)
)

(define-private (max-uint (a uint) (b uint))
    (if (> a b) a b)
)

;; Calculate adaptive difficulty based on performance
(define-private (calculate-adaptive-difficulty (student principal) (current-difficulty uint))
    (let (
        (student-data (unwrap! (map-get? students { student-id: student }) u5))
        (total-completed (get total-lessons-completed student-data))
        (total-score (get total-score student-data))
    )
        (if (> total-completed u0)
            (let ((average-score (/ total-score total-completed)))
                (if (> average-score u85)
                    (min-uint (+ current-difficulty u1) MAX_DIFFICULTY)
                    (if (< average-score u60)
                        (max-uint (- current-difficulty u1) MIN_DIFFICULTY)
                        current-difficulty
                    )
                )
            )
            current-difficulty
        )
    )
)

;; Check if prerequisites are met
(define-private (prerequisites-met? (student principal) (prerequisites (list 5 uint)))
    (let (
        (prereq-1 (default-to u0 (element-at prerequisites u0)))
        (prereq-2 (default-to u0 (element-at prerequisites u1)))
        (prereq-3 (default-to u0 (element-at prerequisites u2)))
        (prereq-4 (default-to u0 (element-at prerequisites u3)))
        (prereq-5 (default-to u0 (element-at prerequisites u4)))
    )
        (and 
            (or (is-eq prereq-1 u0) (is-lesson-completed student prereq-1))
            (or (is-eq prereq-2 u0) (is-lesson-completed student prereq-2))
            (or (is-eq prereq-3 u0) (is-lesson-completed student prereq-3))
            (or (is-eq prereq-4 u0) (is-lesson-completed student prereq-4))
            (or (is-eq prereq-5 u0) (is-lesson-completed student prereq-5))
        )
    )
)

;; Check if lesson is completed by student
(define-private (is-lesson-completed (student principal) (lesson-id uint))
    (match (map-get? progress-records { student-id: student, lesson-id: lesson-id })
        record (is-eq (get completion-status record) "completed")
        false
    )
)

;; Update student statistics
(define-private (update-student-stats (student principal) (score uint))
    (match (map-get? students { student-id: student })
        student-data
        (let (
            (new-completed (+ (get total-lessons-completed student-data) u1))
            (new-total-score (+ (get total-score student-data) score))
            (new-streak (if (>= score PASSING_SCORE)
                           (+ (get streak-count student-data) u1)
                           u0))
        )
            (map-set students
                { student-id: student }
                (merge student-data {
                    total-lessons-completed: new-completed,
                    total-score: new-total-score,
                    streak-count: new-streak,
                    last-activity-block: stacks-block-height,
                    skill-level: (calculate-skill-level new-completed new-total-score)
                })
            )
        )
        false
    )
)

;; Calculate skill level based on performance
(define-private (calculate-skill-level (completed uint) (total-score uint))
    (if (> completed u0)
        (let ((avg-score (/ total-score completed)))
            (if (and (>= completed u20) (>= avg-score u90)) u4
            (if (and (>= completed u10) (>= avg-score u80)) u3
            (if (and (>= completed u5) (>= avg-score u70)) u2
            u1))))
        u1
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Register new student with comprehensive profile
(define-public (register-student (name (string-ascii 50)) (preferred-difficulty uint))
    (let (
        (student-id tx-sender)
    )
        (asserts! (and (>= preferred-difficulty MIN_DIFFICULTY) (<= preferred-difficulty MAX_DIFFICULTY)) ERR_INVALID_INPUT)
        (asserts! (is-none (map-get? students { student-id: student-id })) ERR_ALREADY_EXISTS)
        
        (map-set students
            { student-id: student-id }
            {
                name: name,
                skill-level: u1,
                total-lessons-completed: u0,
                total-score: u0,
                streak-count: u0,
                registration-block: stacks-block-height,
                last-activity-block: stacks-block-height,
                preferred-difficulty: preferred-difficulty,
                is-active: true
            }
        )
        (var-set total-students (+ (var-get total-students) u1))
        (ok student-id)
    )
)

;; Create comprehensive lesson content
(define-public (create-lesson 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (difficulty uint)
    (category (string-ascii 30))
    (content-hash (string-ascii 64))
    (prerequisites (list 5 uint))
    (estimated-time uint)
    (max-score uint)
)
    (let (
        (lesson-id (+ (var-get lesson-counter) u1))
        (creator tx-sender)
    )
        (asserts! (and (>= difficulty MIN_DIFFICULTY) (<= difficulty MAX_DIFFICULTY)) ERR_INVALID_INPUT)
        (asserts! (> max-score u0) ERR_INVALID_INPUT)
        (asserts! (or (is-eq creator CONTRACT_OWNER) 
                      (default-to false (get is-authorized (map-get? instructors { instructor-id: creator })))) 
                  ERR_UNAUTHORIZED)
        
        (map-set lessons
            { lesson-id: lesson-id }
            {
                title: title,
                description: description,
                difficulty: difficulty,
                category: category,
                content-hash: content-hash,
                prerequisites: prerequisites,
                estimated-time: estimated-time,
                max-score: max-score,
                creator: creator,
                created-block: stacks-block-height,
                is-active: true
            }
        )
        (var-set lesson-counter lesson-id)
        (ok lesson-id)
    )
)

;; Complete lesson with comprehensive tracking
(define-public (complete-lesson (lesson-id uint) (score uint) (time-spent uint) (feedback-rating uint))
    (let (
        (student tx-sender)
        (lesson-data (unwrap! (map-get? lessons { lesson-id: lesson-id }) ERR_NOT_FOUND))
        (existing-progress (map-get? progress-records { student-id: student, lesson-id: lesson-id }))
    )
        (asserts! (get is-active lesson-data) ERR_NOT_FOUND)
        (asserts! (<= score (get max-score lesson-data)) ERR_INVALID_INPUT)
        (asserts! (and (>= feedback-rating u1) (<= feedback-rating u5)) ERR_INVALID_INPUT)
        (asserts! (is-some (map-get? students { student-id: student })) ERR_NOT_FOUND)
        
        ;; Check prerequisites
        (asserts! (prerequisites-met? student (get prerequisites lesson-data)) ERR_PREREQUISITES_NOT_MET)
        
        (let (
            (attempts (match existing-progress 
                       record (+ (get attempts-made record) u1)
                       u1))
            (completion-status (if (>= score PASSING_SCORE) "completed" "failed"))
            (first-attempt (match existing-progress 
                           record (get first-attempt-block record)
                           stacks-block-height))
        )
            (asserts! (<= attempts MAX_ATTEMPTS) ERR_INVALID_INPUT)
            
            ;; Update progress record
            (map-set progress-records
                { student-id: student, lesson-id: lesson-id }
                {
                    completion-status: completion-status,
                    score-achieved: score,
                    attempts-made: attempts,
                    time-spent: time-spent,
                    first-attempt-block: first-attempt,
                    completion-block: (if (is-eq completion-status "completed") stacks-block-height u0),
                    feedback-rating: feedback-rating,
                    notes: ""
                }
            )
            
            ;; Update student stats if lesson completed
            (if (is-eq completion-status "completed")
                (begin
                    (update-student-stats student score)
                    (var-set total-completions (+ (var-get total-completions) u1))
                    (try! (check-and-award-achievements student))
                )
                true
            )
            (ok completion-status)
        )
    )
)

;; Award achievement system
(define-public (award-achievement (student principal) (achievement-type uint) (achievement-name (string-ascii 50)) (description (string-ascii 200)))
    (begin
        (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender student)) ERR_UNAUTHORIZED)
        (asserts! (is-none (map-get? achievements { student-id: student, achievement-type: achievement-type })) ERR_ALREADY_EXISTS)
        
        (map-set achievements
            { student-id: student, achievement-type: achievement-type }
            {
                achievement-name: achievement-name,
                earned-block: stacks-block-height,
                description: description,
                badge-level: achievement-type
            }
        )
        (ok true)
    )
)

;; Check and automatically award achievements
(define-public (check-and-award-achievements (student principal))
    (let (
        (student-data (unwrap! (map-get? students { student-id: student }) ERR_NOT_FOUND))
        (completed (get total-lessons-completed student-data))
        (streak (get streak-count student-data))
        (skill-level (get skill-level student-data))
    )
        ;; Award streak achievement
        (if (and (>= streak u10) (is-none (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_STREAK })))
            (try! (award-achievement student ACHIEVEMENT_STREAK "Streak Master" "Completed 10 lessons in a row"))
            true
        )
        
        ;; Award skill level achievements
        (if (and (>= skill-level u4) (is-none (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_EXPERT })))
            (try! (award-achievement student ACHIEVEMENT_EXPERT "Expert Learner" "Reached expert skill level"))
            true
        )
        
        (ok true)
    )
)

;; Authorize instructor
(define-public (authorize-instructor (instructor principal) (specialty (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set instructors
            { instructor-id: instructor }
            { is-authorized: true, specialty: specialty }
        )
        (ok true)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get comprehensive student profile
(define-read-only (get-student-profile (student principal))
    (map-get? students { student-id: student })
)

;; Get detailed lesson information
(define-read-only (get-lesson-details (lesson-id uint))
    (map-get? lessons { lesson-id: lesson-id })
)

;; Get progress statistics
(define-read-only (get-progress-stats (student principal) (lesson-id uint))
    (map-get? progress-records { student-id: student, lesson-id: lesson-id })
)

;; Get student achievements
(define-read-only (get-student-achievements (student principal))
    (let (
        (achievement-1 (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_BEGINNER }))
        (achievement-2 (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_INTERMEDIATE }))
        (achievement-3 (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_ADVANCED }))
        (achievement-4 (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_EXPERT }))
        (achievement-5 (map-get? achievements { student-id: student, achievement-type: ACHIEVEMENT_STREAK }))
    )
        {
            beginner: achievement-1,
            intermediate: achievement-2,
            advanced: achievement-3,
            expert: achievement-4,
            streak: achievement-5
        }
    )
)

;; Get recommended difficulty for student
(define-read-only (get-recommended-difficulty (student principal))
    (match (map-get? students { student-id: student })
        student-data (calculate-adaptive-difficulty student (get preferred-difficulty student-data))
        MIN_DIFFICULTY
    )
)

;; Get system statistics
(define-read-only (get-system-stats)
    {
        total-students: (var-get total-students),
        total-lessons: (var-get lesson-counter),
        total-completions: (var-get total-completions)
    }
)

;; Check if student can access lesson
(define-read-only (can-access-lesson (student principal) (lesson-id uint))
    (match (map-get? lessons { lesson-id: lesson-id })
        lesson-data (prerequisites-met? student (get prerequisites lesson-data))
        false
    )
)

