;; Entertainment Tax Incentive Management Contract
;; Platform for managing film/TV tax credit applications and monetization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

;; Data Variables
(define-data-var application-counter uint u0)

;; Data Maps
(define-map incentive-applications
    { application-id: uint }
    {
        production: principal,
        consultant: principal,
        project-name: (string-ascii 100),
        jurisdiction: (string-ascii 50),
        qualified-spend: uint,
        credit-amount: uint,
        status: (string-ascii 20)
    }
)

(define-map audit-documentation
    { application-id: uint }
    {
        payroll-verified: bool,
        vendor-invoices-verified: bool,
        spend-certification: bool,
        audit-complete: bool
    }
)

(define-map credit-monetization
    { application-id: uint }
    {
        buyer: (optional principal),
        sale-price: uint,
        transfer-complete: bool
    }
)

;; Application Management
(define-public (create-application
    (production principal)
    (project-name (string-ascii 100))
    (jurisdiction (string-ascii 50))
    (qualified-spend uint)
    (credit-amount uint))
    (let
        (
            (app-id (+ (var-get application-counter) u1))
        )
        (map-set incentive-applications
            { application-id: app-id }
            {
                production: production,
                consultant: tx-sender,
                project-name: project-name,
                jurisdiction: jurisdiction,
                qualified-spend: qualified-spend,
                credit-amount: credit-amount,
                status: "draft"
            }
        )
        (var-set application-counter app-id)
        (ok app-id)
    )
)

(define-public (submit-application (app-id uint))
    (let
        (
            (app (unwrap! (map-get? incentive-applications { application-id: app-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get consultant app)) err-unauthorized)
        (map-set incentive-applications
            { application-id: app-id }
            (merge app { status: "submitted" })
        )
        (ok true)
    )
)

;; Audit Support
(define-public (update-audit-status
    (app-id uint)
    (payroll-ok bool)
    (invoices-ok bool)
    (cert-ok bool))
    (let
        (
            (app (unwrap! (map-get? incentive-applications { application-id: app-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get consultant app)) err-unauthorized)
        (map-set audit-documentation
            { application-id: app-id }
            {
                payroll-verified: payroll-ok,
                vendor-invoices-verified: invoices-ok,
                spend-certification: cert-ok,
                audit-complete: (and payroll-ok (and invoices-ok cert-ok))
            }
        )
        (ok true)
    )
)

;; Credit Monetization
(define-public (setup-credit-sale
    (app-id uint)
    (buyer principal)
    (sale-price uint))
    (let
        (
            (app (unwrap! (map-get? incentive-applications { application-id: app-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get production app)) err-unauthorized)
        (map-set credit-monetization
            { application-id: app-id }
            {
                buyer: (some buyer),
                sale-price: sale-price,
                transfer-complete: false
            }
        )
        (ok true)
    )
)

(define-public (complete-transfer (app-id uint))
    (let
        (
            (app (unwrap! (map-get? incentive-applications { application-id: app-id }) err-not-found))
            (sale (unwrap! (map-get? credit-monetization { application-id: app-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get production app)) err-unauthorized)
        (map-set credit-monetization
            { application-id: app-id }
            (merge sale { transfer-complete: true })
        )
        (map-set incentive-applications
            { application-id: app-id }
            (merge app { status: "monetized" })
        )
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-application (app-id uint))
    (ok (map-get? incentive-applications { application-id: app-id }))
)

(define-read-only (get-audit-status (app-id uint))
    (ok (map-get? audit-documentation { application-id: app-id }))
)

(define-read-only (get-monetization (app-id uint))
    (ok (map-get? credit-monetization { application-id: app-id }))
)

