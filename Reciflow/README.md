# Reciflow - Decentralized Recipe Sharing Platform

A blockchain-based smart contract built on Stacks for sharing, discovering, and monetizing culinary recipes in a decentralized manner.

## Overview

Reciflow enables chefs and home cooks to share their recipes on-chain, monetize their culinary knowledge, and build a reputation within a decentralized cooking community. The platform supports both free (open-access) and paid recipes, with built-in analytics and chef certification features.

## Features

### For Chefs
- **Recipe Publishing**: Share recipes with detailed information including ingredients, preparation time, cuisine type, and media links
- **Monetization**: Set custom access costs for your recipes and earn revenue
- **Chef Profiles**: Create and manage professional chef accounts with background information
- **Analytics**: Track bookmarks, preparations, and engagement for each recipe
- **Certification**: Vault owners can certify reputable chefs for enhanced credibility
- **Revenue Tracking**: Monitor total earnings across all recipes

### For Food Enthusiasts
- **Recipe Discovery**: Browse recipes by cuisine type, preparation time, and more
- **Flexible Access**: View free recipes or unlock premium content by paying access fees
- **Bookmarking**: Save favorite recipes for easy access later
- **Preparation Logging**: Track when you've made a recipe
- **Chef Following**: Discover recipes from certified and established chefs

### Platform Features
- **Service Fee System**: Configurable platform fee (default 2%) on recipe purchases
- **Access Control**: Smart verification of recipe ownership and access rights
- **On-Chain Storage**: All recipe data permanently stored on blockchain
- **Analytics Dashboard**: Comprehensive metrics for recipe performance

## Contract Architecture

### Constants
```clarity
VAULT_OWNER         - Contract deployer with admin privileges
ERR_NOT_AUTHORIZED  - Authorization failure (u100)
ERR_RECIPE_NOT_FOUND - Recipe doesn't exist (u101)
ERR_DUPLICATE_RECIPE - Already exists (u102)
ERR_INVALID_COST    - Invalid price value (u103)
ERR_INSUFFICIENT_BALANCE - Not enough STX (u104)
ERR_INVALID_TIME    - Invalid time value (u105)
ERR_INVALID_CUISINE - Invalid cuisine type (u106)
```

### Data Structures

#### culinary-recipes
Stores complete recipe information:
- `chef`: Recipe creator's principal
- `dish-name`: Name of the dish (max 100 chars)
- `recipe-notes`: Detailed instructions (max 500 chars)
- `media-link`: URL to recipe image/video (max 100 chars)
- `prep-time`: Preparation time in minutes
- `cuisine-type`: Category (e.g., "Italian", "Mexican")
- `access-cost`: Price in microSTX (0 for free)
- `open-access`: Boolean for free access
- `published-at`: Block height when published
- `times-prepared`: Counter for recipe usage
- `chef-earnings`: Total revenue earned

#### chef-accounts
Chef profile information:
- `chef-name`: Display name (max 50 chars)
- `culinary-background`: Bio/credentials (max 200 chars)
- `recipes-shared`: Total recipe count
- `total-revenue`: Lifetime earnings
- `certified-chef`: Verification status

#### recipe-access
Tracks paid recipe unlocks:
- `unlocked-at`: Block height of purchase
- `amount-paid`: Price paid in microSTX

#### recipe-bookmarks
User's saved recipes:
- `bookmarked-at`: Block height when bookmarked

#### recipe-analytics
Engagement metrics:
- `bookmarks`: Total bookmark count
- `preparations`: Times recipe was made
- `ratings`: Rating count (future feature)

## Public Functions

### Chef Account Management

#### `establish-chef-account`
Create a new chef profile.
```clarity
(establish-chef-account 
  (chef-name (string-ascii 50))
  (culinary-background (string-ascii 200)))
```
- **Parameters**: Chef name and background description
- **Returns**: `(ok true)` on success
- **Errors**: `ERR_DUPLICATE_RECIPE` if account exists

#### `revise-chef-account`
Update existing chef profile information.
```clarity
(revise-chef-account 
  (chef-name (string-ascii 50))
  (culinary-background (string-ascii 200)))
```
- **Returns**: `(ok true)` on success
- **Errors**: `ERR_RECIPE_NOT_FOUND` if account doesn't exist

### Recipe Management

#### `share-recipe`
Publish a new recipe to the platform.
```clarity
(share-recipe 
  (dish-name (string-ascii 100))
  (recipe-notes (string-ascii 500))
  (media-link (string-ascii 100))
  (prep-time uint)
  (cuisine-type (string-ascii 50))
  (access-cost uint)
  (open-access bool))
```
- **Parameters**: Complete recipe details including monetization settings
- **Returns**: `(ok recipe-id)` - Unique identifier for the recipe
- **Validation**: 
  - `prep-time` must be > 0
  - `access-cost` must be >= 0
- **Side Effects**: 
  - Creates recipe entry
  - Initializes analytics
  - Updates chef's recipe count
  - Auto-creates chef account if doesn't exist

#### `unlock-recipe`
Purchase access to a paid recipe.
```clarity
(unlock-recipe (recipe-id uint))
```
- **Parameters**: Recipe ID to unlock
- **Returns**: `(ok true)` on success
- **Payment Flow**:
  1. Calculates service fee (default 2%)
  2. Transfers net amount to chef
  3. Transfers service fee to vault owner
  4. Records access grant
- **Errors**: 
  - `ERR_INVALID_COST` if recipe is free
  - `ERR_NOT_AUTHORIZED` if trying to buy own recipe
  - `ERR_DUPLICATE_RECIPE` if already purchased
  - `ERR_RECIPE_NOT_FOUND` if recipe doesn't exist

### Bookmarking

#### `bookmark-recipe`
Save a recipe to your bookmarks.
```clarity
(bookmark-recipe (recipe-id uint))
```
- **Returns**: `(ok true)` on success
- **Side Effects**: Increments bookmark count in analytics
- **Errors**: `ERR_DUPLICATE_RECIPE` if already bookmarked

#### `remove-bookmark`
Remove a recipe from bookmarks.
```clarity
(remove-bookmark (recipe-id uint))
```
- **Returns**: `(ok true)` on success
- **Side Effects**: Decrements bookmark count in analytics
- **Errors**: `ERR_RECIPE_NOT_FOUND` if not bookmarked

### Analytics

#### `log-preparation`
Record that you've prepared a recipe.
```clarity
(log-preparation (recipe-id uint))
```
- **Returns**: `(ok true)` on success
- **Side Effects**: 
  - Increments recipe's `times-prepared` counter
  - Updates analytics preparation count
- **Note**: No access control - anyone can log preparations

## Admin Functions

#### `update-service-fee`
Adjust the platform service fee.
```clarity
(update-service-fee (new-fee uint))
```
- **Authorization**: Vault owner only
- **Parameters**: Fee in basis points (200 = 2%)
- **Validation**: Maximum 10% (1000 basis points)
- **Returns**: `(ok true)` on success

#### `certify-chef`
Grant certification status to a chef.
```clarity
(certify-chef (chef principal))
```
- **Authorization**: Vault owner only
- **Parameters**: Chef's principal address
- **Returns**: `(ok true)` on success
- **Errors**: `ERR_RECIPE_NOT_FOUND` if chef account doesn't exist

## Read-Only Functions

### `get-recipe-details`
Retrieve complete recipe information.
```clarity
(get-recipe-details (recipe-id uint))
```
- **Returns**: Optional recipe map or `none`

### `get-chef-account`
Get chef profile information.
```clarity
(get-chef-account (chef principal))
```
- **Returns**: Optional chef account map or `none`

### `get-recipe-analytics`
Fetch engagement metrics for a recipe.
```clarity
(get-recipe-analytics (recipe-id uint))
```
- **Returns**: Optional analytics map or `none`

### `has-recipe-access`
Check if a user has unlocked a recipe.
```clarity
(has-recipe-access (foodie principal) (recipe-id uint))
```
- **Returns**: `true` if access granted, `false` otherwise

### `has-bookmarked`
Check if a user bookmarked a recipe.
```clarity
(has-bookmarked (foodie principal) (recipe-id uint))
```
- **Returns**: `true` if bookmarked, `false` otherwise

### `can-view-recipe`
Comprehensive check if user can view recipe content.
```clarity
(can-view-recipe (foodie principal) (recipe-id uint))
```
- **Returns**: `true` if any of:
  - Recipe has open access
  - User is the recipe's chef
  - User has purchased access
- **Use Case**: Frontend display logic

### `get-service-fee`
Get current platform fee in basis points.
```clarity
(get-service-fee)
```
- **Returns**: Current fee (e.g., 200 for 2%)

### `get-total-recipes`
Get total number of recipes on platform.
```clarity
(get-total-recipes)
```
- **Returns**: Recipe count

### `get-next-recipe-id`
Get the next available recipe ID.
```clarity
(get-next-recipe-id)
```
- **Returns**: Next recipe ID that will be assigned

## Usage Examples

### Scenario 1: Chef Publishing a Free Recipe

```clarity
;; Create chef account
(contract-call? .recipe-vault establish-chef-account 
  "Chef Maria" 
  "Italian cuisine specialist with 15 years experience")

;; Share a free pasta recipe
(contract-call? .recipe-vault share-recipe
  "Classic Carbonara"
  "Traditional Roman pasta with eggs, pecorino, guanciale..."
  "https://example.com/carbonara.jpg"
  u30  ;; 30 minutes prep time
  "Italian"
  u0   ;; Free recipe
  true ;; Open access
)
```

### Scenario 2: Monetizing Premium Content

```clarity
;; Share premium recipe with access cost
(contract-call? .recipe-vault share-recipe
  "Secret Family Ragu"
  "My grandmother's 100-year-old recipe..."
  "https://example.com/ragu.jpg"
  u180  ;; 3 hours prep time
  "Italian"
  u1000000  ;; 1 STX access cost
  false     ;; Paid access only
)
```

### Scenario 3: User Discovering and Purchasing

```clarity
;; Check if can view recipe
(contract-call? .recipe-vault can-view-recipe tx-sender u1)

;; Purchase access (sends STX automatically)
(contract-call? .recipe-vault unlock-recipe u1)

;; Bookmark for later
(contract-call? .recipe-vault bookmark-recipe u1)

;; Log when you prepare it
(contract-call? .recipe-vault log-preparation u1)
```

### Scenario 4: Admin Operations

```clarity
;; Update platform fee to 3%
(contract-call? .recipe-vault update-service-fee u300)

;; Certify an established chef
(contract-call? .recipe-vault certify-chef 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Economics

### Revenue Model
- **Chefs**: Receive 98% of recipe sales (with default 2% fee)
- **Platform**: Collects 2% service fee on all transactions
- **Adjustable**: Vault owner can modify fee up to 10% maximum

### Pricing Flexibility
- Free recipes for community building
- Premium recipes for exclusive content
- Chef sets own prices based on recipe value
- No minimum or maximum price restrictions

## Security Considerations

### Access Control
- Only vault owner can update fees and certify chefs
- Only recipe chef can modify their own recipes (if update functions added)
- Payment verification ensures no self-purchases
- Duplicate prevention for bookmarks and purchases

### Financial Safety
- STX transfers happen atomically within unlock function
- Service fee calculated accurately with basis points
- No reentrancy vulnerabilities in payment flow
- Chef earnings tracked separately from access cost

### Data Integrity
- Recipe IDs auto-increment preventing collisions
- Block height timestamps are immutable
- Analytics updated atomically with actions
- No external contract dependencies

## Future Enhancements

Potential features for future versions:
- Recipe rating system (infrastructure already in place)
- Recipe editing and versioning
- Cuisine type validation
- Advanced search and filtering
- Chef reputation scores based on analytics
- Recipe collections/cookbooks
- Tip jar for free recipes
- Collaborative recipes
- Seasonal recipe promotions
- NFT integration for unique recipes

## Development

### Prerequisites
- Clarity CLI or Clarinet for testing
- Stacks wallet for deployment
- Understanding of Stacks blockchain

### Testing Checklist
- [ ] Chef account creation and updates
- [ ] Recipe publishing (free and paid)
- [ ] Payment flow and fee calculation
- [ ] Access control validation
- [ ] Bookmark operations
- [ ] Analytics updates
- [ ] Admin functions
- [ ] Read-only function accuracy

### Deployment Steps
1. Configure vault owner address
2. Set initial service fee
3. Deploy contract to testnet
4. Test all public functions
5. Verify payment calculations
6. Deploy to mainnet