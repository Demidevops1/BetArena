# Match Wager

A Clarity smart contract for peer-to-peer sports betting using parimutuel pooling, where bettors wager against each other rather than against a house, with oracle-based settlement.

## Overview

Match Wager implements a transparent, fair sports betting platform where all stakes are pooled together and winners receive proportional payouts based on their contribution to the winning side. No house edge—just pure peer-to-peer wagering with automated distribution.

## Features

- **Peer-to-Peer Betting**: Wager against other users, not the house
- **Parimutuel System**: Winners split the entire pool proportionally
- **Three-Way Markets**: Team A, Team B, or Draw outcomes
- **Transparent Odds**: Real-time pool distribution shows implied odds
- **Event Lifecycle Management**: Clear progression from open to settled
- **Oracle Settlement**: Trusted result verification
- **Multi-Event Tracking**: Bet on up to 50 concurrent events
- **Automated Payouts**: Calculate and claim winnings on-chain

## Use Cases

- **Professional Sports**: Football, basketball, soccer, hockey betting
- **Esports Tournaments**: Competitive gaming match wagering
- **Fantasy Leagues**: Season-long betting pools
- **Special Events**: Olympics, World Cup, championship games
- **Community Betting**: Friend groups wagering on local games
- **Prediction Markets**: Any binary or three-outcome events

## How Parimutuel Betting Works

Unlike traditional sportsbooks with fixed odds, parimutuel betting pools all stakes together:

1. **Everyone Bets**: All wagers go into a common pool
2. **Pool Divides**: Stakes separated by predicted outcome (Team A, Team B, Draw)
3. **Event Settles**: Oracle declares the actual winner
4. **Winners Split**: Winning side divides the entire pool proportionally

### Payout Formula

```
Your Payout = (Your Stake × Total Pool) ÷ Winning Side Pool
Your Profit = Your Payout - Your Stake
```

### Example Scenario

**Premier League Match: Arsenal vs Chelsea**

**Pool Distribution:**
- Arsenal wins: 6,000 tokens (60 bettors)
- Chelsea wins: 3,000 tokens (30 bettors)  
- Draw: 1,000 tokens (10 bettors)
- **Total Pool**: 10,000 tokens

**You bet**: 100 tokens on Arsenal

**Arsenal wins!**

**Your payout**: (100 × 10,000) ÷ 6,000 = **166.67 tokens**  
**Your profit**: 166.67 - 100 = **66.67 tokens** (66.67% return)

**If someone bet**: 300 tokens on Arsenal  
**Their payout**: (300 × 10,000) ÷ 6,000 = **500 tokens**  
**Their profit**: 200 tokens (66.67% return—same percentage!)

## Event Lifecycle

```
1. OPEN → Accepting bets from users
        ↓
2. LOCKED → Betting closed, match in progress
        ↓
3. SETTLED → Oracle declares winner
        ↓
4. CLAIMED → Winners claim payouts
```

## Contract Functions

### Public Functions

#### `create-event`
Creates a new sporting event for betting.

**Parameters:**
- `event-name` (string-ascii 64): Event description
- `team-a` (string-ascii 32): Home team/first competitor
- `team-b` (string-ascii 32): Away team/second competitor
- `event-time` (uint): Scheduled match time (block height)

**Returns:** Event ID (uint)

**Example:**
```clarity
;; Create NBA Finals Game 7 betting event
(contract-call? .match-wager create-event
    "NBA Finals 2025 - Game 7"
    "Lakers"
    "Celtics"
    u1050000  ;; Event time
)
```

#### `place-bet`
Place a wager on an event outcome.

**Parameters:**
- `event-id` (uint): The event to bet on
- `predicted-outcome` (uint): Your prediction (u1=Team A, u2=Team B, u3=Draw)
- `stake-amount` (uint): Amount to wager

**Returns:** Success boolean

**Restrictions:** Event must be open, one bet per user per event

**Example:**
```clarity
;; Bet 1,000 tokens on Lakers (Team A) to win
(contract-call? .match-wager place-bet
    u0           ;; Event ID
    u1           ;; Team A wins
    u1000000000  ;; 1,000 tokens
)
```

#### `lock-event`
Locks an event to prevent further betting (typically when match starts).

**Parameters:**
- `event-id` (uint): The event to lock

**Returns:** Success boolean

**Restrictions:** Only contract owner, event must be open

#### `settle-event`
Declares the final outcome of a match.

**Parameters:**
- `event-id` (uint): The event to settle
- `final-outcome` (uint): Actual result (u1/u2/u3)

**Returns:** Success boolean

**Restrictions:** Only contract owner, event must be locked

**Example:**
```clarity
;; Lakers won Game 7
(contract-call? .match-wager settle-event u0 u1)
```

#### `claim-winnings`
Allows winners to claim their payout.

**Parameters:**
- `event-id` (uint): The event to claim from

**Returns:** Payout amount (uint)

**Restrictions:** Event settled, bet placed, not already claimed

**Example:**
```clarity
;; Claim your winnings from event 0
(contract-call? .match-wager claim-winnings u0)
;; Returns: (ok u1666666667)  <- Your payout amount
```

### Read-Only Functions

#### `get-event-info`
Retrieves complete details about an event.

**Parameters:**
- `event-id` (uint)

**Returns:** Event object
```clarity
{
    event-name: (string-ascii 64),
    team-a: (string-ascii 32),
    team-b: (string-ascii 32),
    event-time: uint,
    creator: principal,
    status: uint,
    final-outcome: (optional uint),
    total-staked-a: uint,
    total-staked-b: uint,
    total-staked-draw: uint
}
```

#### `get-user-bet`
Gets details about a user's bet on an event.

**Parameters:**
- `event-id` (uint)
- `bettor` (principal)

**Returns:** Bet object
```clarity
{
    predicted-outcome: uint,
    stake-amount: uint,
    placed-at: uint,
    claimed: bool
}
```

#### `get-bettor-events`
Lists all events a user has bet on.

**Parameters:**
- `bettor` (principal)

**Returns:** List of event IDs (up to 50)

#### `calculate-potential-payout`
Calculates what you would win if your prediction is correct.

**Parameters:**
- `event-id` (uint)
- `bettor` (principal)

**Returns:** Potential payout amount (uint)

**Example:**
```clarity
;; See what you'd win if Team A wins
(contract-call? .match-wager calculate-potential-payout u0 tx-sender)
;; Returns: (ok u1666666667)
```

#### `get-event-odds`
Shows current pool distribution (implied odds).

**Parameters:**
- `event-id` (uint)

**Returns:** Pool breakdown object
```clarity
{
    team-a-pool: uint,
    team-b-pool: uint,
    draw-pool: uint,
    total-pool: uint
}
```

**Example:**
```clarity
(contract-call? .match-wager get-event-odds u0)
;; Returns: { team-a-pool: u6000, team-b-pool: u3000, draw-pool: u1000, total-pool: u10000 }
;; Implied odds: Team A 60%, Team B 30%, Draw 10%
```

## Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | OPEN | Accepting bets |
| u2 | LOCKED | Betting closed, awaiting match result |
| u3 | SETTLED | Winner declared, claiming open |
| u4 | CANCELLED | Event cancelled (not implemented) |

## Outcome Codes

| Code | Outcome | Description |
|------|---------|-------------|
| u1 | TEAM_A | Home team/first competitor wins |
| u2 | TEAM_B | Away team/second competitor wins |
| u3 | DRAW | Match ends in a tie |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u400 | err-owner-only | Only owner can perform action |
| u401 | err-not-found | Event or bet doesn't exist |
| u402 | err-already-exists | Duplicate entry |
| u403 | err-bet-closed | Event not accepting bets |
| u404 | err-insufficient-stake | Stake amount too low |
| u405 | err-already-placed | User already bet on this event |
| u406 | err-not-settled | Event not yet settled |
| u407 | err-already-settled | Event already settled |
| u408 | err-already-claimed | Winnings already claimed |
| u409 | err-invalid-outcome | Invalid outcome specified |

## Complete Workflow Example

### Creating and Betting on an Event

```clarity
;; 1. Alice creates a Champions League match
(contract-call? .match-wager create-event
    "UEFA Champions League Final 2025"
    "Real Madrid"
    "Manchester City"
    u1055000
)
;; Returns: (ok u0)  <- Event ID

;; 2. Check initial event info
(contract-call? .match-wager get-event-info u0)
;; All pools show u0 (no bets yet)

;; 3. Bob bets 500 tokens on Real Madrid
(contract-call? .match-wager place-bet u0 u1 u500000000)

;; 4. Charlie bets 800 tokens on Man City
(contract-call? .match-wager place-bet u0 u2 u800000000)

;; 5. Diana bets 200 tokens on a Draw
(contract-call? .match-wager place-bet u0 u3 u200000000)

;; 6. Check current odds
(contract-call? .match-wager get-event-odds u0)
;; Returns: { team-a-pool: u500000000, team-b-pool: u800000000, 
;;            draw-pool: u200000000, total-pool: u1500000000 }

;; 7. Bob checks his potential payout
(contract-call? .match-wager calculate-potential-payout u0 'SP2J6Z...)
;; Returns: (ok u1500000000)  <- Would win 1,500 if Real Madrid wins
;; That's 3x return (500 bet → 1,500 payout = 1,000 profit)

;; 8. Match is about to start - admin locks betting
(contract-call? .match-wager lock-event u0)

;; 9. Match ends: Real Madrid wins 2-1
(contract-call? .match-wager settle-event u0 u1)

;; 10. Bob claims his winnings
(contract-call? .match-wager claim-winnings u0)
;; Returns: (ok u1500000000)  <- Bob receives 1,500 tokens!

;; 11. Charlie (bet on Man City) checks his situation
(contract-call? .match-wager claim-winnings u0)
;; Returns: (ok u0)  <- Lost bet, no payout
```

## Advantages of Parimutuel Betting

✅ **No House Edge**: 100% of stakes returned to winners  
✅ **Community-Driven Odds**: Market determines odds, not bookmakers  
✅ **Transparent Pools**: See exactly where money is going  
✅ **Fair Distribution**: Proportional payouts reward all winners equally  
✅ **No Counterparty Risk**: Contract holds all funds  

## Disadvantages to Consider

⚠️ **Changing Odds**: Your payout odds change as more people bet  
⚠️ **Unknown Final Odds**: Don't know exact payout until betting closes  
⚠️ **Small Pool Risk**: Few bettors = volatile odds  
⚠️ **Oracle Dependency**: Requires trusted admin for settlement  

## Security Considerations

- **One Bet Per Event**: Users can only bet once per event
- **Locked Betting**: No bets accepted after lock
- **Immutable Bets**: Cannot change bet after placement
- **Claim Once**: Winners can only claim once
- **Owner Settlement**: Only contract owner can settle events (oracle role)
- **Status Enforcement**: Actions only allowed in appropriate states
- **Stake Validation**: Must bet positive amounts

## Oracle Integration

The contract requires a trusted oracle (contract owner) to:
1. **Lock events** when matches start
2. **Verify outcomes** from official sources
3. **Settle events** with correct results

**Production Implementation Ideas:**
- Chainlink Sports Data feeds
- Multi-signature oracle committees  
- Time-delayed settlement with dispute period
- API integration with sports data providers
- Decentralized oracle networks (e.g., Band Protocol)

## Integration Example

### Building a Betting Dashboard

```clarity
;; Get user's active bets with potential payouts
(define-read-only (get-user-dashboard (user principal))
    (let
        (
            (user-event-ids (unwrap! (contract-call? .match-wager get-bettor-events user) (list)))
        )
        (map get-bet-summary user-event-ids)
    )
)

;; Calculate total potential winnings
(define-read-only (get-total-potential (user principal))
    (let
        (
            (events (unwrap! (contract-call? .match-wager get-bettor-events user) (list)))
        )
        (fold + (map calculate-event-potential events) u0)
    )
)
```

## Limitations

- **Oracle Dependency**: Requires trusted admin for result verification
- **No Escrow**: Tracks stakes but doesn't hold funds (production needs token integration)
- **One Bet Per Event**: Users can't place multiple bets on same event
- **No Live Betting**: No in-play wagering functionality
- **No Cancellation**: No refund mechanism for cancelled events
- **Fixed Outcomes**: Only supports three-way markets

## Future Enhancements

- **Token Escrow**: Integrate with FT standard to hold stakes in contract
- **Multi-Market Support**: Over/under, handicap, prop bets
- **Live Betting**: Allow betting during match with dynamic locking
- **Dispute Resolution**: Time-delayed settlement with challenge period
- **Decentralized Oracles**: Integrate with oracle networks
- **Liquidity Pools**: Hybrid model with liquidity providers
- **Parlay Bets**: Combine multiple events into single bet
- **Cash Out**: Early settlement before event concludes
- **Commission System**: Small fee for platform sustainability
- **Event Cancellation**: Refund mechanism for cancelled matches

## Best Practices for Bettors

1. **Bet Early**: Early bets often get better odds (lower pools)
2. **Monitor Pools**: Check odds before betting closes
3. **Diversify**: Spread bets across multiple events
4. **Calculate Returns**: Use potential payout function before betting
5. **Claim Promptly**: Don't forget to claim winnings after settlement

## Legal Disclaimer

This contract is for educational purposes and demonstration of blockchain technology. Sports betting and gambling are regulated activities in most jurisdictions. Users are solely responsible for ensuring their use complies with all applicable local, state, and federal laws. The developers assume no liability for any legal consequences arising from use of this contract.

## Resources

- [Parimutuel Betting Explained](https://en.wikipedia.org/wiki/Parimutuel_betting)
- [Clarity Language Documentation](https://docs.stacks.co/clarity)
- [Sports Betting Odds Guide](https://www.investopedia.com/articles/dictionary/042215/understand-math-behind-betting-odds-gambling.asp)

## Support

For questions, issues, or feature requests, please open an issue in the repository.