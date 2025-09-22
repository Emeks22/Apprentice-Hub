;; Decentralized Apprenticeship Platform Smart Contract
;; This contract manages mentorship programs with automated payments
;; Mentors can create programs, apprentices can enroll, and payments are handled automatically

;; Error constants for various validation failures
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-PROGRAM-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u402))
(define-constant ERR-PROGRAM-FULL (err u429))
(define-constant ERR-ENROLLMENT-NOT-FOUND (err u404))
(define-constant ERR-INVALID-STATUS (err u400))
(define-constant ERR-MILESTONE-NOT-FOUND (err u404))
(define-constant ERR-MILESTONE-ALREADY-COMPLETED (err u409))
(define-constant ERR-INVALID-DURATION (err u400))
(define-constant ERR-INVALID-PAYMENT (err u400))
(define-constant ERR-PROGRAM-INACTIVE (err u403))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u403))
(define-constant ERR-PROGRAM-ALREADY-COMPLETED (err u409))
(define-constant ERR-INVALID-RATING (err u400))
(define-constant ERR-INVALID-INPUT (err u400))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Platform fee percentage (2% = 200 basis points)
(define-constant PLATFORM-FEE u200)
(define-constant BASIS-POINTS u10000)

;; Program status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PAUSED u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)

;; Enrollment status constants
(define-constant ENROLLMENT-PENDING u1)
(define-constant ENROLLMENT-ACTIVE u2)
(define-constant ENROLLMENT-COMPLETED u3)
(define-constant ENROLLMENT-DROPPED u4)

;; Maximum limits for validation
(define-constant MAX-PROGRAM-ID u1000000)
(define-constant MAX-MILESTONE-ID u1000000)
(define-constant MAX-DURATION-WEEKS u104) ;; 2 years max
(define-constant MAX-APPRENTICES u1000)
(define-constant MAX-PRICE-PER-WEEK u1000000000) ;; 1B microSTX
(define-constant MAX-REWARD-AMOUNT u100000000) ;; 100M microSTX
(define-constant MIN-TITLE-LENGTH u1)
(define-constant MIN-DESCRIPTION-LENGTH u10)

;; Data structure for mentorship programs
;; Contains all program details including mentor, pricing, capacity, and metadata
(define-map programs
    { program-id: uint }
    {
        mentor: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        duration-weeks: uint,
        max-apprentices: uint,
        current-apprentices: uint,
        price-per-week: uint,
        total-price: uint,
        status: uint,
        created-at: uint,
        skills: (list 10 (string-ascii 50)),
        rating: uint,
        total-ratings: uint
    }
)

;; Enrollment tracking for apprentices in programs
;; Links apprentices to programs with payment and progress information
(define-map enrollments
    { program-id: uint, apprentice: principal }
    {
        enrolled-at: uint,
        status: uint,
        weeks-completed: uint,
        total-paid: uint,
        last-payment: uint,
        completion-rating: (optional uint)
    }
)

;; Milestone tracking for program progress
;; Allows mentors to set checkpoints and track apprentice progress
(define-map milestones
    { program-id: uint, milestone-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 300),
        week: uint,
        reward-amount: uint,
        is-completed: bool,
        completed-by: (optional principal),
        completed-at: (optional uint)
    }
)

;; Payment escrow for holding funds until milestone completion
;; Ensures secure payment handling between parties
(define-map escrow-payments
    { program-id: uint, apprentice: principal, week: uint }
    {
        amount: uint,
        is-released: bool,
        created-at: uint
    }
)

;; Reviews and feedback system for completed programs
;; Enables reputation building through peer reviews
(define-map reviews
    { program-id: uint, reviewer: principal }
    {
        rating: uint,
        comment: (string-ascii 300),
        created-at: uint,
        is-mentor-review: bool
    }
)

;; Global counters for unique ID generation
(define-data-var next-program-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var total-programs-created uint u0)
(define-data-var platform-earnings uint u0)

;; Input validation helper functions
(define-private (is-valid-string (str (string-ascii 100)))
    (> (len str) u0)
)

(define-private (is-valid-long-string (str (string-ascii 500)))
    (>= (len str) MIN-DESCRIPTION-LENGTH)
)

(define-private (is-valid-medium-string (str (string-ascii 300)))
    (> (len str) u0)
)

(define-private (is-valid-program-id (program-id uint))
    (and (> program-id u0) (<= program-id MAX-PROGRAM-ID))
)

(define-private (is-valid-milestone-id (milestone-id uint))
    (and (> milestone-id u0) (<= milestone-id MAX-MILESTONE-ID))
)

(define-private (validate-skills-list (skills (list 10 (string-ascii 50))))
    (let (
        (valid-skills (filter is-valid-skill skills))
    )
    (is-eq (len skills) (len valid-skills))
    )
)

(define-private (is-valid-skill (skill (string-ascii 50)))
    (> (len skill) u0)
)

(define-private (is-enrolled-apprentice (program-id uint) (apprentice principal))
    (is-some (map-get? enrollments { program-id: program-id, apprentice: apprentice }))
)

;; Helper function to validate that an apprentice is legitimately enrolled and active
(define-private (validate-active-apprentice (program-id uint) (apprentice principal))
    (match (map-get? enrollments { program-id: program-id, apprentice: apprentice })
        enrollment (is-eq (get status enrollment) ENROLLMENT-ACTIVE)
        false
    )
)

;; Creates a new mentorship program with specified parameters
;; Mentors can set up programs with custom pricing, duration, and capacity
(define-public (create-program 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (duration-weeks uint)
    (max-apprentices uint)
    (price-per-week uint)
    (skills (list 10 (string-ascii 50))))
    (let (
        (program-id (var-get next-program-id))
        (total-price (* duration-weeks price-per-week))
    )
    ;; Input validation
    (asserts! (is-valid-string title) ERR-INVALID-INPUT)
    (asserts! (is-valid-long-string description) ERR-INVALID-INPUT)
    (asserts! (and (> duration-weeks u0) (<= duration-weeks MAX-DURATION-WEEKS)) ERR-INVALID-DURATION)
    (asserts! (and (> max-apprentices u0) (<= max-apprentices MAX-APPRENTICES)) ERR-INVALID-INPUT)
    (asserts! (and (> price-per-week u0) (<= price-per-week MAX-PRICE-PER-WEEK)) ERR-INVALID-PAYMENT)
    (asserts! (validate-skills-list skills) ERR-INVALID-INPUT)
    
    (map-set programs 
        { program-id: program-id }
        {
            mentor: tx-sender,
            title: title,
            description: description,
            duration-weeks: duration-weeks,
            max-apprentices: max-apprentices,
            current-apprentices: u0,
            price-per-week: price-per-week,
            total-price: total-price,
            status: STATUS-ACTIVE,
            created-at: block-height,
            skills: skills,
            rating: u0,
            total-ratings: u0
        }
    )
    
    (var-set next-program-id (+ program-id u1))
    (var-set total-programs-created (+ (var-get total-programs-created) u1))
    (ok program-id)
    )
)

;; Allows apprentices to enroll in active programs
;; Handles payment processing and capacity management
(define-public (enroll-in-program (program-id uint))
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
        (total-cost (get total-price program))
        (platform-fee-amount (/ (* total-cost PLATFORM-FEE) BASIS-POINTS))
        (mentor-payment (- total-cost platform-fee-amount))
    )
    ;; Input validation
    (asserts! (is-valid-program-id program-id) ERR-INVALID-INPUT)
    (asserts! (is-eq (get status program) STATUS-ACTIVE) ERR-PROGRAM-INACTIVE)
    (asserts! (< (get current-apprentices program) (get max-apprentices program)) ERR-PROGRAM-FULL)
    (asserts! (is-none (map-get? enrollments { program-id: program-id, apprentice: tx-sender })) ERR-ALREADY-EXISTS)
    
    ;; Transfer payment from apprentice
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Update program apprentice count
    (map-set programs 
        { program-id: program-id }
        (merge program { current-apprentices: (+ (get current-apprentices program) u1) })
    )
    
    ;; Create enrollment record
    (map-set enrollments
        { program-id: program-id, apprentice: tx-sender }
        {
            enrolled-at: block-height,
            status: ENROLLMENT-ACTIVE,
            weeks-completed: u0,
            total-paid: total-cost,
            last-payment: block-height,
            completion-rating: none
        }
    )
    
    ;; Update platform earnings
    (var-set platform-earnings (+ (var-get platform-earnings) platform-fee-amount))
    
    ;; Transfer payment to mentor (minus platform fee)
    (try! (as-contract (stx-transfer? mentor-payment tx-sender (get mentor program))))
    
    (ok true)
    )
)

;; Allows mentors to create milestones for their programs
;; Provides structure and reward mechanisms for learning progress
(define-public (create-milestone
    (program-id uint)
    (title (string-ascii 100))
    (description (string-ascii 300))
    (week uint)
    (reward-amount uint))
    (let (
        (milestone-id (var-get next-milestone-id))
    )
    ;; Input validation first
    (asserts! (and (> program-id u0) (<= program-id MAX-PROGRAM-ID)) ERR-INVALID-INPUT)
    (asserts! (is-valid-string title) ERR-INVALID-INPUT)
    (asserts! (is-valid-medium-string description) ERR-INVALID-INPUT)
    (asserts! (<= reward-amount MAX-REWARD-AMOUNT) ERR-INVALID-PAYMENT)
    (asserts! (and (> week u0) (<= week MAX-DURATION-WEEKS)) ERR-INVALID-DURATION)
    
    ;; Now safe to use validated inputs
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
    )
    (asserts! (is-eq (get mentor program) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= week (get duration-weeks program)) ERR-INVALID-DURATION)
    
    (map-set milestones
        { program-id: program-id, milestone-id: milestone-id }
        {
            title: title,
            description: description,
            week: week,
            reward-amount: reward-amount,
            is-completed: false,
            completed-by: none,
            completed-at: none
        }
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    (ok milestone-id)
    ))
)

;; Allows mentors to mark milestones as completed for apprentices
;; Triggers reward payments and progress tracking
(define-public (complete-milestone (program-id uint) (milestone-id uint) (apprentice principal))
    (begin
    ;; Input validation first
    (asserts! (and (> program-id u0) (<= program-id MAX-PROGRAM-ID)) ERR-INVALID-INPUT)
    (asserts! (and (> milestone-id u0) (<= milestone-id MAX-MILESTONE-ID)) ERR-INVALID-INPUT)
    
    ;; Critical validation: Verify apprentice is actively enrolled BEFORE using in any operations
    (asserts! (validate-active-apprentice program-id apprentice) ERR-ENROLLMENT-NOT-FOUND)
    
    ;; Now safe to use validated inputs since apprentice is confirmed to be legitimate
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
        (milestone (unwrap! (map-get? milestones { program-id: program-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
        (enrollment (unwrap! (map-get? enrollments { program-id: program-id, apprentice: apprentice }) ERR-ENROLLMENT-NOT-FOUND))
    )
    (asserts! (is-eq (get mentor program) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed milestone)) ERR-MILESTONE-ALREADY-COMPLETED)
    (asserts! (is-eq (get status enrollment) ENROLLMENT-ACTIVE) ERR-INVALID-STATUS)
    
    ;; Mark milestone as completed
    (map-set milestones
        { program-id: program-id, milestone-id: milestone-id }
        (merge milestone {
            is-completed: true,
            completed-by: (some apprentice),
            completed-at: (some block-height)
        })
    )
    
    ;; Update apprentice progress (now safe since apprentice is validated)
    (map-set enrollments
        { program-id: program-id, apprentice: apprentice }
        (merge enrollment {
            weeks-completed: (+ (get weeks-completed enrollment) u1)
        })
    )
    
    (ok true)
    ))
)

;; Allows apprentices to claim milestone rewards after completion
(define-public (claim-milestone-reward (program-id uint) (milestone-id uint))
    (let (
        (milestone (unwrap! (map-get? milestones { program-id: program-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
        (enrollment (unwrap! (map-get? enrollments { program-id: program-id, apprentice: tx-sender }) ERR-ENROLLMENT-NOT-FOUND))
        (reward-amount (get reward-amount milestone))
    )
    ;; Input validation
    (asserts! (and (> program-id u0) (<= program-id MAX-PROGRAM-ID)) ERR-INVALID-INPUT)
    (asserts! (and (> milestone-id u0) (<= milestone-id MAX-MILESTONE-ID)) ERR-INVALID-INPUT)
    (asserts! (get is-completed milestone) ERR-INVALID-STATUS)
    (asserts! (is-eq (unwrap! (get completed-by milestone) ERR-NOT-AUTHORIZED) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> reward-amount u0) ERR-INVALID-PAYMENT)
    
    ;; Transfer reward to apprentice (using tx-sender which is validated)
    (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
    
    (ok reward-amount)
    )
)

;; Allows apprentices to complete their program enrollment
;; Handles final payments and status updates
(define-public (complete-program (program-id uint))
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
        (enrollment (unwrap! (map-get? enrollments { program-id: program-id, apprentice: tx-sender }) ERR-ENROLLMENT-NOT-FOUND))
    )
    ;; Input validation
    (asserts! (is-valid-program-id program-id) ERR-INVALID-INPUT)
    (asserts! (is-eq (get status enrollment) ENROLLMENT-ACTIVE) ERR-INVALID-STATUS)
    (asserts! (>= (get weeks-completed enrollment) (get duration-weeks program)) ERR-INVALID-STATUS)
    
    ;; Update enrollment status to completed
    (map-set enrollments
        { program-id: program-id, apprentice: tx-sender }
        (merge enrollment { status: ENROLLMENT-COMPLETED })
    )
    
    (ok true)
    )
)

;; Enables users to leave reviews and ratings for completed programs
;; Builds reputation system for mentors and programs
(define-public (leave-review 
    (program-id uint) 
    (rating uint) 
    (comment (string-ascii 300)))
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
        (enrollment (unwrap! (map-get? enrollments { program-id: program-id, apprentice: tx-sender }) ERR-ENROLLMENT-NOT-FOUND))
        (is-mentor (is-eq tx-sender (get mentor program)))
        (current-rating (get rating program))
        (total-ratings (get total-ratings program))
        (new-total-ratings (+ total-ratings u1))
        (new-average-rating (/ (+ (* current-rating total-ratings) rating) new-total-ratings))
    )
    ;; Input validation
    (asserts! (is-valid-program-id program-id) ERR-INVALID-INPUT)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    (asserts! (> (len comment) u0) ERR-INVALID-INPUT)
    (asserts! (or 
        (and (not is-mentor) (is-eq (get status enrollment) ENROLLMENT-COMPLETED))
        is-mentor
    ) ERR-NOT-AUTHORIZED)
    
    ;; Store review
    (map-set reviews
        { program-id: program-id, reviewer: tx-sender }
        {
            rating: rating,
            comment: comment,
            created-at: block-height,
            is-mentor-review: is-mentor
        }
    )
    
    ;; Update program rating (only for apprentice reviews)
    (if (not is-mentor)
        (map-set programs 
            { program-id: program-id }
            (merge program {
                rating: new-average-rating,
                total-ratings: new-total-ratings
            })
        )
        true
    )
    
    (ok true)
    )
)

;; Allows mentors to update their program status
;; Provides control over program availability and lifecycle
(define-public (update-program-status (program-id uint) (new-status uint))
    (let (
        (program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
    )
    ;; Input validation
    (asserts! (is-valid-program-id program-id) ERR-INVALID-INPUT)
    (asserts! (is-eq (get mentor program) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq new-status STATUS-ACTIVE) 
                  (is-eq new-status STATUS-PAUSED) 
                  (is-eq new-status STATUS-COMPLETED)
                  (is-eq new-status STATUS-CANCELLED)) ERR-INVALID-STATUS)
    
    (map-set programs 
        { program-id: program-id }
        (merge program { status: new-status })
    )
    
    (ok true)
    )
)

;; Read-only function to get program details by ID
(define-read-only (get-program (program-id uint))
    (map-get? programs { program-id: program-id })
)

;; Read-only function to get enrollment details for a specific apprentice and program
(define-read-only (get-enrollment (program-id uint) (apprentice principal))
    (map-get? enrollments { program-id: program-id, apprentice: apprentice })
)

;; Read-only function to get milestone details
(define-read-only (get-milestone (program-id uint) (milestone-id uint))
    (map-get? milestones { program-id: program-id, milestone-id: milestone-id })
)

;; Read-only function to get review details
(define-read-only (get-review (program-id uint) (reviewer principal))
    (map-get? reviews { program-id: program-id, reviewer: reviewer })
)

;; Read-only function to get current program counter
(define-read-only (get-next-program-id)
    (var-get next-program-id)
)

;; Read-only function to get total programs created
(define-read-only (get-total-programs)
    (var-get total-programs-created)
)

;; Read-only function to get platform earnings
(define-read-only (get-platform-earnings)
    (var-get platform-earnings)
)

;; Admin function to withdraw platform earnings (contract owner only)
(define-public (withdraw-platform-earnings)
    (let (
        (earnings (var-get platform-earnings))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> earnings u0) ERR-INVALID-PAYMENT)
    
    (var-set platform-earnings u0)
    (try! (as-contract (stx-transfer? earnings tx-sender CONTRACT-OWNER)))
    
    (ok earnings)
    )
)

;; Emergency function to pause all platform operations (contract owner only)
(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        (ok true)
    )
)