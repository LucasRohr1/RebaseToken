# Rebase Token - Cross-chain Yield-bearing Token

A cross-chain rebase token implementation that accrues interest over time and maintains user-specific interest rates across different blockchain networks using Chainlink CCIP.

## 🎯 Project Overview

This project implements a yield-bearing ERC20 token with the following characteristics:

- **Automatic Interest Accrual**: User balances grow automatically based on their individual interest rates
- **Decreasing Global Rate**: The global interest rate can only decrease over time, ensuring sustainable yield
- **Cross-chain Compatible**: Designed to work with Chainlink CCIP for cross-chain transfers (⚠️ In development)
- **Individual Interest Tracking**: Each user has their own interest rate locked at deposit time

## 📁 Project Structure

```
src/
├── RebaseToken.sol          # Main ERC20 token with rebase logic
├── RebaseTokenPool.sol      # CCIP pool for cross-chain transfers (WIP)
├── Vault.sol                # Vault for deposits
└── interfaces/
    └── IRebaseToken.sol     # Token interface

test/
├── RebaseToken.t.sol        # Comprehensive unit tests
└── CrossChain.t.sol         # Cross-chain integration tests (WIP)
```

## ✨ Key Features

### 1. **Rebase Mechanism**

- Users' balances increase automatically based on time elapsed
- Interest is calculated linearly: `balance * (1 + rate * time)`
- Interest is minted only when users interact with the protocol

### 2. **Role-based Access Control**

- Uses OpenZeppelin's AccessControl
- `MINT_AND_BURN_ROLE` required for minting/burning tokens
- Only owner can set interest rates and grant roles

### 3. **Security Features**

- ReentrancyGuard on critical functions
- Interest rate can only decrease (prevents manipulation)
- Comprehensive test coverage

## 🧪 Testing

The project includes extensive test coverage:

```bash
# Run all tests
forge test

# Run with detailed output
forge test -vvv

# Run specific test file
forge test --match-contract RebaseToken

# Run with gas reporting
forge test --gas-report
```

### Test Coverage

- ✅ Basic ERC20 functionality
- ✅ Interest accrual mechanisms
- ✅ Transfer between users
- ✅ Vault deposits and withdrawals
- ✅ Access control
- ⚠️ Cross-chain transfers (In Progress)

## 🚧 Work in Progress

### Cross-chain Functionality

The cross-chain implementation using Chainlink CCIP is currently **incomplete**. The following has been implemented:

✅ **Completed:**

- `RebaseTokenPool.sol` - Custom CCIP Token Pool
- Pool registration and configuration structure
- Basic lockOrBurn/releaseOrMint implementation
- Test setup with CCIPLocalSimulatorFork

⚠️ **Pending:**

- Complete pool configuration and remote chain setup
- Token Admin Registry integration
- End-to-end cross-chain transfer tests
- Interest rate synchronization across chains
- Full deployment documentation

## 🛠 Technologies Used

- **Solidity 0.8.24** - Smart contract language
- **Foundry** - Development framework
- **OpenZeppelin Contracts** - Security standards
- **Chainlink CCIP** - Cross-chain infrastructure
- **Chainlink Local** - Testing utilities

## 📦 Installation

```bash
# Clone the repository
git clone https://github.com/LucasRohr1/RebaseToken.git
cd RebaseToken

# Install dependencies
forge install

# Build contracts
forge build

# Run tests
forge test
```

## 🔑 Main Contracts

### RebaseToken.sol

The main token contract that implements:

- ERC20 standard functionality
- Linear interest accrual per user
- Custom mint/burn with interest rate parameters
- Decreasing global interest rate mechanism

### Vault.sol

Simple vault for deposits that:

- Accepts ETH deposits
- Mints RebaseTokens to depositors
- Sets user's interest rate at deposit time
- Allows withdrawals by burning tokens

### RebaseTokenPool.sol (WIP)

CCIP-compatible token pool that:

- Implements TokenPool from Chainlink
- Burns tokens on source chain
- Encodes user interest rate in cross-chain message
- Mints tokens with correct interest rate on destination

## 📝 Design Decisions

### 1. **Why separate user interest rates?**

- Prevents rate changes from affecting early depositors
- Creates fair yield distribution
- Locks in yield at deposit time

### 2. **Why can the rate only decrease?**

- Prevents admin from arbitrarily increasing rates
- Creates sustainable tokenomics
- Builds trust with users
- Incentivizes early adoption

### 3. **Why linear interest instead of compound?**

- Simpler calculations (gas efficient)
- Predictable yield
- Easier to reason about
- Lower computational cost

## 🏗️ Architecture

The protocol follows clean architecture principles:

- **Separation of Concerns**: Token logic, vault logic, and cross-chain logic are separated
- **Dependency Injection**: Contracts receive dependencies through constructors
- **Interface Segregation**: Small, focused interfaces (IRebaseToken)
- **Access Control**: Role-based permissions using OpenZeppelin's AccessControl

## ⚠️ Security Considerations

- **Not audited** - This is an educational/experimental project
- Interest rates are controlled by owner (centralization risk)
- Cross-chain functionality incomplete
- Use at your own risk in production
- Thoroughly test before deploying with real funds

## 📄 License

MIT License - See LICENSE file for details

## 👤 Author

Created by Lucas Rohr as part of Cyfrin blockchain development course.

## 🔗 Links

- GitHub: [https://github.com/LucasRohr1/RebaseToken](https://github.com/LucasRohr1/RebaseToken)
- Chainlink CCIP: [https://chain.link/cross-chain](https://chain.link/cross-chain)
- Cyfrin Updraft: [https://updraft.cyfrin.io/](https://updraft.cyfrin.io/)
