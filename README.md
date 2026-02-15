# CompeteDAO

Player community governance contract for server regulation voting and competition organization featuring stakes escrow, permission-based voting, and automated reward distribution.

## Overview

CompeteDAO is a decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using Clarity. It enables player communities to govern their gaming servers through a stake-weighted voting system while organizing competitive tournaments with automated prize distribution.

## Features

### Governance System
- **Stake-Based Voting Power**: Players stake STX tokens to gain proportional voting power
- **Permission-Based Proposal Creation**: Controlled access to proposal creation with owner and authorized user permissions
- **Time-Locked Proposals**: Proposals run for a fixed duration (approximately 10 days)
- **Automated Execution**: Proposals can be executed after voting period if approved

### Competition Management
- **Tournament Organization**: Create and manage competitive events with customizable parameters
- **Entry Fee System**: Optional entry fees that build the prize pool automatically
- **Score Tracking**: Organizers can update participant scores throughout the competition
- **Automated Rewards**: Prize distribution based on final rankings (50% first place, 30% second, 20% third)
- **Participant Limits**: Configurable maximum participant capacity

### Security Features
- **Stake Locking**: Staked tokens are time-locked to prevent manipulation
- **Single Vote Per User**: Prevents double-voting on proposals
- **Organizer-Only Controls**: Competition scoring and finalization restricted to organizers
- **Owner-Controlled Permissions**: Governance permissions managed by contract owner

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Minimum Stake**: 1,000,000 micro-STX (1 STX)
- **Proposal Duration**: 1,440 blocks (approximately 10 days)
- **Prize Distribution**: 50% / 30% / 20% for top 3 places

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed on your system
- Stacks wallet for deployment
- Node.js (optional, for testing scripts)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/CompeteDAO.git
cd CompeteDAO
```

2. Navigate to the contract directory:
```bash
cd CompeteDAO_contract
```

3. Install Clarinet (if not already installed):
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/latest/clarinet-linux-x64.tar.gz | tar xz
```

4. Verify the contract:
```bash
clarinet check
```

## Usage Examples

### Staking Tokens

Stake STX tokens to gain voting power:

```clarity
(contract-call? .CompeteDAO stake-tokens u5000000)
```
This stakes 5 STX and grants voting power proportional to your stake.

### Creating a Proposal

Only authorized users or the contract owner can create proposals:

```clarity
(contract-call? .CompeteDAO create-proposal
    "Server Rule Update"
    u"Proposal to update anti-cheat policies and ban duration rules"
    "regulation")
```

### Voting on Proposals

Any user with staked tokens can vote:

```clarity
;; Vote YES on proposal #0
(contract-call? .CompeteDAO vote-on-proposal u0 true)

;; Vote NO on proposal #1
(contract-call? .CompeteDAO vote-on-proposal u1 false)
```

### Creating a Competition

Anyone can organize a competition:

```clarity
(contract-call? .CompeteDAO create-competition
    "Weekly Arena Tournament"
    u"Compete for the highest score in arena mode"
    u500000  ;; 0.5 STX entry fee
    u1008    ;; 7 days duration
    u50)     ;; Max 50 participants
```

### Registering for a Competition

Players pay the entry fee to register:

```clarity
(contract-call? .CompeteDAO register-for-competition u0)
```

### Claiming Rewards

Winners can claim their prizes after competition finalization:

```clarity
(contract-call? .CompeteDAO claim-competition-reward u0)
```

## Contract Functions Documentation

### Public Functions

#### Staking Functions

**`stake-tokens (amount uint)`**
- Stakes STX tokens to gain voting power
- Minimum stake: 1 STX (1,000,000 micro-STX)
- Tokens are locked for the proposal duration
- Returns: `(ok true)` on success

**`unstake-tokens (amount uint)`**
- Withdraws staked tokens after lock period expires
- Can only unstake after the lock period
- Returns: `(ok true)` on success

#### Governance Functions

**`create-proposal (title string-ascii description string-utf8 proposal-type string-ascii)`**
- Creates a new governance proposal
- Requires: Governance permission or contract owner
- Requires: Active stake
- Duration: Automatically set to 1,440 blocks
- Returns: `(ok proposal-id)`

**`vote-on-proposal (proposal-id uint vote-yes bool)`**
- Votes on an active proposal
- Requires: Active stake
- Vote weight equals staked amount
- One vote per user per proposal
- Returns: `(ok true)` on success

**`execute-proposal (proposal-id uint)`**
- Executes a proposal after voting ends
- Requires: More yes votes than no votes
- Can only be executed once
- Returns: `(ok true)` on success

#### Competition Functions

**`create-competition (name string-ascii description string-utf8 entry-fee uint duration uint max-participants uint)`**
- Creates a new competition
- Anyone can create competitions
- Entry fee builds the prize pool automatically
- Returns: `(ok competition-id)`

**`register-for-competition (competition-id uint)`**
- Registers for a competition
- Pays entry fee (if applicable)
- Cannot register after competition ends
- Cannot exceed max participants
- Returns: `(ok true)` on success

**`update-participant-score (competition-id uint participant principal score uint)`**
- Updates a participant's score
- Organizer only
- Returns: `(ok true)` on success

**`update-participant-rank (competition-id uint participant principal rank uint)`**
- Sets a participant's final ranking
- Organizer only
- Required for reward distribution
- Returns: `(ok true)` on success

**`finalize-competition (competition-id uint)`**
- Finalizes competition after end block
- Organizer only
- Must be finalized before rewards can be claimed
- Returns: `(ok true)` on success

**`claim-competition-reward (competition-id uint)`**
- Allows winners to claim their prize
- Requires: Competition finalized
- Requires: Valid rank (1-3)
- One-time claim per participant
- Returns: `(ok reward-amount)`

#### Permission Functions

**`grant-governance-permission (user principal)`**
- Grants proposal creation permission to a user
- Contract owner only
- Returns: `(ok true)` on success

**`revoke-governance-permission (user principal)`**
- Removes proposal creation permission
- Contract owner only
- Returns: `(ok true)` on success

### Read-Only Functions

**`get-player-stake (player principal)`**
- Returns stake information for a player
- Returns: `{amount: uint, locked-until: uint}` or none

**`get-proposal (proposal-id uint)`**
- Returns full proposal details
- Returns: Proposal data or none

**`get-vote (proposal-id uint voter principal)`**
- Returns vote information for a specific voter
- Returns: `{vote: bool, weight: uint}` or none

**`get-competition (competition-id uint)`**
- Returns competition details
- Returns: Competition data or none

**`get-participant (competition-id uint participant principal)`**
- Returns participant information
- Returns: `{registered-at: uint, score: uint, rank: uint, reward-claimed: bool}` or none

**`has-governance-permission (user principal)`**
- Checks if user has proposal creation permission
- Returns: `true` or `false`

**`get-proposal-nonce ()`**
- Returns the current proposal counter
- Returns: `uint`

**`get-competition-nonce ()`**
- Returns the current competition counter
- Returns: `uint`

## Deployment Guide

### Using Clarinet

1. Configure your deployment settings in `Clarinet.toml`:
```toml
[project]
name = "CompeteDAO"
```

2. Test the contract:
```bash
clarinet test
```

3. Deploy to testnet:
```bash
clarinet deploy --testnet
```

4. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

### Using Stacks CLI

1. Build the contract:
```bash
stacks-cli publish --testnet contracts/CompeteDAO.clar
```

2. Verify deployment:
```bash
stacks-cli balance [contract-address]
```

### Post-Deployment Steps

1. Record the contract address
2. Grant governance permissions to trusted community members:
```clarity
(contract-call? .CompeteDAO grant-governance-permission 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

3. Test basic functionality with small stakes
4. Announce contract address to community

## Security Notes

### Smart Contract Security

- **Stake Locking**: All stakes are time-locked to prevent vote manipulation through rapid stake/unstake cycles
- **Single Vote Enforcement**: The contract prevents double-voting through the `proposal-votes` map
- **Access Controls**: Critical functions are protected by permission checks
- **No Upgradability**: This is an immutable contract; deploy with caution
- **Integer Overflow Protection**: Clarity's built-in overflow protection prevents arithmetic exploits

### Best Practices

1. **Test Thoroughly**: Test all functions on testnet before mainnet deployment
2. **Audit Recommendations**: Consider professional security audit before handling large sums
3. **Minimum Stakes**: The 1 STX minimum stake prevents spam proposals and votes
4. **Competition Verification**: Organizers should verify participant authenticity before setting rankings
5. **Transparency**: All governance actions are recorded on-chain and publicly auditable

### Known Limitations

- Rankings must be manually set by organizers (no automated scoring)
- Prize distribution is fixed at 50/30/20 for top 3 places
- No partial reward claims (claim once or lose access)
- Proposals cannot be canceled once created
- Competition parameters cannot be modified after creation

### Recommended Security Measures

1. Start with small stakes and entry fees during initial deployment
2. Grant governance permissions carefully to trusted members only
3. Monitor proposal activity for suspicious patterns
4. Implement off-chain verification for competition results
5. Maintain transparency with community about all governance actions

## Error Codes

- `u100` - Not authorized
- `u101` - Invalid proposal
- `u102` - Proposal expired
- `u103` - Already voted
- `u104` - Insufficient stake
- `u105` - No stake found
- `u106` - Proposal not ended
- `u107` - Proposal already executed
- `u108` - Invalid competition
- `u109` - Competition ended
- `u110` - Not a participant
- `u111` - Already registered
- `u112` - Reward already claimed

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Test your changes thoroughly with Clarinet
4. Submit a pull request with detailed description

## License

This project is available under standard open-source licensing terms. Review the LICENSE file for details.

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Join the community discussion forum
- Review existing documentation and code comments

## Acknowledgments

Built with Clarity for the Stacks blockchain ecosystem, enabling transparent and decentralized community governance for gaming communities.
