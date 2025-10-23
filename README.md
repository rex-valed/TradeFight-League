# TradeFight League - Paper Trading Competition Smart Contract

A decentralized paper trading competition platform built on the Stacks blockchain using Clarity smart contracts. TradeFight League enables users to create and participate in virtual trading competitions with real-time performance tracking, all managed on-chain.

## Overview

TradeFight League allows traders to compete against each other in risk-free paper trading environments. Users can create custom leagues with specific parameters, execute virtual buy and sell orders, track their portfolio performance, and compete for the best returns without risking real capital.

## Features

### League Management
- Create custom trading competitions with configurable parameters
- Set league duration using block heights
- Define starting balance for all participants
- Limit maximum number of participants per league
- Track participant counts and league status
- Creator can end leagues early if needed

### Paper Trading
- Execute virtual BUY orders with automatic balance validation
- Execute virtual SELL orders with position tracking
- Real-time balance updates after each trade
- Automatic calculation of average entry prices
- Position management across multiple symbols
- Trade history tracking with timestamps

### Performance Tracking
- Individual participant cash balances
- Portfolio value calculations
- Complete trade history per user
- Position tracking by symbol
- Trade count metrics
- Block-height based timestamps for all activities

## Smart Contract Architecture

### Constants
- `CONTRACT_OWNER`: The deployer of the contract
- Error codes (ERR_NOT_AUTHORIZED, ERR_LEAGUE_NOT_FOUND, etc.)

### Data Structures

#### Leagues Map
Stores league configuration and status:
- `creator`: Principal who created the league
- `name`: League name (max 50 ASCII characters)
- `start-block`: Block height when trading begins
- `end-block`: Block height when trading ends
- `starting-balance`: Initial virtual balance for participants
- `max-participants`: Maximum number of users allowed
- `participant-count`: Current number of joined users
- `is-active`: Whether the league is still active

#### Participants Map
Tracks individual participant data:
- `balance`: Current cash balance
- `portfolio-value`: Total portfolio value
- `trades-count`: Number of trades executed
- `joined-block`: Block height when user joined

#### Positions Map
Records holdings for each symbol:
- `quantity`: Number of units held
- `avg-price`: Average entry price
- `total-invested`: Total amount invested in position

#### Trade History Map
Complete record of all trades:
- `symbol`: Trading symbol (max 10 ASCII characters)
- `trade-type`: "BUY" or "SELL"
- `quantity`: Number of units traded
- `price`: Execution price
- `block-height`: When trade was executed
- `total-value`: Total transaction value

## Public Functions

### create-league
```clarity
(create-league (name (string-ascii 50)) (start-block uint) (end-block uint) (starting-balance uint) (max-participants uint))
```
Creates a new trading league with specified parameters.

**Parameters:**
- `name`: Name of the league
- `start-block`: Block height when trading begins
- `end-block`: Block height when trading ends
- `starting-balance`: Initial virtual balance for all participants
- `max-participants`: Maximum number of users allowed

**Returns:** League ID (uint)

### join-league
```clarity
(join-league (league-id uint))
```
Allows a user to join an active league before it ends.

**Parameters:**
- `league-id`: ID of the league to join

**Returns:** Boolean success indicator

**Validations:**
- League must exist and be active
- User cannot already be a participant
- League must not be full
- League must not have ended

### execute-buy
```clarity
(execute-buy (league-id uint) (symbol (string-ascii 10)) (quantity uint) (price uint))
```
Executes a virtual buy order for a specified symbol.

**Parameters:**
- `league-id`: ID of the league
- `symbol`: Trading symbol (e.g., "BTC", "ETH")
- `quantity`: Number of units to buy
- `price`: Price per unit

**Returns:** Boolean success indicator

**Validations:**
- League must be active and within trading period
- User must be a participant
- Quantity and price must be greater than zero
- User must have sufficient balance

### execute-sell
```clarity
(execute-sell (league-id uint) (symbol (string-ascii 10)) (quantity uint) (price uint))
```
Executes a virtual sell order for a specified symbol.

**Parameters:**
- `league-id`: ID of the league
- `symbol`: Trading symbol
- `quantity`: Number of units to sell
- `price`: Price per unit

**Returns:** Boolean success indicator

**Validations:**
- League must be active and within trading period
- User must be a participant
- Quantity and price must be greater than zero
- User must have sufficient position to sell

### update-portfolio-value
```clarity
(update-portfolio-value (league-id uint) (new-value uint))
```
Updates the total portfolio value for a participant.

**Parameters:**
- `league-id`: ID of the league
- `new-value`: New total portfolio value

**Returns:** Boolean success indicator

### end-league
```clarity
(end-league (league-id uint))
```
Ends a league early (only callable by league creator).

**Parameters:**
- `league-id`: ID of the league to end

**Returns:** Boolean success indicator

## Read-Only Functions

### get-league
```clarity
(get-league (league-id uint))
```
Retrieves complete league information.

### get-participant
```clarity
(get-participant (league-id uint) (user principal))
```
Retrieves participant data for a specific user.

### get-position
```clarity
(get-position (league-id uint) (user principal) (symbol (string-ascii 10)))
```
Retrieves position details for a specific symbol.

### get-trade
```clarity
(get-trade (league-id uint) (user principal) (trade-id uint))
```
Retrieves a specific trade from history.

### get-user-trade-count
```clarity
(get-user-trade-count (league-id uint) (user principal))
```
Returns the total number of trades executed by a user.

### calculate-portfolio-value
```clarity
(calculate-portfolio-value (league-id uint) (user principal) (current-prices (list 10 {symbol: (string-ascii 10), price: uint})))
```
Calculates total portfolio value including cash and positions at current market prices.

### is-league-active
```clarity
(is-league-active (league-id uint))
```
Checks if a league is currently active and within trading period.

## Error Codes

- `ERR_NOT_AUTHORIZED (u100)`: User not authorized for action
- `ERR_LEAGUE_NOT_FOUND (u101)`: League does not exist
- `ERR_ALREADY_JOINED (u102)`: User already participant in league
- `ERR_LEAGUE_FULL (u103)`: League has reached maximum participants
- `ERR_LEAGUE_ENDED (u104)`: League has ended or not active
- `ERR_INSUFFICIENT_BALANCE (u105)`: Insufficient cash or position balance
- `ERR_INVALID_AMOUNT (u106)`: Invalid quantity or parameter value
- `ERR_LEAGUE_NOT_STARTED (u107)`: League has not started yet
- `ERR_INVALID_PRICE (u108)`: Invalid price specified

## Usage Example

### Creating a League
```clarity
(contract-call? .TradeFight-League create-league 
  "Crypto Masters 2025" 
  u1000 
  u2000 
  u100000 
  u50)
```

### Joining a League
```clarity
(contract-call? .TradeFight-League join-league u1)
```

### Executing a Buy Order
```clarity
(contract-call? .TradeFight-League execute-buy 
  u1 
  "BTC" 
  u10 
  u50000)
```

### Executing a Sell Order
```clarity
(contract-call? .TradeFight-League execute-sell 
  u1 
  "BTC" 
  u5 
  u55000)
```

## Design Considerations

### Block Height as Time
The contract uses Stacks block heights instead of timestamps for league duration. This provides deterministic timing and prevents manipulation.

### Position Tracking
The contract automatically calculates average entry prices when multiple buy orders are executed for the same symbol. This provides accurate cost basis tracking.

### Trade History
All trades are permanently recorded on-chain with unique trade IDs, enabling complete audit trails and performance analysis.

### No External Dependencies
The contract does not rely on price oracles or external data feeds. Users input prices when executing trades, making it suitable for paper trading scenarios where price discovery is part of the competition.

## Security Features

- Authorization checks on all state-changing functions
- Balance validation before executing trades
- Position validation before selling
- League status validation (active, started, not ended)
- Creator-only league termination
- Participant limit enforcement
- Duplicate join prevention

## Deployment

1. Deploy the contract to Stacks blockchain using Clarinet
2. Contract owner is automatically set to deployer
3. Users can immediately create leagues and start trading

## Testing

Use Clarinet to run comprehensive tests:
```bash
clarinet test
```

Recommended test coverage:
- League creation with various parameters
- Joining leagues (success and failure cases)
- Buy/sell order execution
- Position tracking accuracy
- Balance updates
- Authorization failures
- Edge cases (league full, ended, etc.)

## Future Enhancements

Potential improvements for future versions:
- Leaderboard calculation function
- Prize distribution mechanism
- League templates for common scenarios
- Multi-asset portfolio calculations
- Integration with price oracles for automated valuation
- League categories or tags
- Team-based competitions
- Advanced order types (limit orders, stop loss)

## License

This smart contract is provided as-is for educational and commercial use.

## Support

For issues, questions, or contributions, please refer to the project repository.