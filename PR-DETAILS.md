## Overview

This PR introduces the complete Deep Work Window Market system - a blockchain-based time management platform that uses market mechanisms to allocate attention slots to high-impact tasks.

## What's New

### Core Smart Contracts

Three interconnected Clarity smart contracts that work together to create a task auction marketplace:

**impact-bidder.clar** (243 lines)
- Task registration with impact, urgency, and duration parameters
- Multi-factor scoring algorithm combining leverage, time-sensitivity, and effort ratios
- Automated bid placement system with balance management
- Comprehensive task lifecycle tracking

**conflict-resolver.clar** (269 lines)
- Vickrey (second-price sealed-bid) auction implementation
- Conflict detection for overlapping time slot claims
- Sealed bid submission with cryptographic hash verification
- Fair winner determination following auction economics principles

**slot-keeper.clar** (276 lines)
- Time slot creation and lifecycle management
- Slot locking mechanism for winning tasks
- Pre-commit reminder scheduling system
- Task completion tracking with blockchain timestamps

## Technical Highlights

### Impact Scoring Algorithm

Tasks are evaluated across three dimensions:
- **Leverage Score**: Impact divided by effort (weighted 50%)
- **Time Sensitivity**: Urgency divided by duration (weighted 30%)
- **Effort Ratio**: Tiered scoring based on duration buckets (weighted 20%)

### Vickrey Auction Mechanics

- Participants submit cryptographically sealed bids
- Winner pays the second-highest price
- Incentivizes truthful bidding behavior
- Two-phase process: bidding period followed by reveal phase

### State Management

- Efficient map-based storage for tasks, bids, auctions, and slots
- Principal-based access control throughout
- Optional types for nullable relationships
- Comprehensive error handling with descriptive codes

## Contract Statistics

| Contract | Lines | Public Functions | Read-Only Functions |
|----------|-------|------------------|---------------------|
| impact-bidder | 243 | 6 | 7 |
| conflict-resolver | 269 | 7 | 7 |
| slot-keeper | 276 | 7 | 9 |
| **Total** | **788** | **20** | **23** |

## Data Structures

### Task Model
```clarity
{
  owner: principal,
  title: string-ascii,
  description: string-ascii,
  impact-score: uint,
  urgency: uint,
  duration: uint,
  created-at: uint,
  status: string-ascii
}
```

### Auction Model
```clarity
{
  slot-id: uint,
  start-block: uint,
  end-block: uint,
  reveal-end-block: uint,
  status: string-ascii,
  winner: optional principal,
  winning-bid: uint,
  second-price: uint
}
```

### Time Slot Model
```clarity
{
  start-time: uint,
  end-time: uint,
  duration: uint,
  task-id: optional uint,
  owner: optional principal,
  status: string-ascii,
  locked-at: uint
}
```

## Testing

All contracts pass `clarinet check` validation with:
- ✔ 3 contracts checked
- Zero syntax errors
- Clean compilation

## Use Cases

1. **Entrepreneur**: Register high-leverage business tasks and let the system automatically allocate prime focus hours
2. **Researcher**: Protect deep work time for critical research activities through competitive bidding
3. **Developer**: Schedule complex coding tasks during peak cognitive performance windows
4. **Writer**: Secure uninterrupted creative time for high-value writing projects

## Future Considerations

- Cross-contract calls for integrated workflow (currently avoided per requirements)
- Task completion verification oracle
- Reputation-weighted scoring adjustments
- Dynamic reminder frequency based on task criticality
- Integration with external calendar systems

## Security Features

- Owner-only operations with principal verification
- Sealed bid commitments prevent front-running
- Block-height based time locks prevent manipulation
- Comprehensive input validation on all public functions
- Balance checks before bid placement

## Deployment Notes

- All contracts are independent with no cross-contract dependencies
- Uses `.clar` file extension as specified
- Follows Clarity best practices for data types
- Ready for Stacks blockchain deployment
