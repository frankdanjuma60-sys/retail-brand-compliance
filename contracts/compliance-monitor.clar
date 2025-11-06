;; Retail Brand Compliance Monitoring Platform
;; Monitoring platform with standards documentation, store audits, corrective action tracking, and reporting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-score (err u104))

;; Data Variables
(define-data-var system-active bool true)
(define-data-var total-audits uint u0)

;; Data Maps
(define-map brand-standards
    { standard-id: uint }
    {
        category: (string-ascii 50),
        title: (string-ascii 100),
        description: (string-ascii 200),
        mandatory: bool,
        created-at: uint
    }
)

(define-map store-locations
    { store-id: uint }
    {
        name: (string-ascii 100),
        region: (string-ascii 50),
        manager: principal,
        active: bool
    }
)

(define-map store-audits
    { audit-id: uint }
    {
        store-id: uint,
        auditor: principal,
        compliance-score: uint,
        standards-checked: uint,
        violations-found: uint,
        audit-date: uint,
        status: (string-ascii 20)
    }
)

(define-map corrective-actions
    { action-id: uint }
    {
        audit-id: uint,
        store-id: uint,
        violation-description: (string-ascii 200),
        action-required: (string-ascii 200),
        priority: (string-ascii 20),
        status: (string-ascii 20),
        due-date: uint,
        assigned-to: principal
    }
)

(define-map compliance-reports
    { report-id: uint }
    {
        store-id: uint,
        reporting-period: uint,
        total-audits: uint,
        average-score: uint,
        open-actions: uint,
        generated-at: uint
    }
)

;; Read-only functions
(define-read-only (get-standard (standard-id uint))
    (ok (map-get? brand-standards { standard-id: standard-id }))
)

(define-read-only (get-store (store-id uint))
    (ok (map-get? store-locations { store-id: store-id }))
)

(define-read-only (get-audit (audit-id uint))
    (ok (map-get? store-audits { audit-id: audit-id }))
)

(define-read-only (get-corrective-action (action-id uint))
    (ok (map-get? corrective-actions { action-id: action-id }))
)

(define-read-only (get-report (report-id uint))
    (ok (map-get? compliance-reports { report-id: report-id }))
)

(define-read-only (get-total-audits)
    (ok (var-get total-audits))
)

(define-read-only (is-system-active)
    (ok (var-get system-active))
)

;; Public functions
(define-public (create-standard (standard-id uint) (category (string-ascii 50)) (title (string-ascii 100)) (description (string-ascii 200)) (mandatory bool))
    (let ((existing (map-get? brand-standards { standard-id: standard-id })))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none existing) err-already-exists)
        (ok (map-set brand-standards
            { standard-id: standard-id }
            {
                category: category,
                title: title,
                description: description,
                mandatory: mandatory,
                created-at: stacks-block-height
            }
        ))
    )
)

(define-public (register-store (store-id uint) (name (string-ascii 100)) (region (string-ascii 50)) (manager principal))
    (let ((existing (map-get? store-locations { store-id: store-id })))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none existing) err-already-exists)
        (ok (map-set store-locations
            { store-id: store-id }
            {
                name: name,
                region: region,
                manager: manager,
                active: true
            }
        ))
    )
)

(define-public (conduct-audit (audit-id uint) (store-id uint) (compliance-score uint) (standards-checked uint) (violations-found uint))
    (begin
        (asserts! (is-some (map-get? store-locations { store-id: store-id })) err-not-found)
        (asserts! (<= compliance-score u100) err-invalid-score)
        (var-set total-audits (+ (var-get total-audits) u1))
        (ok (map-set store-audits
            { audit-id: audit-id }
            {
                store-id: store-id,
                auditor: tx-sender,
                compliance-score: compliance-score,
                standards-checked: standards-checked,
                violations-found: violations-found,
                audit-date: stacks-block-height,
                status: "completed"
            }
        ))
    )
)

(define-public (create-corrective-action (action-id uint) (audit-id uint) (store-id uint) (violation-description (string-ascii 200)) (action-required (string-ascii 200)) (priority (string-ascii 20)) (due-date uint) (assigned-to principal))
    (begin
        (asserts! (is-some (map-get? store-audits { audit-id: audit-id })) err-not-found)
        (asserts! (is-some (map-get? store-locations { store-id: store-id })) err-not-found)
        (ok (map-set corrective-actions
            { action-id: action-id }
            {
                audit-id: audit-id,
                store-id: store-id,
                violation-description: violation-description,
                action-required: action-required,
                priority: priority,
                status: "open",
                due-date: due-date,
                assigned-to: assigned-to
            }
        ))
    )
)

(define-public (update-action-status (action-id uint) (new-status (string-ascii 20)))
    (let ((action (unwrap! (map-get? corrective-actions { action-id: action-id }) err-not-found)))
        (asserts! (or (is-eq tx-sender (get assigned-to action)) (is-eq tx-sender contract-owner)) err-unauthorized)
        (ok (map-set corrective-actions
            { action-id: action-id }
            (merge action { status: new-status })
        ))
    )
)

(define-public (generate-report (report-id uint) (store-id uint) (reporting-period uint) (total-audits-count uint) (average-score uint) (open-actions uint))
    (begin
        (asserts! (is-some (map-get? store-locations { store-id: store-id })) err-not-found)
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= average-score u100) err-invalid-score)
        (ok (map-set compliance-reports
            { report-id: report-id }
            {
                store-id: store-id,
                reporting-period: reporting-period,
                total-audits: total-audits-count,
                average-score: average-score,
                open-actions: open-actions,
                generated-at: stacks-block-height
            }
        ))
    )
)

(define-public (toggle-system-status)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set system-active (not (var-get system-active))))
    )
)

