// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ERC1967Proxy
 * @author Dragon Bot Z
 * @notice Minimal ERC-1967 proxy with UUPS upgrade pattern
 *
 * This proxy delegates all calls to an implementation contract.
 * The implementation address is stored in a specific slot (EIP-1967)
 * to avoid storage collisions.
 *
 * Upgrade logic is NOT in the proxy — it's in the implementation (UUPS pattern).
 * This makes the proxy minimal and gas-efficient.
 */
contract ERC1967Proxy {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Emitted when the implementation is upgraded
    event Upgraded(address indexed implementation);

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice Implementation address is zero
    error InvalidImplementation();

    /// @notice Delegate call to implementation failed
    error DelegateCallFailed();

    /*//////////////////////////////////////////////////////////////
                               CONSTANTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Storage slot for the implementation address.
     * EIP-1967: bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1)
     */
    bytes32 internal constant _IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Deploy proxy pointing to implementation
     * @param implementation Address of the initial implementation
     * @param data Initialization calldata (usually encodeWithSelector for initialize)
     */
    constructor(address implementation, bytes memory data) {
        if (implementation == address(0)) revert InvalidImplementation();
        if (implementation.code.length == 0) revert InvalidImplementation();

        // Store implementation
        assembly {
            sstore(_IMPLEMENTATION_SLOT, implementation)
        }

        emit Upgraded(implementation);

        // Call initializer if data provided
        if (data.length > 0) {
            (bool success,) = implementation.delegatecall(data);
            if (!success) revert DelegateCallFailed();
        }
    }

    /*//////////////////////////////////////////////////////////////
                               FALLBACK
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Delegate all calls to implementation
     * @dev Uses assembly for gas efficiency and to return raw data
     */
    fallback() external payable {
        assembly {
            // Load implementation from storage
            let impl := sload(_IMPLEMENTATION_SLOT)

            // Copy calldata to memory
            calldatacopy(0, 0, calldatasize())

            // Delegate call to implementation
            let success := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)

            // Copy return data to memory
            returndatacopy(0, 0, returndatasize())

            // Return or revert based on success
            switch success
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }

    /**
     * @notice Accept ETH transfers
     */
    receive() external payable {}

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Get current implementation address
     * @dev Called by external contracts to verify implementation
     */
    function implementation() external view returns (address impl) {
        assembly {
            impl := sload(_IMPLEMENTATION_SLOT)
        }
    }
}
