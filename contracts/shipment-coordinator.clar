;; Shipment Coordinator Contract
;; Coordinates multi-modal transportation with real-time tracking and delivery confirmation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_SHIPMENT_NOT_FOUND (err u301))
(define-constant ERR_INVALID_STATUS (err u302))
(define-constant ERR_ROUTE_NOT_FOUND (err u303))
(define-constant ERR_TRANSFER_FAILED (err u304))
(define-constant ERR_DELIVERY_FAILED (err u305))
(define-constant ERR_INVALID_COORDINATES (err u306))

;; Data Variables
(define-data-var contract-owner principal tx-sender)
(define-data-var shipment-counter uint u0)
(define-data-var route-counter uint u0)
(define-data-var tracking-enabled bool true)

;; Data Maps
(define-map shipments
    { shipment-id: uint }
    {
        shipper: principal,
        consignee: principal,
        origin: (string-ascii 100),
        destination: (string-ascii 100),
        cargo-details: (string-ascii 200),
        weight-kg: uint,
        dimensions: (string-ascii 50),
        value: uint,
        service-type: (string-ascii 30), ;; "standard", "express", "economy"
        current-status: (string-ascii 20), ;; "created", "in-transit", "delivered", "delayed"
        current-location: (string-ascii 100),
        estimated-delivery: uint,
        actual-delivery: (optional uint),
        created-at: uint
    }
)

(define-map shipment-routes
    { route-id: uint }
    {
        shipment-id: uint,
        transport-modes: (list 5 (string-ascii 20)), ;; "road", "rail", "air", "sea"
        route-segments: (list 10 (string-ascii 100)),
        estimated-duration: uint,
        total-distance: uint,
        cost-estimate: uint,
        carbon-footprint: uint,
        route-status: (string-ascii 20)
    }
)

(define-map tracking-events
    { event-id: uint }
    {
        shipment-id: uint,
        event-type: (string-ascii 30), ;; "pickup", "transfer", "delivery", "delay"
        location: (string-ascii 100),
        timestamp: uint,
        details: (string-ascii 200),
        recorded-by: principal
    }
)

(define-map modal-transfers
    { transfer-id: uint }
    {
        shipment-id: uint,
        from-mode: (string-ascii 20),
        to-mode: (string-ascii 20),
        transfer-location: (string-ascii 100),
        scheduled-time: uint,
        actual-time: (optional uint),
        transfer-status: (string-ascii 20),
        handling-instructions: (string-ascii 200)
    }
)

(define-map carriers
    { carrier-id: principal }
    {
        carrier-name: (string-ascii 100),
        transport-modes: (list 5 (string-ascii 20)),
        service-areas: (list 10 (string-ascii 100)),
        performance-rating: uint, ;; 1-100 scale
        active-shipments: uint,
        is-verified: bool
    }
)

;; Private Functions
(define-private (get-next-shipment-id)
    (begin
        (var-set shipment-counter (+ (var-get shipment-counter) u1))
        (var-get shipment-counter)
    )
)

(define-private (get-next-route-id)
    (begin
        (var-set route-counter (+ (var-get route-counter) u1))
        (var-get route-counter)
    )
)

(define-private (validate-coordinates (location (string-ascii 100)))
    ;; Simplified validation - would check GPS coordinates format
    (> (len location) u0)
)

(define-private (calculate-route-cost (distance uint) (modes (list 5 (string-ascii 20))))
    ;; Simplified cost calculation based on distance and transport modes
    (* distance (len modes) u100)
)

(define-private (estimate-delivery-time (distance uint) (service-type (string-ascii 30)))
    (if (is-eq service-type "express")
        (/ distance u50) ;; Express: 50km per time unit
        (if (is-eq service-type "standard")
            (/ distance u30) ;; Standard: 30km per time unit
            (/ distance u20) ;; Economy: 20km per time unit
        )
    )
)

;; Public Functions
(define-public (create-shipment
    (shipper principal)
    (consignee principal)
    (origin (string-ascii 100))
    (destination (string-ascii 100))
    (cargo-details (string-ascii 200))
    (weight-kg uint)
    (dimensions (string-ascii 50))
    (value uint)
    (service-type (string-ascii 30))
)
    (let (
        (shipment-id (get-next-shipment-id))
        (estimated-delivery (+ block-height (estimate-delivery-time u1000 service-type)))
    )
        (asserts! (or (is-eq tx-sender (var-get contract-owner)) (is-eq tx-sender shipper)) ERR_NOT_AUTHORIZED)
        (asserts! (> weight-kg u0) ERR_INVALID_STATUS)
        (asserts! (> value u0) ERR_INVALID_STATUS)
        (asserts! (validate-coordinates origin) ERR_INVALID_COORDINATES)
        (asserts! (validate-coordinates destination) ERR_INVALID_COORDINATES)
        
        (map-set shipments
            { shipment-id: shipment-id }
            {
                shipper: shipper,
                consignee: consignee,
                origin: origin,
                destination: destination,
                cargo-details: cargo-details,
                weight-kg: weight-kg,
                dimensions: dimensions,
                value: value,
                service-type: service-type,
                current-status: "created",
                current-location: origin,
                estimated-delivery: estimated-delivery,
                actual-delivery: none,
                created-at: block-height
            }
        )
        
        ;; Record creation event
        (try! (record-tracking-event shipment-id "pickup" origin "Shipment created and pickup scheduled"))
        
        (ok shipment-id)
    )
)

(define-public (plan-optimal-route
    (shipment-id uint)
    (transport-modes (list 5 (string-ascii 20)))
    (route-segments (list 10 (string-ascii 100)))
    (total-distance uint)
)
    (let (
        (route-id (get-next-route-id))
        (shipment-data (unwrap! (map-get? shipments {shipment-id: shipment-id}) ERR_SHIPMENT_NOT_FOUND))
        (cost-estimate (calculate-route-cost total-distance transport-modes))
        (duration-estimate (estimate-delivery-time total-distance (get service-type shipment-data)))
        (carbon-footprint (* total-distance (len transport-modes) u5)) ;; Simplified calculation
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (> total-distance u0) ERR_INVALID_STATUS)
        (asserts! (> (len transport-modes) u0) ERR_ROUTE_NOT_FOUND)
        
        (map-set shipment-routes
            { route-id: route-id }
            {
                shipment-id: shipment-id,
                transport-modes: transport-modes,
                route-segments: route-segments,
                estimated-duration: duration-estimate,
                total-distance: total-distance,
                cost-estimate: cost-estimate,
                carbon-footprint: carbon-footprint,
                route-status: "planned"
            }
        )
        
        (ok route-id)
    )
)

(define-public (update-shipment-status
    (shipment-id uint)
    (new-status (string-ascii 20))
    (current-location (string-ascii 100))
    (details (string-ascii 200))
)
    (let (
        (shipment-data (unwrap! (map-get? shipments {shipment-id: shipment-id}) ERR_SHIPMENT_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (validate-coordinates current-location) ERR_INVALID_COORDINATES)
        
        (map-set shipments
            { shipment-id: shipment-id }
            (merge shipment-data {
                current-status: new-status,
                current-location: current-location,
                actual-delivery: (if (is-eq new-status "delivered") (some block-height) none)
            })
        )
        
        ;; Record tracking event
        (try! (record-tracking-event shipment-id "status-update" current-location details))
        
        (ok true)
    )
)

(define-public (schedule-modal-transfer
    (shipment-id uint)
    (from-mode (string-ascii 20))
    (to-mode (string-ascii 20))
    (transfer-location (string-ascii 100))
    (scheduled-time uint)
    (handling-instructions (string-ascii 200))
)
    (let (
        (transfer-id (+ shipment-id u10000)) ;; Simple ID generation
        (shipment-data (unwrap! (map-get? shipments {shipment-id: shipment-id}) ERR_SHIPMENT_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (> scheduled-time block-height) ERR_INVALID_STATUS)
        
        (map-set modal-transfers
            { transfer-id: transfer-id }
            {
                shipment-id: shipment-id,
                from-mode: from-mode,
                to-mode: to-mode,
                transfer-location: transfer-location,
                scheduled-time: scheduled-time,
                actual-time: none,
                transfer-status: "scheduled",
                handling-instructions: handling-instructions
            }
        )
        
        (try! (record-tracking-event shipment-id "transfer-scheduled" transfer-location 
              (concat "Transfer from " (concat from-mode (concat " to " to-mode)))))
        
        (ok transfer-id)
    )
)

(define-public (confirm-delivery
    (shipment-id uint)
    (delivery-location (string-ascii 100))
    (recipient-signature (string-ascii 100))
    (condition-notes (string-ascii 200))
)
    (let (
        (shipment-data (unwrap! (map-get? shipments {shipment-id: shipment-id}) ERR_SHIPMENT_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (not (is-eq (get current-status shipment-data) "delivered")) ERR_DELIVERY_FAILED)
        
        (map-set shipments
            { shipment-id: shipment-id }
            (merge shipment-data {
                current-status: "delivered",
                current-location: delivery-location,
                actual-delivery: (some block-height)
            })
        )
        
        (try! (record-tracking-event shipment-id "delivery" delivery-location condition-notes))
        
        (ok block-height)
    )
)

(define-public (record-tracking-event
    (shipment-id uint)
    (event-type (string-ascii 30))
    (location (string-ascii 100))
    (details (string-ascii 200))
)
    (let (
        (event-id (+ (* shipment-id u1000) block-height))
    )
        (asserts! (var-get tracking-enabled) ERR_NOT_AUTHORIZED)
        (asserts! (is-some (map-get? shipments {shipment-id: shipment-id})) ERR_SHIPMENT_NOT_FOUND)
        
        (map-set tracking-events
            { event-id: event-id }
            {
                shipment-id: shipment-id,
                event-type: event-type,
                location: location,
                timestamp: block-height,
                details: details,
                recorded-by: tx-sender
            }
        )
        
        (ok event-id)
    )
)

;; Read-only functions
(define-read-only (get-shipment-details (shipment-id uint))
    (map-get? shipments {shipment-id: shipment-id})
)

(define-read-only (get-shipment-route (route-id uint))
    (map-get? shipment-routes {route-id: route-id})
)

(define-read-only (get-tracking-event (event-id uint))
    (map-get? tracking-events {event-id: event-id})
)

(define-read-only (get-modal-transfer (transfer-id uint))
    (map-get? modal-transfers {transfer-id: transfer-id})
)

(define-read-only (get-carrier-info (carrier-id principal))
    (map-get? carriers {carrier-id: carrier-id})
)

(define-read-only (is-delivery-on-time (shipment-id uint))
    (let (
        (shipment-data (unwrap! (map-get? shipments {shipment-id: shipment-id}) (err false)))
    )
        (match (get actual-delivery shipment-data)
            actual-time (ok (<= actual-time (get estimated-delivery shipment-data)))
            (ok false)
        )
    )
)

(define-read-only (get-shipment-count)
    (var-get shipment-counter)
)

(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Admin functions
(define-public (toggle-tracking (enabled bool))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (var-set tracking-enabled enabled)
        (ok true)
    )
)

(define-public (register-carrier
    (carrier-id principal)
    (carrier-name (string-ascii 100))
    (transport-modes (list 5 (string-ascii 20)))
    (service-areas (list 10 (string-ascii 100)))
)
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        
        (map-set carriers
            { carrier-id: carrier-id }
            {
                carrier-name: carrier-name,
                transport-modes: transport-modes,
                service-areas: service-areas,
                performance-rating: u50, ;; Default rating
                active-shipments: u0,
                is-verified: true
            }
        )
        
        (ok true)
    )
)

(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)


;; title: shipment-coordinator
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

