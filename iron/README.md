# IronLoan 

A decentralized micro-lending protocol built on Stacks that enables peer-to-peer loans secured by Bitcoin collateral.

## Overview

IronLoan creates a trustless lending marketplace where:
- **Lenders** deposit STX into lending pools to earn interest
- **Borrowers** request loans by providing collateral (minimum 150% collateralization ratio)
- **Automated liquidations** protect lenders when collateral falls below 120%
- All transactions are secured by Bitcoin through Stacks

## Features

 **Overcollateralized Loans** - Minimum 150% collateral requirement  
 **Dynamic Interest Rates** - Block-based interest calculation  
 **Lending Pools** - Lenders can deposit and earn passive income  
 **Automated Liquidations** - Protection against undercollateralized positions  
 **Transparent** - All loan terms visible on-chain  
 **Non-custodial** - Users maintain control of their assets

## Technical Specifications

- **Minimum Collateral Ratio**: 150%
- **Liquidation Threshold**: 120%
- **Interest Rate**: 0.01% per block (~10 basis points)
- **Smart Contract Language**: Clarity
- **Blockchain**: Stacks (Bitcoin L2)

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Stacks CLI](https://docs.stacks.co/docs/command-line-interface) (optional)
- Node.js v16+ (for testing)

### Installation

```bash
# Clone the repository
git clone https://github.com/chukwuebuka106/IronLoan.git
cd ironloan

# Install Clarinet (if not already installed)
curl --proto '=https' --tlsv1.2 -sSf https://installer.clarinet.dev | sh

# Check Clarinet installation
clarinet --version
```

### Project Structure

```
ironloan/
├── contracts/
│   └── ironloan.clar          # Core lending contract
├── tests/
│   └── ironloan_test.ts       # Contract tests
├── settings/
│   └── Devnet.toml           # Network configuration
├── Clarinet.toml             # Project configuration
└── README.md
```

## Usage

### For Lenders

**1. Deposit STX to Lending Pool**
```clarity
(contract-call? .ironloan deposit-to-pool u1000000) ;; Deposit 1 STX
```

**2. View Your Pool Stats**
```clarity
(contract-call? .ironloan get-lender-pool tx-sender)
```

**3. Withdraw Earnings**
```clarity
(contract-call? .ironloan withdraw-from-pool u500000) ;; Withdraw 0.5 STX
```

### For Borrowers

**1. Request a Loan**
```clarity
(contract-call? .ironloan request-loan 
  u1500000      ;; Collateral: 1.5 STX
  u1000000      ;; Loan amount: 1 STX
  u144          ;; Duration: 144 blocks (~24 hours)
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7) ;; Lender address
```

**2. Check Your Loans**
```clarity
(contract-call? .ironloan get-user-loans tx-sender)
```

**3. Repay Loan**
```clarity
(contract-call? .ironloan repay-loan u1) ;; Loan ID
```

### Liquidations

Anyone can liquidate an undercollateralized loan:

```clarity
(contract-call? .ironloan liquidate-loan u1) ;; Loan ID
```

## Development

### Running Tests

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/ironloan_test.ts

# Check contract syntax
clarinet check
```

### Local Development

```bash
# Start local environment
clarinet console

# Deploy contract
(contract-call? .ironloan get-protocol-stats)
```

### Contract Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (use with caution)
clarinet deploy --mainnet
```

## Smart Contract Functions

### Read-Only Functions

- `get-loan(loan-id)` - Get loan details
- `get-user-loans(user)` - Get all loans for a user
- `get-lender-pool(lender)` - Get lender pool information
- `calculate-interest(loan-amount, blocks-elapsed)` - Calculate interest
- `calculate-total-repayment(loan-id)` - Get total repayment amount
- `is-undercollateralized(loan-id)` - Check if loan can be liquidated
- `get-protocol-stats()` - Get global protocol statistics

### Public Functions

- `deposit-to-pool(amount)` - Deposit STX to lending pool
- `request-loan(collateral, loan-amount, duration, lender)` - Request a new loan
- `repay-loan(loan-id)` - Repay loan with interest
- `liquidate-loan(loan-id)` - Liquidate undercollateralized loan
- `withdraw-from-pool(amount)` - Withdraw from lending pool

## Security Considerations

 **Important**: This is an educational/demo contract. Before mainnet deployment:

1. Complete professional security audit
2. Implement comprehensive testing suite
3. Add emergency pause mechanism
4. Implement price oracle integration
5. Add governance for parameter updates
6. Consider flash loan protection
7. Implement rate limiting

## Roadmap

- [ ] Multi-asset collateral support
- [ ] Dynamic interest rates based on utilization
- [ ] Governance token for protocol decisions
- [ ] Flash loan functionality
- [ ] Credit scoring system
- [ ] Mobile app interface
- [ ] Integration with Bitcoin Ordinals