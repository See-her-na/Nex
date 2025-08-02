# Nexus

A unified cross-chain identity system for the Stacks ecosystem that enables secure identity management, reputation tracking, and social attestations across multiple blockchain networks.

## Overview

Nexus provides a comprehensive identity layer that bridges the gap between different blockchain ecosystems. Users can create a single identity on Stacks while linking addresses from Ethereum, Solana, Cosmos, Bitcoin, and Polygon networks. The system includes sophisticated reputation scoring, social graph functionality, and a decentralized attestation system.

## Key Features

### 🔗 Cross-Chain Identity Linking
- Link addresses from 5 major blockchain networks
- Cryptographic proof verification for address ownership
- Admin-verified external address confirmations

### 📊 Dynamic Reputation System
- Multi-factor reputation scoring (0-10,000 scale)
- Activity-based reputation updates
- Age bonuses and penalty mechanisms
- Transparent calculation methodology

### 🤝 Social Graph & Attestations
- Create connections with trust levels and strength ratings
- Peer-to-peer attestation system with confidence scores
- Prevention of self-attestation abuse
- Expiring attestations for time-sensitive claims

### 🛡️ Security & Governance
- Admin-controlled verification system
- Minimum reputation requirements for attestations
- Comprehensive error handling and validation

## Supported Blockchain Networks

- **Ethereum** (Chain ID: 1)
- **Solana** (Chain ID: 2) 
- **Cosmos** (Chain ID: 3)
- **Bitcoin** (Chain ID: 4)
- **Polygon** (Chain ID: 5)

## Core Functions

### Identity Management
```clarity
;; Create a new identity with DID and metadata
(create-identity "did:stacks:example" (some 0x...))

;; Update identity metadata
(update-identity-metadata 0x...)
```

### Cross-Chain Linking
```clarity
;; Link an external blockchain address
(link-external-address u1 "0x1234..." 0x...)

;; Admin verification of external addresses
(verify-external-address 'SP123... u1)
```

### Social Connections
```clarity
;; Add social connections (follow=1, trust=2, verify=3)
(add-connection 'SP456... u2 u75)
```

### Attestations
```clarity
;; Create attestations about other users
(create-attestation 'SP789... u1 "Verified developer" u90 none)
```

## Reputation Scoring

Reputation scores are calculated based on multiple factors:

- **Base Score**: 100 points (starting value)
- **Transaction Activity**: 5 points per transaction
- **Contract Deployments**: 200 points per deployment
- **Social Attestations**: 100 points per received attestation
- **Cross-Chain Verifications**: 300 points per verified external address
- **Age Bonus**: Based on account age (block height difference)
- **Penalties**: -50 points per penalty point

**Maximum Score**: 10,000 points

## Data Structures

### Identity Record
```clarity
{
    did: (string-ascii 256),
    reputation-score: uint,
    created-at: uint,
    last-updated: uint,
    is-verified: bool,
    metadata-hash: (optional (buff 32))
}
```

### Cross-Chain Address
```clarity
{
    external-address: (string-ascii 128),
    verified: bool,
    verified-at: uint,
    proof-hash: (buff 32)
}
```

### Social Connection
```clarity
{
    connection-type: uint,  // 1=follow, 2=trust, 3=verify
    strength: uint,         // 1-100
    created-at: uint
}
```

### Attestation
```clarity
{
    claim-data: (string-ascii 512),
    confidence: uint,       // 1-100
    created-at: uint,
    expires-at: (optional uint)
}
```

## Getting Started

### Prerequisites
- Stacks blockchain development environment
- Clarity smart contract deployment tools

### Deployment
1. Deploy the contract to Stacks blockchain
2. Set contract admin using `set-admin` function
3. Users can begin creating identities with `create-identity`

### Basic Usage Flow
1. **Create Identity**: User calls `create-identity` with DID and metadata
2. **Link External Addresses**: Use `link-external-address` for cross-chain linking
3. **Admin Verification**: Admin verifies external addresses using `verify-external-address`
4. **Build Social Graph**: Users create connections via `add-connection`
5. **Create Attestations**: Users with sufficient reputation can attest to others
6. **Reputation Growth**: Reputation automatically updates based on activity and attestations

## Error Codes

- `u100`: Not authorized
- `u101`: Identity already exists
- `u102`: Identity not found
- `u103`: Invalid signature
- `u104`: Insufficient reputation
- `u105`: Attestation already exists
- `u106`: Invalid chain ID
- `u107`: Self-attestation not allowed

## Read-Only Functions

Query the contract state using these functions:
- `get-identity`: Retrieve identity information
- `get-cross-chain-address`: Get linked external addresses
- `get-reputation-score`: Get current reputation score
- `get-attestation`: Retrieve specific attestations
- `is-verified-identity`: Check verification status
- `get-total-identities`: Get total registered identities

## Security Considerations

- Only contract admin can verify external addresses and identities
- Minimum reputation requirements prevent spam attestations
- Self-attestation is explicitly prevented
- All external inputs are validated
- Reputation penalties can be applied for malicious behavior

## Contributing

This is a foundational identity infrastructure for the Stacks ecosystem. Contributions should focus on:
- Enhanced security mechanisms
- Additional blockchain network support
- Improved reputation algorithms
- Integration with other Stacks protocols
