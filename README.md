
## Overview

FitClub is a decentralized gym membership management system built on the Stacks blockchain using Clarity smart contracts. Members purchase FitTokens to access gym facilities, creating a flexible, token-based membership model that eliminates traditional monthly subscriptions.

## 🎯 Core Features

### Token-Based Access
- **FitTokens**: ERC-20-like tokens representing gym access credits
- **Flexible Pricing**: Different token costs for various services and time periods
- **No Monthly Fees**: Pay-as-you-go model using tokens

### Membership Management
- **Registration**: New members can register and receive initial token allocation
- **Access Control**: Token-gated entry to gym facilities
- **Service Tiers**: Different services require different token amounts
- **Admin Controls**: Gym operators can manage pricing and member access

## 🏗️ Smart Contract Architecture

### 1. `fit-token.clar`
The core token contract that manages:
- Token minting and burning
- Balance tracking and transfers
- Admin token distribution
- Token purchase mechanisms

### 2. `gym-membership.clar` 
The membership management contract that handles:
- Member registration and profiles
- Access validation and token deduction
- Service pricing and availability
- Membership statistics and reporting

## 💡 How It Works

1. **Registration**: Users register as gym members and can purchase FitTokens
2. **Token Purchase**: Members buy tokens at current market rates
3. **Service Access**: Different gym services cost different amounts of tokens:
   - Basic gym access: 10 tokens per visit
   - Personal training: 50 tokens per session
   - Group classes: 25 tokens per class
   - Premium equipment: 15 tokens per hour
4. **Flexible Usage**: Members use tokens as needed without monthly commitments

## 🔧 Technical Specifications

### Token Economics
- **Initial Supply**: 1,000,000 FitTokens
- **Decimals**: 6 (micro-tokens)
- **Admin Minting**: Controlled by contract deployer
- **Member Purchases**: STX to FitToken conversion

### Access Control
- **Role-based permissions**: Admin, Member, Guest
- **Time-based validation**: Tokens can have expiration
- **Usage tracking**: Complete audit trail of all transactions

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
# Clone and setup
git clone <repository-url>
cd FitClub
clarinet check

# Run tests
clarinet test

# Deploy locally
clarinet console
```

### Usage Examples

#### Registering a New Member
```clarity
(contract-call? .gym-membership register-member "John Doe" "john@email.com")
```

#### Purchasing Tokens
```clarity
(contract-call? .fit-token purchase-tokens u1000)
```

#### Using Gym Services
```clarity
(contract-call? .gym-membership use-service "basic-access" u10)
```

## 📊 Contract Functions

### FitToken Contract
- `mint-tokens(amount, recipient)` - Admin token minting
- `transfer(amount, sender, recipient)` - Token transfers
- `get-balance(user)` - Check token balance
- `purchase-tokens(amount)` - Buy tokens with STX

### Gym Membership Contract
- `register-member(name, email)` - Register new member
- `use-service(service-type, token-cost)` - Access gym services
- `get-member-info(user)` - Retrieve member details
- `update-service-pricing(service, cost)` - Admin price updates

## 🔒 Security Features

- **Access Control**: Multi-level permission system
- **Input Validation**: Comprehensive parameter checking
- **Overflow Protection**: Safe arithmetic operations
- **Admin Controls**: Secure administrative functions

## 🧪 Testing

Run the test suite to verify contract functionality:
```bash
clarinet test
```

Test scenarios include:
- Token minting and transfers
- Member registration and validation
- Service access and payment
- Admin functionality and permissions

## 🚀 Deployment

### Testnet Deployment
```bash
clarinet publish --testnet
```

### Mainnet Deployment
```bash
clarinet publish --mainnet
```

## 📝 License

This project is licensed under the MIT License.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📞 Support

For questions or support, please open an issue in the GitHub repository.

---

**Built with ❤️ using Clarity and the Stacks blockchain**