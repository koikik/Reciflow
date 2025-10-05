;; Reciflow - Decentralized Recipe Sharing Platform
;; A smart contract for sharing, discovering, and monetizing culinary recipes

;; Constants
(define-constant VAULT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_RECIPE_NOT_FOUND (err u101))
(define-constant ERR_DUPLICATE_RECIPE (err u102))
(define-constant ERR_INVALID_COST (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_INVALID_TIME (err u105))
(define-constant ERR_INVALID_CUISINE (err u106))

;; Data Variables
(define-data-var next-recipe-id uint u1)
(define-data-var service-fee uint u200) ;; 2% in basis points
(define-data-var total-recipes uint u0)

;; Data Maps
(define-map culinary-recipes
  { recipe-id: uint }
  {
    chef: principal,
    dish-name: (string-ascii 100),
    recipe-notes: (string-ascii 500),
    media-link: (string-ascii 100),
    prep-time: uint,
    cuisine-type: (string-ascii 50),
    access-cost: uint,
    open-access: bool,
    published-at: uint,
    times-prepared: uint,
    chef-earnings: uint
  }
)

(define-map chef-accounts
  { chef: principal }
  {
    chef-name: (string-ascii 50),
    culinary-background: (string-ascii 200),
    recipes-shared: uint,
    total-revenue: uint,
    certified-chef: bool
  }
)

(define-map recipe-access
  { foodie: principal, recipe-id: uint }
  {
    unlocked-at: uint,
    amount-paid: uint
  }
)

(define-map recipe-bookmarks
  { foodie: principal, recipe-id: uint }
  {
    bookmarked-at: uint
  }
)

(define-map recipe-analytics
  { recipe-id: uint }
  {
    bookmarks: uint,
    preparations: uint,
    ratings: uint
  }
)

;; Authorization Functions
(define-private (is-vault-owner)
  (is-eq tx-sender VAULT_OWNER)
)

(define-private (is-recipe-chef (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details (is-eq tx-sender (get chef recipe-details))
    false
  )
)

;; Public Functions

;; Establish chef account
(define-public (establish-chef-account (chef-name (string-ascii 50)) (culinary-background (string-ascii 200)))
  (let ((chef tx-sender))
    (asserts! (is-none (map-get? chef-accounts { chef: chef })) ERR_DUPLICATE_RECIPE)
    (ok (map-set chef-accounts
      { chef: chef }
      {
        chef-name: chef-name,
        culinary-background: culinary-background,
        recipes-shared: u0,
        total-revenue: u0,
        certified-chef: false
      }
    ))
  )
)

;; Revise chef account
(define-public (revise-chef-account (chef-name (string-ascii 50)) (culinary-background (string-ascii 200)))
  (let ((chef tx-sender))
    (match (map-get? chef-accounts { chef: chef })
      account-data (ok (map-set chef-accounts
        { chef: chef }
        (merge account-data { chef-name: chef-name, culinary-background: culinary-background })
      ))
      ERR_RECIPE_NOT_FOUND
    )
  )
)

;; Share new recipe
(define-public (share-recipe 
  (dish-name (string-ascii 100))
  (recipe-notes (string-ascii 500))
  (media-link (string-ascii 100))
  (prep-time uint)
  (cuisine-type (string-ascii 50))
  (access-cost uint)
  (open-access bool)
)
  (let 
    (
      (recipe-id (var-get next-recipe-id))
      (chef tx-sender)
    )
    (asserts! (> prep-time u0) ERR_INVALID_TIME)
    (asserts! (>= access-cost u0) ERR_INVALID_COST)
    
    ;; Create recipe entry
    (map-set culinary-recipes
      { recipe-id: recipe-id }
      {
        chef: chef,
        dish-name: dish-name,
        recipe-notes: recipe-notes,
        media-link: media-link,
        prep-time: prep-time,
        cuisine-type: cuisine-type,
        access-cost: access-cost,
        open-access: open-access,
        published-at: stacks-block-height,
        times-prepared: u0,
        chef-earnings: u0
      }
    )
    
    ;; Initialize analytics
    (map-set recipe-analytics
      { recipe-id: recipe-id }
      {
        bookmarks: u0,
        preparations: u0,
        ratings: u0
      }
    )
    
    ;; Update chef account
    (match (map-get? chef-accounts { chef: chef })
      account-data (map-set chef-accounts
        { chef: chef }
        (merge account-data { recipes-shared: (+ (get recipes-shared account-data) u1) })
      )
      ;; Create account if doesn't exist
      (map-set chef-accounts
        { chef: chef }
        {
          chef-name: "",
          culinary-background: "",
          recipes-shared: u1,
          total-revenue: u0,
          certified-chef: false
        }
      )
    )
    
    ;; Update counters
    (var-set next-recipe-id (+ recipe-id u1))
    (var-set total-recipes (+ (var-get total-recipes) u1))
    
    (ok recipe-id)
  )
)

;; Unlock recipe access
(define-public (unlock-recipe (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details
    (let
      (
        (access-cost (get access-cost recipe-details))
        (chef (get chef recipe-details))
        (foodie tx-sender)
        (service-fee-amount (/ (* access-cost (var-get service-fee)) u10000))
        (chef-payment (- access-cost service-fee-amount))
      )
      (asserts! (> access-cost u0) ERR_INVALID_COST)
      (asserts! (not (is-eq foodie chef)) ERR_NOT_AUTHORIZED)
      (asserts! (is-none (map-get? recipe-access { foodie: foodie, recipe-id: recipe-id })) ERR_DUPLICATE_RECIPE)
      
      ;; Transfer STX to chef
      (try! (stx-transfer? chef-payment foodie chef))
      
      ;; Transfer service fee to vault
      (try! (stx-transfer? service-fee-amount foodie VAULT_OWNER))
      
      ;; Record access
      (map-set recipe-access
        { foodie: foodie, recipe-id: recipe-id }
        {
          unlocked-at: stacks-block-height,
          amount-paid: access-cost
        }
      )
      
      ;; Update recipe earnings
      (map-set culinary-recipes
        { recipe-id: recipe-id }
        (merge recipe-details { chef-earnings: (+ (get chef-earnings recipe-details) chef-payment) })
      )
      
      ;; Update chef revenue
      (match (map-get? chef-accounts { chef: chef })
        account-data (map-set chef-accounts
          { chef: chef }
          (merge account-data { total-revenue: (+ (get total-revenue account-data) chef-payment) })
        )
        true
      )
      
      (ok true)
    )
    ERR_RECIPE_NOT_FOUND
  )
)

;; Bookmark a recipe
(define-public (bookmark-recipe (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details
    (let ((foodie tx-sender))
      (asserts! (is-none (map-get? recipe-bookmarks { foodie: foodie, recipe-id: recipe-id })) ERR_DUPLICATE_RECIPE)
      
      ;; Record bookmark
      (map-set recipe-bookmarks
        { foodie: foodie, recipe-id: recipe-id }
        { bookmarked-at: stacks-block-height }
      )
      
      ;; Update analytics
      (match (map-get? recipe-analytics { recipe-id: recipe-id })
        analytics-data (map-set recipe-analytics
          { recipe-id: recipe-id }
          (merge analytics-data { bookmarks: (+ (get bookmarks analytics-data) u1) })
        )
        true
      )
      
      (ok true)
    )
    ERR_RECIPE_NOT_FOUND
  )
)

;; Remove bookmark
(define-public (remove-bookmark (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details
    (let ((foodie tx-sender))
      (asserts! (is-some (map-get? recipe-bookmarks { foodie: foodie, recipe-id: recipe-id })) ERR_RECIPE_NOT_FOUND)
      
      ;; Delete bookmark
      (map-delete recipe-bookmarks { foodie: foodie, recipe-id: recipe-id })
      
      ;; Update analytics
      (match (map-get? recipe-analytics { recipe-id: recipe-id })
        analytics-data (map-set recipe-analytics
          { recipe-id: recipe-id }
          (merge analytics-data { bookmarks: (- (get bookmarks analytics-data) u1) })
        )
        true
      )
      
      (ok true)
    )
    ERR_RECIPE_NOT_FOUND
  )
)

;; Log recipe preparation
(define-public (log-preparation (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details
    (begin
      ;; Update preparation count
      (map-set culinary-recipes
        { recipe-id: recipe-id }
        (merge recipe-details { times-prepared: (+ (get times-prepared recipe-details) u1) })
      )
      
      ;; Update analytics
      (match (map-get? recipe-analytics { recipe-id: recipe-id })
        analytics-data (map-set recipe-analytics
          { recipe-id: recipe-id }
          (merge analytics-data { preparations: (+ (get preparations analytics-data) u1) })
        )
        true
      )
      
      (ok true)
    )
    ERR_RECIPE_NOT_FOUND
  )
)

;; Admin Functions
(define-public (update-service-fee (new-fee uint))
  (begin
    (asserts! (is-vault-owner) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-fee u1000) ERR_INVALID_COST) ;; Max 10%
    (var-set service-fee new-fee)
    (ok true)
  )
)

(define-public (certify-chef (chef principal))
  (begin
    (asserts! (is-vault-owner) ERR_NOT_AUTHORIZED)
    (match (map-get? chef-accounts { chef: chef })
      account-data (ok (map-set chef-accounts
        { chef: chef }
        (merge account-data { certified-chef: true })
      ))
      ERR_RECIPE_NOT_FOUND
    )
  )
)

;; Read-only Functions
(define-read-only (get-recipe-details (recipe-id uint))
  (map-get? culinary-recipes { recipe-id: recipe-id })
)

(define-read-only (get-chef-account (chef principal))
  (map-get? chef-accounts { chef: chef })
)

(define-read-only (get-recipe-analytics (recipe-id uint))
  (map-get? recipe-analytics { recipe-id: recipe-id })
)

(define-read-only (has-recipe-access (foodie principal) (recipe-id uint))
  (is-some (map-get? recipe-access { foodie: foodie, recipe-id: recipe-id }))
)

(define-read-only (has-bookmarked (foodie principal) (recipe-id uint))
  (is-some (map-get? recipe-bookmarks { foodie: foodie, recipe-id: recipe-id }))
)

(define-read-only (can-view-recipe (foodie principal) (recipe-id uint))
  (match (map-get? culinary-recipes { recipe-id: recipe-id })
    recipe-details
    (or
      (get open-access recipe-details)
      (is-eq foodie (get chef recipe-details))
      (is-some (map-get? recipe-access { foodie: foodie, recipe-id: recipe-id }))
    )
    false
  )
)

(define-read-only (get-service-fee)
  (var-get service-fee)
)

(define-read-only (get-total-recipes)
  (var-get total-recipes)
)

(define-read-only (get-next-recipe-id)
  (var-get next-recipe-id)
)