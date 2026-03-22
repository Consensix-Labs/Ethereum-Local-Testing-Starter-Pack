# Ethereum Local Testing Starter Pack

This repository provides a simple, ready-to-use setup for testing Ethereum applications locally using Docker Compose services running the Hardhat development environment.

## Setup

The setup consists of the following Docker Compose services:

- **hardhat-node-1**
- **hardhat-node-2** \
  Hardhat nodes that run a local Ethereum network.
- **hardhat** \
  A container with Hardhat and ethers.js installed, used for interacting with the local Ethereum network, such as creating accounts, checking balances, etc.

Certain ports on the nodes are mapped to host ports to allow for external access:

- **hardhat-node-1**
  - Guest TCP port 8545 -> TCP port **41545** (JSON-RPC API)
- **hardhat-node-2**
  - Guest TCP port 8545 -> TCP port **42545** (JSON-RPC API)

## Ethereum Accounts

There are two preconfigured Ethereum test accounts, each pre-funded with 10,000 ETH:

- Account 1
  - Address: `0xa325de10A7B47d285118bfbc036963Dc312e21B8`
  - Private key: `0xe2bffb8116e99d6fdf82f8c64a99826d51a5987b17fccf4093c6a514dbf90578`
  - Seed: `lemon battle volume suspect assume orchard switch three fork fall weird service`
- Account 2
  - Address: `0xb51e180E7507dB2b644fC095ed5BFfF2E35c7eDe`
  - Private key: `0xd49959e8f06d0c6470625b12fdf7702792bd54f28411a74804ae1e16f5552be4`
  - Seed: `carry clock dish town happy primary become drink gentle picnic dizzy sad`

These are **test-only keys** with no real value. They are publicly known and must never be used on mainnet or with real funds.

## Using the eth.sh Script

The provided `eth.sh` script is a simple command-line interface to manage the Ethereum local testing environment and interact with the Hardhat nodes.

For usage instructions, run the script with the `--help` option:

```
./eth.sh --help
```

### Managing the Environment

To start the Ethereum local testing environment, run:

```
./eth.sh start
```

This will build the Docker images and start the Hardhat nodes. Both nodes are immediately available via their JSON-RPC endpoints on the host ports listed above.

You can use the standard Docker Compose commands to work with the containers, for example `docker compose ps` should display the status of the running containers.

To stop the environment, run:

```
./eth.sh stop
```

### Working with Ethereum Accounts

To create a new funded account:

```
./eth.sh create-account 100
```

This generates a new private key, derives the Ethereum address, and funds it with the specified amount of ETH (default: 100) using Hardhat's `hardhat_setBalance` RPC method. The output shows the address, private key, and balance.

You can create as many additional accounts as needed. Each call generates a fresh key pair and funds it on the local network.

To show a QR code for a wallet recovery phrase:

```
./eth.sh show-qr-code lemon battle volume suspect assume orchard switch three fork fall weird service
```