# PROJECT_BRIEF.md

# Finance Tracker

## Product Specification

## MVP

---

### 1. Document Purpose

This document defines the product requirements for the Finance Tracker MVP.

The goal of the MVP is to validate a habit-forming product loop around daily transaction recording.

The MVP is not intended to provide full financial management functionality. It is designed to test whether users:

* return to the product daily
* perform at least one action per day
* develop a behavioral pattern of recording transactions

---

### 2. Product Definition

Finance Tracker is a habit-first product.

The primary function of the product is not financial accounting, but behavioral reinforcement through a simple, repeatable action.

The product must:

* reduce friction to near zero
* provide immediate feedback
* create a sense of continuity (streak)
* introduce minimal but meaningful perception of control

The product must not require correctness, completeness, or discipline at the early stage of use.

---

### 3. Core Loop

The product is built around a single core loop:

Trigger → Action → Feedback → Emotion → Return 

#### 3.1 Trigger

* User spends money
* User remembers the need to record a transaction

#### 3.2 Action

* User opens the app
* Inputs a short string (e.g. “150 coffee”)
* Confirms transaction

Target duration: ≤ 5 seconds

#### 3.3 Feedback

The system immediately returns:

* recorded amount
* resolved category
* today summary
* updated streak

#### 3.4 Emotion

The system produces a short emotional response through messaging.

Examples:

* neutral acknowledgment
* positive reinforcement
* light negative feedback

#### 3.5 Return Driver

User returns due to:

* streak continuity
* loss aversion
* perceived control
* emotional reinforcement

---

### 4. Target Audience

Primary segment:

* Age: 18–30
* Has income
* Lacks financial control
* Has attempted tracking before
* Has abandoned previous solutions

Behavioral characteristics:

* does not want complexity
* avoids effort-heavy tools
* forgets to record consistently
* experiences anxiety related to money

---

### 5. Core Problems

The MVP addresses the following problems:

1. Lack of visibility into spending
2. Lack of perceived control
3. Lack of consistent behavior (habit)

Users do not want to manage finances.
Users want to feel in control without effort. 

---

### 6. Product Goal

The MVP must validate the following hypothesis:

If a user can perform one simple action per day with immediate feedback and continuity (streak), then:

* the user will return daily
* the user will repeat the action
* a habit will begin to form

The success of the MVP is measured by behavior, not data accuracy.

---

### 7. MVP Scope

#### 7.1 Included Functionality

The MVP must include:

1. Transaction creation (quick add)
2. Immediate feedback after action
3. Streak tracking
4. Today summary
5. Transaction history grouped by day
6. Edit and delete functionality
7. Minimal settings
8. Local-first data handling

#### 7.2 Optional Enhancements

May be included if simple:

* reminders (once per day)
* basic character feedback logic
* category suggestions

#### 7.3 Explicit Exclusions

The MVP must not include:

* advanced analytics
* charts or reports
* goal systems
* multi-account logic
* shared/family accounts
* social features
* detailed customization
* subscription/paywall systems

These are intentionally excluded to preserve focus on the core loop. 

---

### 8. User Experience Principles

#### 8.1 Speed over accuracy

The product must favor fast input over precise data.

#### 8.2 Simplicity over completeness

The product must avoid any unnecessary steps or decisions.

#### 8.3 Immediate feedback

Every action must produce an immediate visible result.

#### 8.4 Minimal cognitive load

The user should not need to think about how to use the product.

---

### 9. Main Screen Requirements

The main screen must:

* be the entry point for the primary action
* present a clear call to action
* expose streak status
* provide a short contextual message

Required elements:

* current streak
* short feedback/insight text (≤ 5–6 words)
* primary action prompt
* input entry access
* income / expense actions
* navigation to history and settings

The screen must prioritize action over information. 

---

### 10. User Behavior Model

At early stages, the user:

* forgets to record transactions
* lacks discipline
* avoids effort

Therefore, the system must:

* reduce requirements (1 action per day is sufficient)
* avoid penalties for imperfect behavior
* reinforce any interaction as positive progress

The initial goal is not full tracking but continuity. 

---

### 11. Retention Mechanics

User return is driven by:

1. Habit formation
2. Loss aversion (streak preservation)
3. Emotional feedback
4. Perceived progress

Users do not return for utility.
Users return to avoid losing progress. 

---

### 12. Success Metrics

The MVP must be evaluated using the following metrics:

Activation:

* percentage of users who create at least one transaction

Target: ≥ 60%

Day 1 Retention:

* percentage of users who return the next day

Target: ≥ 35–45%

3-Day Habit:

* percentage of users active at least 3 days in the first 7

Target: ≥ 25–30%

Frequency:

* average number of transactions per active user per day

Target: ≥ 2–4

These metrics determine product viability. 

---

### 13. Failure Conditions

The MVP is considered unsuccessful if:

* users do not return the next day
* users perform only a single interaction
* users do not form a repeating behavior
* transaction entry feels slow or complex
* feedback is absent or delayed

---

### 14. Product Constraints

The following constraints must be strictly enforced:

* transaction entry must be fast (≤ 5 seconds)
* no mandatory setup before first action
* no dependency on network for core flow
* no multi-step flows for basic actions
* no blocking UI states

---

### 15. Product Development Rule

Every product decision must be evaluated against the core loop.

If a feature does not:

* reduce friction
* increase speed
* improve feedback
* strengthen return behavior

it must be deferred.

---

### 16. Acceptance Criteria

The MVP is complete when:

* a user can open the app and create a transaction within seconds
* the app responds immediately with feedback
* streak is visible and updated
* today summary is visible
* history is accessible and readable
* user can edit or delete the latest transaction
* the app works without network connectivity

---

### 17. Final Directive

The product must prioritize behavior over functionality.

If users:

* return daily
* perform at least one action per day

then the MVP is successful.

All further development should be based on this condition.
