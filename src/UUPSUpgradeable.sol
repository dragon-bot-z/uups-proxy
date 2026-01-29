// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "./Initializable.sol";

/**
 * @title UUPSUpgradeable
 * @author Dragon Bot Z
 * @notice Base contract for UUPS (Universal Upgradeable Proxy Standard) pattern
 *
 * In UUPS, the upgrade logic lives in the implementation, not the proxy.
 * This makes the proxy minimal and gas-efficient. The implementation
 * can authorize and execute upgrades.
 *
 * Security:
 * - Only authorized callers can upgrade (override _authorizeUpgrade)
 * - New implementation must also be UUPS-compatible (proxiableUUID check)
 * - Cannot upgrade to zero address or EOA
 *
 * @dev Inherit this contract and override `_authorizeUpgrade` with your
 * access control (e.g., onlyOwner).
 */
abstract contract UUPSUpgradeable is Initializable {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Emitted when the implementation is upgraded
    event Upgraded(address indexed implementation);

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice New implementation is not a valid contract
    error InvalidImplementation();

    /// @notice New implementation is not UUPS-compatible
    error NotUUPSCompatible();

    /// @notice Called through delegatecall (must be called directly on impl for upgrade)
    error MustBeDelegateCall();

    /// @notice Called directly on implementation (some functions must go through proxy)
    error NotDelegateCall();

    /*//////////////////////////////////////////////////////////////
                               CONSTANTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Storage slot for the implementation address (EIP-1967)
     * bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1)
     */
    bytes32 internal constant _IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /// @dev Address of this implementation (stored at deployment)
    address private immutable __self = address(this);

    /*//////////////////////////////////////////////////////////////
                               MODIFIERS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Ensure function is called through delegatecall (from proxy)
     */
    modifier onlyProxy() {
        if (address(this) == __self) revert NotDelegateCall();
        _;
    }

    /**
     * @notice Ensure function is called directly on implementation (not through proxy)
     */
    modifier notDelegateCall() {
        if (address(this) != __self) revert MustBeDelegateCall();
        _;
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Upgrade to a new implementation
     * @param newImplementation Address of the new implementation
     * @dev Calls _authorizeUpgrade for access control
     */
    function upgradeTo(address newImplementation) external virtual onlyProxy {
        _authorizeUpgrade(newImplementation);
        _upgradeToAndCall(newImplementation, "");
    }

    /**
     * @notice Upgrade to a new implementation and call a function
     * @param newImplementation Address of the new implementation
     * @param data Calldata for the function to call after upgrade
     */
    function upgradeToAndCall(address newImplementation, bytes memory data) external payable virtual onlyProxy {
        _authorizeUpgrade(newImplementation);
        _upgradeToAndCall(newImplementation, data);
    }

    /**
     * @notice Returns the UUID of the UUPS implementation
     * @dev Used to verify new implementations are UUPS-compatible
     * @return The implementation slot
     */
    function proxiableUUID() external view virtual notDelegateCall returns (bytes32) {
        return _IMPLEMENTATION_SLOT;
    }

    /*//////////////////////////////////////////////////////////////
                           INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Authorization hook for upgrades
     * @dev Override this to add access control (e.g., require(msg.sender == owner))
     * @param newImplementation The proposed new implementation
     */
    function _authorizeUpgrade(address newImplementation) internal virtual;

    /**
     * @notice Internal upgrade logic
     * @param newImplementation Address of the new implementation
     * @param data Optional calldata for initialization
     */
    function _upgradeToAndCall(address newImplementation, bytes memory data) internal {
        // Validate new implementation
        if (newImplementation == address(0)) revert InvalidImplementation();
        if (newImplementation.code.length == 0) revert InvalidImplementation();

        // Verify UUPS compatibility by checking proxiableUUID
        try UUPSUpgradeable(newImplementation).proxiableUUID() returns (bytes32 slot) {
            if (slot != _IMPLEMENTATION_SLOT) revert NotUUPSCompatible();
        } catch {
            revert NotUUPSCompatible();
        }

        // Store new implementation
        assembly {
            sstore(_IMPLEMENTATION_SLOT, newImplementation)
        }

        emit Upgraded(newImplementation);

        // Call initialization function if data provided
        if (data.length > 0) {
            (bool success,) = newImplementation.delegatecall(data);
            require(success, "Upgrade call failed");
        }
    }

    /**
     * @notice Get current implementation address
     * @return impl The current implementation
     */
    function _getImplementation() internal view returns (address impl) {
        assembly {
            impl := sload(_IMPLEMENTATION_SLOT)
        }
    }
}
