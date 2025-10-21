
## Overview

SwapX is a decentralized tokenized asset swap platform built on the Stacks blockchain using Clarity smart contracts. The platform enables direct peer-to-peer exchange of tokenized assets without intermediaries, providing a secure and transparent way to trade digital assets.

## Features

- **Direct Asset Swaps**: Exchange tokenized assets directly between users
- **Escrow System**: Secure holding of assets during swap negotiations
- **Swap Proposals**: Users can create and respond to swap proposals
- **Asset Management**: Track and manage tokenized assets within the platform
- **Fee System**: Configurable platform fees for swap transactions
- **Owner Controls**: Administrative functions for platform management

## Architecture

The SwapX platform consists of a single smart contract that handles:

1. **Asset Registration**: Users can register their tokenized assets
2. **Swap Proposals**: Create proposals to exchange assets with other users
3. **Escrow Management**: Secure holding of assets during active swaps
4. **Swap Execution**: Automated transfer of assets upon agreement
5. **Fee Collection**: Platform fee management and collection

## Smart Contract Functions

### Public Functions

- `register-asset`: Register a new tokenized asset on the platform
- `create-swap-proposal`: Create a new swap proposal
- `accept-swap-proposal`: Accept an existing swap proposal
- `cancel-swap-proposal`: Cancel your own swap proposal
- `withdraw-asset`: Withdraw assets from the platform
- `execute-swap`: Execute a completed swap agreement

### Read-Only Functions

- `get-asset-info`: Get information about a registered asset
- `get-swap-proposal`: Get details of a swap proposal
- `get-user-assets`: Get all assets owned by a user
- `get-platform-fees`: Get current platform fee information
- `get-escrow-balance`: Get escrow balance for a user

### Administrative Functions

- `set-platform-fee`: Update platform fee percentage
- `collect-fees`: Collect accumulated platform fees
- `update-admin`: Transfer admin privileges

## Data Structures

### Assets
- Asset ID (unique identifier)
- Owner address
- Asset type and metadata
- Quantity/amount
- Status (active, escrowed, etc.)

### Swap Proposals
- Proposal ID
- Proposer address
- Requested asset details
- Offered asset details
- Status (pending, accepted, completed, cancelled)
- Expiration timestamp

## Usage

### For Developers

1. **Deploy Contract**: Deploy the swap-contract.clar to Stacks blockchain
2. **Initialize**: Set up initial platform parameters
3. **Integration**: Integrate with your application using contract calls

### For Users

1. **Register Assets**: Register your tokenized assets on the platform
2. **Create Proposals**: Create swap proposals specifying what you want to trade
3. **Browse & Accept**: Browse available proposals and accept those of interest
4. **Execute Swaps**: Complete the swap process and receive your new assets

## Security Features

- **Ownership Verification**: All asset operations require proper ownership proof
- **Escrow Protection**: Assets are held securely during swap negotiations
- **Expiration Handling**: Swap proposals automatically expire to prevent stale offers
- **Admin Controls**: Administrative functions are protected by ownership checks
- **Error Handling**: Comprehensive error codes and validation

## Getting Started

### Prerequisites

- Clarinet CLI tool installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the project
git clone <repository-url>
cd SwapX

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Check all contracts
clarinet check

# Run specific tests
clarinet test tests/<test-file>
```

## Configuration

The platform includes configurable parameters:

- **Platform Fee**: Percentage fee charged on successful swaps
- **Proposal Expiration**: Default expiration time for swap proposals
- **Minimum Asset Value**: Minimum value required for asset registration
- **Maximum Proposals**: Maximum number of active proposals per user

## Error Codes

- `err-owner-only` (u100): Function restricted to contract owner
- `err-not-authorized` (u101): User not authorized for this operation
- `err-invalid-asset` (u102): Asset does not exist or is invalid
- `err-insufficient-balance` (u103): Insufficient asset balance
- `err-proposal-not-found` (u104): Swap proposal does not exist
- `err-proposal-expired` (u105): Swap proposal has expired
- `err-already-accepted` (u106): Proposal already accepted by someone
- `err-invalid-swap` (u107): Invalid swap parameters

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions:
- Create an issue in the GitHub repository
- Join our Discord community
- Check the documentation wiki

## Roadmap

- [ ] Multi-asset swap support
- [ ] Advanced fee structures
- [ ] Governance token integration
- [ ] Cross-chain asset support
- [ ] Mobile app integration