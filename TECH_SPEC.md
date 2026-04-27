# TECH_SPEC.md

# Finance Tracker

## Technical Specification

## MVP / iOS First

### 1. Document Purpose

This document defines the technical requirements for the Finance Tracker MVP.

The purpose of the MVP is to deliver the minimum working product required to support the core user loop:

* open the app
* add a transaction quickly
* receive immediate feedback
* preserve streak
* return the next day

The MVP is not intended to solve full-scale financial accounting. Its goal is to support a habit-forming product loop through a fast, simple, and reliable mobile experience. This principle is foundational for the product and should guide technical decisions.  

---

### 2. Product Scope

The MVP must support the following functional areas:

1. Quick transaction creation
2. Instant post-action feedback
3. Basic streak logic
4. Today summary
5. Transaction history grouped by day
6. Edit and delete of the latest transaction
7. Minimal user settings
8. Local persistence
9. Future-ready structure for backend sync

The MVP must not include:

* complex analytics
* charts and reporting
* goals
* multi-account support
* shared family budgets
* social features
* heavy customization
* subscription logic
* production-grade sync engine in the first implementation stage

These boundaries are required to keep the initial implementation aligned with the defined MVP scope. 

---

### 3. Target Platforms

#### 3.1 Phase 1

* iOS native application

#### 3.2 Phase 2

* Android native application

Both clients must eventually work against a single backend API and common data rules. iOS and Android must not communicate with each other directly. Both platforms must treat the backend as the single synchronization layer.  

---

### 4. Technology Stack

## 4.1 iOS

* Language: Swift
* UI Framework: SwiftUI
* Architecture: MVVM with Coordinator / AppRouter
* Networking: URLSession
* Local persistence: SQLite through a dedicated data layer
* Secure storage: Keychain
* Small local flags/settings: UserDefaults
* Push notifications: APNs (later phase)
* Package management: Swift Package Manager

The iOS implementation should avoid unnecessary dependencies during MVP unless a dependency clearly reduces complexity and remains aligned with maintainability requirements. 

## 4.2 Android (future phase)

* Language: Kotlin
* UI Framework: Jetpack Compose
* Architecture: MVVM
* Local persistence: Room
* Push notifications: FCM

Android is out of MVP implementation scope but must be considered in the shared backend and data contract design. 

## 4.3 Backend (future phase)

* Database: PostgreSQL
* API style: REST + JSON
* API contract: OpenAPI
* Authentication: JWT or session token model
* Push routing layer: APNs / FCM gateway
* Server time standard: UTC timestamps

Backend implementation is not required in the first local MVP build, but mobile architecture must be ready for later backend integration. 

---

### 5. Architecture Principles

#### 5.1 General Principles

The application architecture must satisfy the following requirements:

* fast transaction entry
* minimal UI latency
* resilience to poor or absent connectivity
* immediate local confirmation of user action
* clear separation of concerns
* extensibility for future sync and backend integration
* low accidental complexity

The product is habit-first. Therefore, speed of action and immediate response are more important than perfect data completeness in the first iteration. 

#### 5.2 Architectural Style

The application must use:

* feature-first project organization
* clean-ish layered architecture

Primary layers:

1. Presentation
2. Domain
3. Data
4. Core

Layer responsibilities:

##### Presentation

* SwiftUI views
* view models
* navigation / routing
* UI state mapping

##### Domain

* entities
* business rules
* use cases
* repository contracts

##### Data

* local storage access
* API client layer
* DTOs and mapping
* repository implementations
* sync preparation

##### Core

* shared utilities
* formatting
* configuration
* logging
* design tokens
* analytics abstractions

This structure is already aligned with the agreed source architecture and should be preserved. 

---

### 6. Project Structure

Recommended top-level structure:

```plaintext
FinanceTrackerApp/
├── App/
├── Core/
├── Domain/
├── Data/
├── Features/
└── Resources/
```

Reference structure for the iOS project:

```plaintext
FinanceTrackerApp/
├── App/
│   ├── FinanceTrackerApp.swift
│   ├── AppCoordinator.swift
│   ├── AppEnvironment.swift
│   └── DependencyContainer.swift
│
├── Core/
│   ├── Networking/
│   ├── Storage/
│   ├── Analytics/
│   ├── Notifications/
│   ├── UI/
│   └── Utils/
│
├── Domain/
│   ├── Entities/
│   ├── Repositories/
│   └── UseCases/
│
├── Data/
│   ├── API/
│   ├── Local/
│   ├── Remote/
│   ├── Mappers/
│   ├── Repositories/
│   └── Sync/
│
├── Features/
│   ├── Onboarding/
│   ├── QuickAdd/
│   ├── TransactionsFeed/
│   ├── Today/
│   ├── Streak/
│   ├── Profile/
│   └── Settings/
│
└── Resources/
    ├── Assets.xcassets
    ├── Localizable.strings
    └── Config/
```

This project structure must be treated as the baseline unless implementation realities require a small simplification during the first compiled skeleton. 

---

### 7. Functional Modules

The MVP must contain the following functional modules.

#### 7.1 Onboarding

Minimal onboarding only.

Includes:

* language selection
* notification permission request
* concise product value explanation

#### 7.2 Quick Add

This is the primary product module and the center of the MVP.

Includes:

* amount input
* transaction type switch: income / expense
* category suggestions
* preview/confirmation
* instant feedback after save

#### 7.3 Transactions Feed

Secondary scenario.

Includes:

* list grouped by day
* transactions inside each day block

#### 7.4 Today

Includes:

* today expense total
* transactions count
* short micro-insight

#### 7.5 Streak

Includes:

* current streak
* state for “earned today” / “not yet earned”
* motivational logic

#### 7.6 Settings / Profile

Includes:

* language
* default currency
* reminders
* timezone

This module split is already consistent with the defined source material and should remain unchanged for MVP. 

---

### 8. Core User Flow

The main flow must work as follows:

1. User opens the application
2. Main screen is immediately available
3. User selects transaction type
4. User enters a short free-form input such as:

   * `250`
   * `250 coffee`
   * `150 taxi`
5. System parses amount and attempts category match
6. System shows confirmation state
7. User confirms, edits, or cancels
8. Transaction is stored locally immediately
9. UI updates immediately with:

   * recorded amount
   * resolved category
   * updated streak
   * updated today summary
   * short emotional feedback
10. Synchronization with backend is deferred to a later phase

This flow is mandatory and should be optimized before any secondary capability is expanded.  

---

### 9. Local-First and Offline Behavior

Local persistence is mandatory in the MVP because the product requires:

* fast UX
* offline tolerance
* immediate user feedback
* local history rendering
* temporary independence from backend availability

The write flow must follow this rule:

1. User submits transaction
2. App writes transaction locally
3. UI reflects the result immediately
4. Sync is handled later

If sync fails in future phases, the transaction must remain in a pending outbox until retry. Even if the initial MVP does not implement full background sync, the data model and repository structure must be prepared for that direction.  

---

### 10. Data Ownership Model

#### 10.1 Local Database

The local database stores:

* user snapshot
* transactions
* categories
* daily summary cache
* streak snapshot
* sync queue / outbox
* onboarding and feature flags

#### 10.2 Server Database

The server database, in future phases, becomes the source of truth for:

* account state
* cross-device synchronization
* analytics
* push rules
* subscriptions
* experiments / feature flags

This separation is part of the agreed architecture and must be kept. 

---

### 11. Domain Model

The MVP must define at least the following domain entities.

#### 11.1 User

Fields:

* id
* created_at
* updated_at
* language
* timezone
* base_currency
* onboarding_completed
* reminders_enabled

#### 11.2 Device

Fields:

* id
* user_id
* platform
* push_token
* app_version
* last_seen_at

#### 11.3 Transaction

Primary core entity.

Fields:

* id
* user_id
* type
* amount
* currency
* category_id
* note
* raw_input
* occurred_at
* created_at
* updated_at
* deleted_at
* source
* sync_status
* client_idempotency_key

#### 11.4 Category

Fields:

* id
* name
* icon
* kind
* is_system
* sort_order
* created_at
* updated_at
* deleted_at

#### 11.5 CategoryAlias

Fields:

* id
* category_id
* user_id
* alias_text
* normalized_text
* language_code
* priority
* is_system
* created_at
* updated_at

This entity is required for text parsing and category resolution.

#### 11.6 Streak

Fields:

* user_id
* current_count
* best_count
* last_activity_date
* updated_at

#### 11.7 DailySummary

Fields:

* user_id
* date
* expense_total
* income_total
* transactions_count
* top_category_id

#### 11.8 CharacterState

Fields:

* user_id
* state
* mood_message
* updated_at

#### 11.9 ReminderSettings

Fields:

* user_id
* enabled
* preferred_time
* timezone
* last_sent_at

#### 11.10 SyncOutbox

Fields:

* id
* entity_type
* entity_id
* operation
* payload
* status
* retry_count
* next_retry_at
* created_at

These entities and field groups are already defined in the source materials and should be kept as the baseline model. 

---

### 12. Parsing Requirements

The MVP must support simple natural input parsing for transaction creation.

Example input:

* `150 coffee`
* `300 taxi`
* `500 salary`

Minimum parser behavior:

1. Detect numeric amount
2. Treat remaining text as candidate note / alias
3. Try to match alias against category aliases
4. Resolve category if confidence is sufficient
5. Fallback to generic category if needed

Category aliases are an explicit part of the product logic and are required to support fast entry scenarios such as:

* `150 кофе` → food
* `300 такси` → transport

This behavior was explicitly established as part of the architecture and data model. 

---

### 13. History Flow Requirements

The transaction history must:

* be accessible from the main navigation
* group transactions by day
* render day blocks in descending chronological order
* show transactions inside each day
* show per-day cash flow summary

The history view is not intended to be advanced analytics. Its purpose is to reinforce perceived control. 

---

### 14. Edit and Delete Flow Requirements

After transaction creation, the user must be able to:

* edit the latest transaction
* delete the latest transaction
* undo deletion where applicable

Editable fields:

* amount
* category
* transaction type

Deletion behavior:

* deletion confirmation must be clear
* undo path should be available
* streak behavior must remain predictable and transparent

This flow is part of the agreed MVP scope and must not be deferred if the transaction flow is considered complete. 

---

### 15. Cross-Platform Data Rules

To ensure future interoperability between iOS, Android, and backend, the system must follow these data rules from the beginning:

* amounts stored in decimal-safe or minor-unit safe format
* dates stored in UTC on the server side
* categories must have stable server identifiers
* deletion should use soft delete
* all mutable records must carry updated_at
* create operations should support idempotency
* deleted records must not be lost during sync

These rules are required even if only partially implemented in the first local MVP. 

---

### 16. Sync Strategy Preparation

The first MVP does not need full sync implementation, but architecture must anticipate it.

Future sync principles:

* last-write-wins for simple MVP conflict resolution
* idempotency key on create
* pending / synced / failed states
* outbox-based retry model
* stable API enums across platforms

This requirement is structural and affects repository design, data models, and local persistence choices today. 

---

### 17. Performance and UX Constraints

The application must satisfy the following constraints:

* transaction entry should take approximately five seconds or less
* UI should update immediately after confirmation
* core screens should be available without waiting for network
* the main transaction flow must avoid unnecessary modal complexity
* the product must minimize friction and reduce decision load

These are not optional UX preferences. They are core product constraints derived from the product strategy.  

---

### 18. Non-Goals and Anti-Patterns

The following are explicitly discouraged during MVP implementation:

* overengineering
* large generic frameworks before necessity
* business logic placed in SwiftUI views
* oversized view models with unrelated responsibilities
* premature backend dependency
* complex DI frameworks without a real need
* feature creep beyond the defined MVP scope

The implementation should remain simple, readable, and incrementally extendable. 

---

### 19. Delivery Sequence

Recommended implementation order:

1. Compilable project skeleton
2. Navigation structure
3. Domain models
4. Quick Add flow
5. Parser
6. Local persistence
7. Today summary
8. Streak logic
9. History screen
10. Edit/delete flow
11. Settings screen
12. Preparation for sync layer

This order is the most consistent with the agreed MVP design and technical skeleton. 

---

### 20. Acceptance Criteria for MVP

The MVP can be considered technically complete when all of the following are true:

1. The application builds and runs as a native iOS app
2. A user can add income or expense from the main screen
3. Free-form text input can parse amount and resolve or suggest category
4. A transaction is stored locally immediately
5. The main screen updates immediately after save
6. The app displays streak information
7. The app displays today summary
8. Transaction history is grouped by day
9. The latest transaction can be edited or deleted
10. Basic settings exist for language, currency, reminders, and timezone
11. The architecture is structured for future backend and sync integration

---

### 21. Final Technical Directive

Every technical decision in the MVP should be evaluated against this question:

Does this help the user complete the core loop faster, more reliably, and with less friction?

If the answer is no, the change should be deferred.
