# UUPS Proxy

Minimal ERC-1967 proxy with UUPS (Universal Upgradeable Proxy Standard) upgrade pattern. The industry standard for upgradeable smart contracts.

## Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         UUPS PROXY PATTERN                                  │
│                                                                             │
│   USER                 PROXY                      IMPLEMENTATION            │
│   ┌────┐              ┌────┐                      ┌────────────┐            │
│   │    │ ──call()───▶ │    │ ──delegatecall()──▶ │  BoxV1     │            │
│   │    │              │    │      (storage)       │  - value   │            │
│   └────┘              └────┘                      │  - owner   │            │
│                          │                        └────────────┘            │
│                          │                               │                  │
│                          │      upgradeTo()              │                  │
│                          │ ◀─────────────────────────────┘                  │
│                          │      (upgrade logic in impl)                     │
│                          ▼                                                  │
│                       ┌────┐                      ┌────────────┐            │
│                       │    │ ──delegatecall()──▶ │  BoxV2     │            │
│                       │    │      (same storage)  │  - value   │            │
│                       └────┘                      │  - owner   │            │
│                                                   │  + name    │            │
│                                                   │  + maxInc  │            │
│                                                   └────────────┘            │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Why UUPS?

UUPS is one of two main proxy patterns (the other being Transparent Proxy). In UUPS:

| Aspect | UUPS | Transparent Proxy |
|--------|------|-------------------|
| Upgrade logic | In implementation | In proxy |
| Proxy size | Minimal (~200 bytes) | Larger (~400 bytes) |
| Deploy cost | Lower | Higher |
| Call gas | Lower (no admin check) | Higher (admin check every call) |
| Upgrade control | Implementation decides | Proxy admin decides |

**Choose UUPS when:** You want the most gas-efficient proxy and can ensure implementations always include upgrade logic.

**Choose Transparent when:** You're worried about forgetting upgrade logic in a new implementation.

## Contracts

| Contract | Description |
|----------|-------------|
| `ERC1967Proxy` | Minimal proxy that delegates all calls to implementation |
| `Initializable` | Base contract for initializer pattern (replaces constructor) |
| `UUPSUpgradeable` | Base contract providing upgrade mechanism |
| `BoxV1` | Example upgradeable contract (version 1) |
| `BoxV2` | Example upgraded contract with new features |

## Usage

### Deploy Upgradeable Contract

```solidity
// 1. Deploy implementation
BoxV1 implV1 = new BoxV1();

// 2. Prepare initialization calldata
bytes memory initData = abi.encodeCall(
    BoxV1.initialize,
    (owner, initialValue)
);

// 3. Deploy proxy pointing to implementation
ERC1967Proxy proxy = new ERC1967Proxy(address(implV1), initData);

// 4. Interact through proxy
BoxV1 box = BoxV1(address(proxy));
box.setValue(100);
```

### Upgrade to New Version

```solidity
// 1. Deploy new implementation
BoxV2 implV2 = new BoxV2();

// 2. Upgrade (owner only)
BoxV1(address(proxy)).upgradeTo(address(implV2));

// 3. Initialize V2-specific state (optional)
BoxV2(address(proxy)).initializeV2("MyBox", 100);

// -- OR do both in one transaction --
BoxV1(address(proxy)).upgradeToAndCall(
    address(implV2),
    abi.encodeCall(BoxV2.initializeV2, ("MyBox", 100))
);
```

### Make Your Contract Upgradeable

```solidity
import {UUPSUpgradeable} from "./UUPSUpgradeable.sol";

contract MyContract is UUPSUpgradeable {
    uint256 public value;
    address public owner;

    // Disable initializers on implementation
    constructor() {
        _disableInitializers();
    }

    // Use initializer instead of constructor
    function initialize(address _owner) external initializer {
        owner = _owner;
    }

    // Override to add access control
    function _authorizeUpgrade(address) internal override {
        require(msg.sender == owner, "Not owner");
    }

    // Your functions here...
}
```

## Storage Layout Rules

When upgrading, you **MUST** follow these rules to avoid corrupting storage:

```solidity
// V1 Storage
contract V1 {
    uint256 public value;      // slot 0
    address public owner;      // slot 1
}

// V2 Storage - CORRECT ✅
contract V2 {
    uint256 public value;      // slot 0 (unchanged)
    address public owner;      // slot 1 (unchanged)
    string public name;        // slot 2 (NEW - added at end)
    uint256 public counter;    // slot 3 (NEW - added at end)
}

// V2 Storage - WRONG ❌
contract V2Bad {
    string public name;        // slot 0 - OVERWRITES value!
    uint256 public value;      // slot 1 - OVERWRITES owner!
    address public owner;      // slot 2 - reading garbage
}
```

**Rules:**
1. ✅ Add new variables at the end
2. ❌ Never remove existing variables
3. ❌ Never reorder existing variables
4. ❌ Never change types of existing variables
5. ✅ Can add new functions freely
6. ✅ Can modify function logic freely

## Security

### Built-in Protections

| Protection | Description |
|------------|-------------|
| UUPS compatibility check | New implementation must have `proxiableUUID()` |
| Zero address check | Cannot upgrade to zero address |
| Code size check | Cannot upgrade to EOA |
| Initializer guard | Cannot initialize twice |
| Owner-only upgrades | `_authorizeUpgrade` hook for access control |

### Attack Vectors Mitigated

1. **Storage collision** — Uses EIP-1967 standardized slots
2. **Initialization attack** — `_disableInitializers()` in constructor
3. **Unauthorized upgrade** — `_authorizeUpgrade` override required
4. **Bricked proxy** — UUPS check ensures new impl can be upgraded
5. **Selector clash** — Proxy has no public functions except `implementation()`

### Potential Risks

- **Forgetting upgrade logic** — If you deploy an implementation without `_authorizeUpgrade`, the proxy is stuck forever
- **Storage corruption** — If you violate storage layout rules, data gets corrupted
- **Lost ownership** — If owner key is lost and no recovery mechanism exists

## Gas Costs

| Operation | Gas |
|-----------|-----|
| Deploy proxy | ~140k |
| Deploy implementation | ~500k (varies) |
| Function call via proxy | +2.6k overhead |
| Upgrade | ~23k |
| Initialize | ~43k |

## EIP Standards

- **EIP-1967** — Standard proxy storage slots
- **EIP-1822** — UUPS pattern

### Storage Slots (EIP-1967)

```solidity
// Implementation slot
bytes32 constant IMPLEMENTATION_SLOT = 
    bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1);
// = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc
```

## Development

```bash
# Build
forge build

# Test
forge test

# Test with verbosity
forge test -vvv

# Gas report
forge test --gas-report
```

## License

MIT
