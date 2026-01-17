# CrisisDAO

Emergency response governance contract enabling rapid decision-making during crises through time-weighted voting and expedited execution for disaster coordination.

## Overview

CrisisDAO is a Clarity smart contract designed for the Stacks blockchain that provides a decentralized governance framework specifically optimized for emergency response scenarios. The contract enables communities to coordinate disaster relief efforts through a stake-based voting system with time-weighted voting power and crisis-adaptive governance parameters.

## Features

### Time-Weighted Voting
- Voting power increases based on how long tokens have been staked
- Base weight starts at 1x (100%) and increases by 10% per 30-day period
- Maximum voting power capped at 3x (300%) to prevent excessive concentration
- Rewards long-term committed stakeholders with greater influence

### Crisis-Adaptive Governance
- Four crisis levels: Low, Medium, High, and Critical
- Voting duration automatically adjusts based on crisis severity:
  - Low: ~24 hours (144 blocks)
  - Medium: ~12 hours (72 blocks)
  - High: ~6 hours (36 blocks)
  - Critical: ~1 hour (6 blocks)
- Reduced quorum requirements during active crises (10% vs 20% normally)

### Emergency Responder System
- Designated emergency responders can declare and end crises
- Responder stakes are locked during active crises to ensure commitment
- Owner-controlled responder management for trusted personnel

### Stake-Based Membership
- Members stake STX tokens to participate in governance
- Minimum stake of 1 STX required to create proposals
- Full unstaking removes membership; partial unstaking preserves membership

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Minimum Proposal Stake | 1,000,000 microSTX (1 STX) |
| Approval Threshold | 51% |
| Normal Quorum | 20% |
| Crisis Quorum | 10% |
| Max Time Weight Multiplier | 3x |
| Blocks Per Weight Unit | 4,320 (~30 days) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist |
| u102 | ERR-PROPOSAL-EXPIRED | Proposal has expired |
| u103 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active state |
| u104 | ERR-ALREADY-VOTED | Caller has already voted on this proposal |
| u105 | ERR-VOTING-ENDED | Voting period has concluded |
| u106 | ERR-VOTING-NOT-ENDED | Voting period is still active |
| u107 | ERR-NOT-PASSED | Proposal did not meet approval requirements |
| u108 | ERR-ALREADY-EXECUTED | Proposal has already been executed |
| u109 | ERR-INVALID-CRISIS-LEVEL | Crisis level must be between 1 and 4 |
| u110 | ERR-INSUFFICIENT-STAKE | Stake amount below required minimum |
| u111 | ERR-ZERO-AMOUNT | Amount must be greater than zero |
| u112 | ERR-UNSTAKE-LOCKED | Cannot unstake while crisis is active (responders only) |
| u113 | ERR-CRISIS-NOT-ACTIVE | No active crisis to end |
| u114 | ERR-CRISIS-ACTIVE | Cannot declare crisis while one is active |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/CrisisDAO.git
cd CrisisDAO
```

2. Install dependencies:
```bash
cd CrisisDAO_contract
npm install
```

3. Run tests:
```bash
clarinet test
```

4. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Staking Tokens

Stake STX to become a DAO member and gain voting rights:

```clarity
;; Stake 10 STX (10,000,000 microSTX)
(contract-call? .CrisisDAO stake u10000000)
```

### Creating a Proposal

Create a proposal for the community to vote on:

```clarity
;; Create a high-priority proposal for resource allocation
(contract-call? .CrisisDAO create-proposal
    "Emergency Supply Distribution"
    "Allocate emergency supplies to affected areas in Zone A. Requires coordination with local authorities."
    u3  ;; CRISIS-LEVEL-HIGH
    "resource-allocation"
)
```

### Voting on a Proposal

Cast your vote on an active proposal:

```clarity
;; Vote in favor of proposal #1
(contract-call? .CrisisDAO vote u1 true)

;; Vote against proposal #1
(contract-call? .CrisisDAO vote u1 false)
```

### Executing a Passed Proposal

After voting ends, execute a successful proposal:

```clarity
;; Execute proposal #1
(contract-call? .CrisisDAO execute-proposal u1)
```

### Managing Crisis State

Declare or end a crisis (owner/responders only):

```clarity
;; Declare a critical-level crisis
(contract-call? .CrisisDAO declare-crisis u4)

;; End the active crisis
(contract-call? .CrisisDAO end-crisis)
```

## Contract Functions

### Public Functions

#### `stake (amount uint)`
Stake STX tokens to become a DAO member. Staking grants voting rights with time-weighted power.
- **Parameters:** `amount` - Amount of microSTX to stake
- **Returns:** `(response bool uint)`

#### `unstake (amount uint)`
Withdraw staked STX tokens. Emergency responders cannot unstake during active crises.
- **Parameters:** `amount` - Amount of microSTX to unstake
- **Returns:** `(response bool uint)`

#### `create-proposal (title, description, crisis-level, action-type)`
Create a new governance proposal. Requires minimum stake of 1 STX.
- **Parameters:**
  - `title` - Proposal title (max 100 ASCII characters)
  - `description` - Proposal details (max 500 ASCII characters)
  - `crisis-level` - Urgency level (1-4)
  - `action-type` - Type of action (max 50 ASCII characters)
- **Returns:** `(response uint uint)` - Returns proposal ID on success

#### `vote (proposal-id uint) (support bool)`
Cast a vote on an active proposal. Vote weight is determined by time-weighted stake.
- **Parameters:**
  - `proposal-id` - ID of the proposal
  - `support` - `true` for yes, `false` for no
- **Returns:** `(response bool uint)`

#### `execute-proposal (proposal-id uint)`
Execute a proposal that has passed voting. Can only be called after voting ends.
- **Parameters:** `proposal-id` - ID of the proposal to execute
- **Returns:** `(response bool uint)`

#### `declare-crisis (level uint)`
Declare an active crisis state. Only callable by contract owner or emergency responders.
- **Parameters:** `level` - Crisis level (1=Low, 2=Medium, 3=High, 4=Critical)
- **Returns:** `(response bool uint)`

#### `end-crisis`
End the active crisis state. Only callable by contract owner or emergency responders.
- **Returns:** `(response bool uint)`

#### `add-emergency-responder (responder principal)`
Add a trusted emergency responder. Only callable by contract owner.
- **Parameters:** `responder` - Principal address of the responder
- **Returns:** `(response bool uint)`

#### `remove-emergency-responder (responder principal)`
Remove an emergency responder. Only callable by contract owner.
- **Parameters:** `responder` - Principal address of the responder
- **Returns:** `(response bool uint)`

### Read-Only Functions

#### `get-proposal (proposal-id uint)`
Retrieve proposal details by ID.

#### `get-member (member principal)`
Get member stake information including staked amount, start block, and responder status.

#### `get-voting-power (member principal)`
Calculate the current time-weighted voting power for a member.

#### `get-vote (proposal-id uint) (voter principal)`
Get the vote record for a specific voter on a proposal.

#### `get-crisis-level`
Get the current active crisis level (0 if no active crisis).

#### `get-crisis-start`
Get the block height when the current crisis was declared.

#### `get-total-staked`
Get the total amount of STX staked in the contract.

#### `get-proposal-count`
Get the total number of proposals created.

#### `is-emergency-responder (address principal)`
Check if an address is registered as an emergency responder.

#### `is-voting-active (proposal-id uint)`
Check if voting is currently active for a proposal.

#### `get-time-until-voting-ends (proposal-id uint)`
Get the number of blocks remaining until voting ends.

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd CrisisDAO_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Devnet.toml` or create a `Testnet.toml` file.

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Create a mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

2. Review the deployment plan carefully before executing.

3. Apply the deployment:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

## Project Structure

```
CrisisDAO/
├── CrisisDAO_contract/
│   ├── contracts/
│   │   └── CrisisDAO.clar       # Main smart contract
│   ├── tests/                    # Test files
│   ├── settings/                 # Network configurations
│   ├── Clarinet.toml            # Clarinet project configuration
│   ├── package.json             # Node.js dependencies
│   ├── tsconfig.json            # TypeScript configuration
│   └── vitest.config.js         # Test framework configuration
├── README.md                     # This file
└── .gitignore                   # Git ignore rules
```

## Security Considerations

### Access Control
- Contract owner has exclusive rights to manage emergency responders
- Only the owner and registered responders can declare/end crises
- Proposal creation requires a minimum stake to prevent spam

### Economic Security
- Time-weighted voting rewards long-term stakeholders
- Stake locking during crises prevents responder abandonment
- Quorum requirements ensure sufficient participation

### Governance Safeguards
- 51% approval threshold prevents narrow-margin decisions
- Crisis-level voting durations balance speed with deliberation
- Proposals cannot be executed until voting concludes

### Recommendations
- Conduct a professional security audit before mainnet deployment
- Test thoroughly on testnet with realistic scenarios
- Consider implementing a timelock for sensitive operations
- Monitor for governance attacks (flash loan voting, etc.)
- Establish off-chain communication channels for coordination

## Testing

Run the test suite using Vitest:

```bash
cd CrisisDAO_contract
npm test
```

Run tests with Clarinet:

```bash
clarinet test
```

## License

This project is open source. Please review the license file for details.

## Contributing

Contributions are welcome. Please submit pull requests with clear descriptions of changes and ensure all tests pass before submitting.

## Support

For questions, issues, or feature requests, please open an issue in the GitHub repository.
