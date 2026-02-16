# MerchantRank

A decentralized commerce reputation oracle for the Stacks blockchain that tracks merchant transaction history, dispute resolution, and customer satisfaction with escrow-based score locking.

## Overview

MerchantRank provides a trustless reputation system for e-commerce merchants operating on the Stacks blockchain. The system enables transparent tracking of merchant performance through transaction histories, customer ratings, and dispute resolution, while offering merchants the ability to lock their reputation scores by staking STX tokens as escrow.

## Features

- **Merchant Registration**: Decentralized merchant onboarding with on-chain reputation tracking
- **Transaction Recording**: Immutable transaction history between merchants and customers
- **Customer Ratings**: 5-star rating system for completed transactions
- **Dispute Management**: Formal dispute filing and resolution process with contract owner arbitration
- **Escrow-Based Score Locking**: Merchants can stake STX to lock their reputation scores, providing additional credibility
- **Reputation Score Calculation**: Comprehensive scoring algorithm based on success rate, dispute rate, average rating, and escrow status
- **Transparent Metrics**: Public read-only functions for querying merchant performance data

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Contract Version**: 1.0.0
- **Minimum Escrow Requirement**: 1,000 STX (1,000,000,000 microSTX)

### Reputation Score Formula

The reputation score (0-100 scale) is calculated using the following weighted formula:

```
Score = (Success Rate × 0.4) + ((100 - Dispute Rate) × 0.3) + (Average Rating × 20 × 0.3) + Escrow Bonus

Where:
- Success Rate: Percentage of successfully completed transactions
- Dispute Rate: Percentage of disputed transactions
- Average Rating: 1-5 star customer rating scaled to 20-100
- Escrow Bonus: +10 points if merchant has locked escrow
```

### Data Structures

**Merchant Profile**:
- Total transactions
- Successful transactions
- Disputed transactions
- Rating statistics (sum and count)
- Escrow amount locked
- Score lock status
- Registration block height

**Transaction Record**:
- Merchant and customer principals
- Transaction amount
- Timestamp (block height)
- Completion status
- Dispute flag
- Optional customer rating

**Dispute Record**:
- Associated transaction ID
- Merchant and customer principals
- Dispute reason (up to 256 ASCII characters)
- Filing timestamp
- Resolution status and details
- Arbitration outcome

## Installation

### Prerequisites

- Node.js (v14 or higher)
- Clarinet CLI tool for Clarity smart contract development
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd MerchantRank
```

2. Navigate to the contract directory:
```bash
cd MerchantRank_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

## Usage Examples

### For Merchants

**1. Register as a Merchant**
```clarity
(contract-call? .MerchantRank register-merchant)
```

**2. Lock Reputation Score with Escrow**
```clarity
;; Lock score by depositing 1,000 STX
(contract-call? .MerchantRank lock-score-with-escrow u1000000000)
```

**3. Unlock Score and Withdraw Escrow**
```clarity
(contract-call? .MerchantRank unlock-score-and-withdraw)
```

### For Customers

**1. Create a Transaction**
```clarity
;; Create transaction with merchant for 100 STX
(contract-call? .MerchantRank create-transaction 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u100000000)
```

**2. Complete a Transaction**
```clarity
;; Complete transaction with ID 1
(contract-call? .MerchantRank complete-transaction u1)
```

**3. Rate a Transaction**
```clarity
;; Rate transaction with ID 1 as 5 stars
(contract-call? .MerchantRank rate-transaction u1 u5)
```

**4. File a Dispute**
```clarity
;; File dispute for transaction ID 1
(contract-call? .MerchantRank file-dispute u1 "Product not as described")
```

### For Contract Owner (Arbitrator)

**Resolve a Dispute**
```clarity
;; Resolve dispute ID 1 in favor of merchant
(contract-call? .MerchantRank resolve-dispute u1 true "Evidence supports merchant claim")

;; Resolve dispute ID 2 in favor of customer
(contract-call? .MerchantRank resolve-dispute u2 false "Customer refund warranted")
```

### Read-Only Queries

**Query Merchant Data**
```clarity
;; Get full merchant profile
(contract-call? .MerchantRank get-merchant-data 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get merchant reputation score (0-100)
(contract-call? .MerchantRank get-merchant-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get merchant average rating (scaled by 100)
(contract-call? .MerchantRank get-merchant-average-rating 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get merchant success rate (percentage)
(contract-call? .MerchantRank get-merchant-success-rate 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get merchant dispute rate (percentage)
(contract-call? .MerchantRank get-merchant-dispute-rate 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get escrow balance
(contract-call? .MerchantRank get-escrow-balance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

**Query Transaction Data**
```clarity
;; Get transaction details
(contract-call? .MerchantRank get-transaction u1)

;; Check if customer has specific transaction
(contract-call? .MerchantRank has-customer-transaction 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1)
```

**Query Dispute Data**
```clarity
;; Get dispute details
(contract-call? .MerchantRank get-dispute u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-merchant`
Registers a new merchant in the reputation system.
- **Caller**: Any principal (becomes the merchant)
- **Parameters**: None
- **Returns**: `(ok bool)` on success
- **Errors**: `err-already-exists` if merchant already registered

#### `create-transaction`
Records a new transaction between customer and merchant.
- **Caller**: Customer
- **Parameters**:
  - `merchant` (principal): Merchant's address
  - `amount` (uint): Transaction amount in microSTX
- **Returns**: `(ok uint)` transaction ID
- **Errors**: `err-not-found`, `err-invalid-amount`

#### `complete-transaction`
Marks a transaction as successfully completed.
- **Caller**: Customer who initiated the transaction
- **Parameters**:
  - `transaction-id` (uint): ID of transaction to complete
- **Returns**: `(ok bool)` on success
- **Errors**: `err-transaction-not-found`, `err-unauthorized`, `err-already-exists`

#### `rate-transaction`
Adds a customer rating to a completed transaction.
- **Caller**: Customer who completed the transaction
- **Parameters**:
  - `transaction-id` (uint): ID of completed transaction
  - `rating` (uint): Rating from 1 to 5 stars
- **Returns**: `(ok bool)` on success
- **Errors**: `err-transaction-not-found`, `err-unauthorized`, `err-invalid-rating`, `err-already-exists`

#### `file-dispute`
Files a dispute for an incomplete transaction.
- **Caller**: Customer who initiated the transaction
- **Parameters**:
  - `transaction-id` (uint): ID of disputed transaction
  - `reason` (string-ascii 256): Dispute reason
- **Returns**: `(ok uint)` dispute ID
- **Errors**: `err-transaction-not-found`, `err-unauthorized`, `err-already-exists`

#### `resolve-dispute`
Resolves a filed dispute (contract owner only).
- **Caller**: Contract owner
- **Parameters**:
  - `dispute-id` (uint): ID of dispute to resolve
  - `merchant-favored` (bool): Whether resolution favors merchant
  - `resolution` (string-ascii 256): Resolution explanation
- **Returns**: `(ok bool)` on success
- **Errors**: `err-owner-only`, `err-dispute-not-found`, `err-dispute-already-resolved`

#### `lock-score-with-escrow`
Locks reputation score by depositing STX as escrow.
- **Caller**: Registered merchant
- **Parameters**:
  - `amount` (uint): Amount to deposit (minimum 1,000 STX)
- **Returns**: `(ok bool)` on success
- **Errors**: `err-not-found`, `err-insufficient-escrow`, `err-already-exists`

#### `unlock-score-and-withdraw`
Unlocks reputation score and withdraws escrowed STX.
- **Caller**: Merchant with locked score
- **Parameters**: None
- **Returns**: `(ok uint)` amount withdrawn
- **Errors**: `err-not-found`, `err-insufficient-escrow`

### Read-Only Functions

#### `get-merchant-data`
Retrieves complete merchant profile data.
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok {...})` merchant data tuple

#### `get-merchant-score`
Calculates and returns merchant reputation score (0-100).
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok uint)` reputation score

#### `get-merchant-average-rating`
Returns merchant average customer rating (scaled by 100).
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok uint)` average rating

#### `get-merchant-success-rate`
Returns merchant transaction success rate percentage.
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok uint)` success rate (0-100)

#### `get-merchant-dispute-rate`
Returns merchant dispute rate percentage.
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok uint)` dispute rate (0-100)

#### `get-transaction`
Retrieves transaction details by ID.
- **Parameters**: `transaction-id` (uint)
- **Returns**: `(ok {...})` transaction data tuple

#### `get-dispute`
Retrieves dispute details by ID.
- **Parameters**: `dispute-id` (uint)
- **Returns**: `(ok {...})` dispute data tuple

#### `get-escrow-balance`
Returns merchant's total escrow balance.
- **Parameters**: `merchant` (principal)
- **Returns**: `(ok uint)` escrow amount in microSTX

#### `has-customer-transaction`
Checks if customer is associated with transaction.
- **Parameters**:
  - `customer` (principal)
  - `transaction-id` (uint)
- **Returns**: `(ok bool)`

## Deployment Guide

### Local Testing with Clarinet

1. **Start Clarinet console**:
```bash
clarinet console
```

2. **Deploy contract in console**:
```clarity
(contract-call? .MerchantRank register-merchant)
```

3. **Run unit tests**:
```bash
clarinet test
```

### Testnet Deployment

1. **Configure Clarinet.toml** with testnet settings
2. **Deploy to testnet**:
```bash
clarinet deploy --testnet
```

3. **Verify deployment**:
```bash
clarinet deployments apply -p <deployment-plan>
```

### Mainnet Deployment

1. **Audit contract thoroughly** - Consider professional security audit
2. **Test extensively on testnet** with real-world scenarios
3. **Configure mainnet deployment** in Clarinet.toml
4. **Deploy to mainnet**:
```bash
clarinet deploy --mainnet
```

5. **Monitor contract** - Set up monitoring for contract calls and errors

## Security Considerations

### Access Controls
- Only contract owner can resolve disputes, ensuring centralized arbitration
- Customers can only interact with their own transactions
- Merchants control their own escrow deposits and withdrawals

### Important Limitations

1. **Centralized Arbitration**: The contract owner has sole authority to resolve disputes. This introduces a trust assumption and potential single point of failure.

2. **Score Manipulation**: While escrow provides some security, the score can still be influenced by:
   - Creating fake transactions with collaborators
   - Selective transaction recording
   - Sybil attacks using multiple customer addresses

3. **No Automatic Refunds**: Dispute resolution requires manual intervention; there is no automatic refund mechanism.

4. **Escrow Withdrawal**: Merchants can withdraw escrow at any time, potentially unlocking scores right before engaging in fraudulent behavior.

5. **No Time Locks**: Transactions and disputes have no expiration times, which could lead to stale data or abandoned transactions.

6. **STX Lock-up**: Escrowed STX is held by the contract and could be at risk if contract vulnerabilities are discovered.

### Best Practices

- **For Customers**:
  - Always verify merchant reputation scores before transactions
  - Complete transactions promptly and rate merchants accurately
  - File disputes immediately if issues arise

- **For Merchants**:
  - Maintain high service quality to build reputation
  - Consider locking escrow to boost credibility
  - Respond professionally to disputes

- **For Contract Owner/Arbitrator**:
  - Investigate disputes thoroughly before resolution
  - Document resolution reasoning
  - Act impartially to maintain system trust

### Recommended Improvements for Production

1. Implement multi-signature or DAO-based dispute resolution
2. Add time locks for transactions and dispute windows
3. Implement slashing conditions for escrowed funds
4. Add reputation decay over time for inactive merchants
5. Implement withdrawal delays after score unlocking
6. Add transaction verification mechanisms
7. Consider integration with decentralized identity systems

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | err-owner-only | Action restricted to contract owner |
| 101 | err-not-found | Merchant or record not found |
| 102 | err-already-exists | Record already exists |
| 103 | err-unauthorized | Caller not authorized for action |
| 104 | err-invalid-amount | Invalid transaction amount |
| 105 | err-insufficient-escrow | Escrow amount below minimum |
| 106 | err-dispute-not-found | Dispute record not found |
| 107 | err-dispute-already-resolved | Dispute already resolved |
| 108 | err-invalid-rating | Rating must be 1-5 stars |
| 109 | err-transaction-not-found | Transaction record not found |
| 110 | err-score-locked | Score is currently locked |

## License

This project is provided as-is for educational and development purposes. Please conduct thorough security audits before production deployment.

## Contributing

Contributions are welcome. Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## Support

For questions, issues, or feature requests, please open an issue in the repository.

---

**Disclaimer**: This smart contract handles financial transactions and reputation data. Use at your own risk. Always conduct thorough testing and security audits before deploying to mainnet.
