# Splitter Smart Contract — Safe ETH/ETC Splitting

A Solidity smart contract that safely splits incoming ETH (or ETC) payments among multiple recipients based on configurable percentages.

## Background

After the 2016 DAO hard fork, Ethereum split into ETH and ETC. This contract provides a trustless way to split payments between parties who may prefer different chains.

## Features

- **Auto-split on receive**: ETH sent to the contract is immediately split
- **Basis point shares**: Configure splits in basis points (10000 = 100%)
- **Emergency withdrawal**: Time-locked owner withdrawal (3 day delay)
- **Dynamic payees**: Add/remove payees (owner only)
- **Rounding handling**: Dust goes to first payee
- **Event logging**: Full audit trail of all splits

## Quick Start

```bash
# Install dependencies
npm install --save-dev hardhat @nomicfoundation/hardhat-toolbox

# Compile
npx hardhat compile

# Test
npx hardhat test

# Deploy (adjust network in hardhat.config.js)
npx hardhat run scripts/deploy.js --network goerli
```

## Usage

### Deploy

```javascript
const Splitter = await ethers.getContractFactory("Splitter");
const splitter = await Splitter.deploy(
    [
        "0xAlice...",  // 50%
        "0xBob...",    // 30%
        "0xCharlie..." // 20%
    ],
    [5000, 3000, 2000]  // basis points
);
```

### Send and Split

```javascript
// ETH is auto-split on send
await signer.sendTransaction({
    to: splitter.address,
    value: ethers.parseEther("1.0")
});
// Alice gets 0.5 ETH, Bob gets 0.3 ETH, Charlie gets 0.2 ETH
```

### Emergency Withdrawal

```javascript
await splitter.requestEmergencyWithdrawal();  // starts 3-day timer
// ... wait 3 days ...
await splitter.executeEmergencyWithdrawal();  // owner gets balance
```

## Configuration

| Parameter | Description |
|-----------|-------------|
| `emergencyWithdrawalDelay` | Time delay for emergency withdrawal (default: 3 days) |
| `shareBps` | Share in basis points (100 = 1%, 10000 = 100%) |

## Security

- Reentrancy protection via `call` instead of `transfer`
- Time-locked emergency withdrawal
- Input validation on all state-changing functions
- Basis point math prevents overflow

## License

MIT
