# Sports Betting Protocol

A decentralized peer-to-pool wagering platform for sporting events built on the Stacks blockchain using Clarity smart contracts. This protocol enables automated settlement, dynamic odds calculation, transparent payout distribution, and comprehensive bet tracking.

## Overview

The Sports Betting Protocol provides a trustless environment for users to place bets on sporting events with predetermined odds. The system features administrator-controlled event management, automated bet tracking, user statistics, daily spending limits, and batch settlement capabilities.

## Core Features

### Event Management
- Create sporting events with customizable outcomes (up to 10 per event)
- Define betting windows with specific start and end blocks
- Close betting periods and declare winners
- Support for multiple sports categories

### Betting System
- Place bets on event outcomes with fixed odds
- Minimum stake: 0.1 STX (100000000 microSTX)
- Maximum stake: 1,000,000 STX
- Odds range: 1.0x to 100.0x with precision factor of 10,000
- Automatic payout calculation based on stake and odds

### User Protection
- Daily spending limits per user (default: 10,000 STX)
- Bet cancellation before event starts
- Maximum 1,000 bets per user
- Complete bet history tracking

### Statistics and Analytics
- Platform-wide volume and bet count tracking
- Per-event statistics including total volume and outcome distribution
- Individual user statistics: total bets, wins, losses, and winnings
- Event-specific bet counts and volumes

## Smart Contract Architecture

### Data Structures

#### Bets Map
Stores individual bet information including user, event, outcome, amount, odds, status, and settlement details.

#### Events Map
Contains event metadata: name, category, timing, status, outcomes, and winning outcome.

#### User Maps
- user-bet-history: List of bet IDs per user
- user-stats: Aggregate statistics per user
- user-limits: Daily spending limits and reset tracking

#### Event Stats Map
Tracks bet counts, volumes, and outcome-specific volumes per event.

### Constants

#### Error Codes
- ERR-UNAUTHORIZED-ACCESS (u401): Action requires administrator privileges
- ERR-INVALID-PARAMETERS (u402): Invalid input parameters provided
- ERR-INSUFFICIENT-BALANCE (u403): Insufficient funds for operation
- ERR-EVENT-NOT-FOUND (u404): Requested event does not exist
- ERR-BETTING-CLOSED (u405): Betting period has ended
- ERR-BET-NOT-FOUND (u406): Requested bet does not exist
- ERR-ALREADY-SETTLED (u407): Bet has already been settled
- ERR-INVALID-ODDS (u408): Odds outside acceptable range
- ERR-BELOW-MINIMUM (u409): Amount below minimum stake
- ERR-EXCEEDS-MAXIMUM (u410): Amount exceeds maximum or daily limit
- ERR-WINDOW-EXPIRED (u411): Action window has expired
- ERR-INVALID-OUTCOME (u412): Invalid outcome selection
- ERR-EMPTY-STRING (u413): Required string is empty

#### Betting Limits
- min-stake-amount: 100,000,000 microSTX (0.1 STX)
- max-stake-amount: 100,000,000,000,000 microSTX (1,000,000 STX)
- min-odds-value: 10,000 (1.0x)
- max-odds-value: 1,000,000 (100.0x)
- odds-precision-factor: 10,000

#### System Parameters
- max-bets-per-user: 1,000
- max-outcomes-per-event: 10
- blocks-per-day: 144
- event-id-multiplier: 1,000,000

#### Status Codes

Bet Status:
- status-pending (u1): Bet placed, awaiting settlement
- status-won (u2): Bet won
- status-lost (u3): Bet lost
- status-void (u4): Bet voided
- status-refunded (u5): Bet refunded

Event Status:
- event-open (u1): Accepting bets
- event-closed (u2): Betting closed, awaiting results
- event-finalized (u3): Results declared
- event-cancelled (u4): Event cancelled

## Public Functions

### place-bet
```clarity
(place-bet (evt-id uint) (outcome-id uint) (stake uint) (odds uint))
```
Places a bet on a specific event outcome. Validates bet parameters, checks daily limits, updates statistics, and returns the bet ID.

Parameters:
- evt-id: Event identifier
- outcome-id: Selected outcome (1-indexed)
- stake: Bet amount in microSTX
- odds: Fixed odds with precision factor

Returns: Bet ID on success

### cancel-bet
```clarity
(cancel-bet (bet-id uint))
```
Cancels a pending bet before the event starts. Only the bet owner can cancel their own bets.

Parameters:
- bet-id: Identifier of the bet to cancel

Returns: Boolean success indicator

### create-event
```clarity
(create-event (event-name (string-ascii 128)) (sport-category (string-ascii 64)) 
              (start-block uint) (end-block uint) (outcome-list (list 10 (string-ascii 64))))
```
Creates a new sporting event. Administrator-only function.

Parameters:
- event-name: Name of the sporting event
- sport-category: Category or sport type
- start-block: Block height when betting opens
- end-block: Block height when betting closes
- outcome-list: List of possible outcomes (minimum 2, maximum 10)

Returns: Event ID on success

### close-event-betting
```clarity
(close-event-betting (evt-id uint))
```
Closes the betting period for an event. Administrator-only function.

Parameters:
- evt-id: Event identifier

Returns: Boolean success indicator

### set-event-winner
```clarity
(set-event-winner (evt-id uint) (winning-outcome uint))
```
Declares the winning outcome for a closed event. Administrator-only function.

Parameters:
- evt-id: Event identifier
- winning-outcome: ID of the winning outcome

Returns: Boolean success indicator

### settle-bet
```clarity
(settle-bet (bet-id uint) (new-status uint) (outcome (optional uint)))
```
Settles an individual bet with the specified status. Administrator-only function.

Parameters:
- bet-id: Identifier of the bet to settle
- new-status: Final status code
- outcome: Optional outcome result

Returns: Boolean success indicator

### batch-settle
```clarity
(batch-settle (settlements (list 100 {bet-id: uint, status: uint, result: (optional uint)})))
```
Settles multiple bets in a single transaction. Processes up to 100 settlements. Administrator-only function.

Parameters:
- settlements: List of settlement instructions

Returns: List of settlement results

### void-bet
```clarity
(void-bet (bet-id uint))
```
Voids a pending bet. Administrator-only function.

Parameters:
- bet-id: Identifier of the bet to void

Returns: Boolean success indicator

### toggle-platform
```clarity
(toggle-platform (active bool))
```
Enables or disables the entire platform. Administrator-only function.

Parameters:
- active: Platform status

Returns: New platform status

## Read-Only Functions

### get-bet
```clarity
(get-bet (bet-id uint))
```
Retrieves complete bet information.

Returns: Optional bet data

### get-user-bets
```clarity
(get-user-bets (user principal))
```
Retrieves all bets placed by a specific user.

Returns: List of optional bet data

### get-expected-payout
```clarity
(get-expected-payout (bet-id uint))
```
Calculates the expected payout for a bet based on its current status.

Returns: Optional payout amount

### get-event
```clarity
(get-event (evt-id uint))
```
Retrieves complete event information.

Returns: Optional event data

### get-event-stats
```clarity
(get-event-stats (evt-id uint))
```
Retrieves statistics for a specific event.

Returns: Optional event statistics

### get-user-stats
```clarity
(get-user-stats (user principal))
```
Retrieves aggregate statistics for a user.

Returns: Optional user statistics

### get-platform-stats
```clarity
(get-platform-stats)
```
Retrieves platform-wide statistics.

Returns: Platform statistics object

### list-active-events
```clarity
(list-active-events)
```
Placeholder for querying active events through external event manager.

Returns: Informational string