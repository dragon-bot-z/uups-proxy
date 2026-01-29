// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {UUPSUpgradeable} from "./UUPSUpgradeable.sol";

/**
 * @title BoxV1
 * @author Dragon Bot Z
 * @notice Example upgradeable contract - Version 1
 *
 * Simple value storage demonstrating:
 * - Initializer pattern (instead of constructor)
 * - UUPS upgrade capability
 * - Owner-only upgrade authorization
 *
 * @dev This contract can be upgraded to BoxV2 which adds new features
 */
contract BoxV1 is UUPSUpgradeable {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event ValueChanged(uint256 oldValue, uint256 newValue);

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    error Unauthorized();

    /*//////////////////////////////////////////////////////////////
                                STORAGE
    //////////////////////////////////////////////////////////////*/

    /// @notice The stored value
    uint256 public value;

    /// @notice Contract owner (can upgrade)
    address public owner;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Disable initialization on implementation contract
     * @dev Only proxies should be initialized
     */
    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                              INITIALIZER
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initialize the contract (replaces constructor for proxies)
     * @param initialOwner Address of the owner
     * @param initialValue Initial value to store
     */
    function initialize(address initialOwner, uint256 initialValue) external initializer {
        owner = initialOwner;
        value = initialValue;
    }

    /*//////////////////////////////////////////////////////////////
                           MAIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Store a new value
     * @param newValue The value to store
     */
    function setValue(uint256 newValue) external {
        uint256 oldValue = value;
        value = newValue;
        emit ValueChanged(oldValue, newValue);
    }

    /**
     * @notice Get the stored value
     * @return The current value
     */
    function getValue() external view returns (uint256) {
        return value;
    }

    /**
     * @notice Get the contract version
     * @return Version string
     */
    function version() external pure virtual returns (string memory) {
        return "1.0.0";
    }

    /*//////////////////////////////////////////////////////////////
                              UPGRADE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Authorization for upgrades (owner only)
     * @param newImplementation The proposed new implementation
     */
    function _authorizeUpgrade(address newImplementation) internal override {
        if (msg.sender != owner) revert Unauthorized();
        // Could add more checks here:
        // - Timelock delay
        // - Multi-sig requirements
        // - Version compatibility checks
        newImplementation; // Silence unused variable warning
    }
}
