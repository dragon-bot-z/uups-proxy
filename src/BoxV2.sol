// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {UUPSUpgradeable} from "./UUPSUpgradeable.sol";

/**
 * @title BoxV2
 * @author Dragon Bot Z
 * @notice Example upgradeable contract - Version 2
 *
 * Upgraded version demonstrating:
 * - Adding new storage variables (MUST be at the end!)
 * - Adding new functions
 * - Modifying existing logic
 * - Storage layout preservation
 *
 * @dev When upgrading:
 * - NEVER remove or reorder existing storage variables
 * - NEVER change types of existing storage variables
 * - ALWAYS add new variables at the end
 * - Can add new functions freely
 * - Can modify function logic freely
 */
contract BoxV2 is UUPSUpgradeable {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event ValueChanged(uint256 oldValue, uint256 newValue);
    event Incremented(uint256 newValue, uint256 incrementBy);
    event NameSet(string oldName, string newName);

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    error Unauthorized();
    error IncrementTooLarge();

    /*//////////////////////////////////////////////////////////////
                                STORAGE
    //////////////////////////////////////////////////////////////*/

    // === V1 STORAGE (DO NOT MODIFY ORDER OR TYPES) ===
    /// @notice The stored value
    uint256 public value;

    /// @notice Contract owner (can upgrade)
    address public owner;

    // === V2 NEW STORAGE (ADD BELOW) ===
    /// @notice A name for this box
    string public name;

    /// @notice Maximum allowed increment
    uint256 public maxIncrement;

    /// @notice Track total number of increments
    uint256 public incrementCount;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Disable initialization on implementation contract
     */
    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                              INITIALIZER
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice V2 initializer - sets up new V2 state
     * @dev Uses reinitializer(2) to allow calling after V1 was initialized
     * @param _name Name for this box
     * @param _maxIncrement Maximum allowed increment per call
     */
    function initializeV2(string memory _name, uint256 _maxIncrement) external reinitializer(2) {
        name = _name;
        maxIncrement = _maxIncrement;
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

    // === V2 NEW FUNCTIONS ===

    /**
     * @notice Increment the value (new in V2)
     * @param amount Amount to increment by
     */
    function increment(uint256 amount) external {
        if (amount > maxIncrement) revert IncrementTooLarge();
        value += amount;
        incrementCount++;
        emit Incremented(value, amount);
    }

    /**
     * @notice Decrement the value (new in V2)
     * @param amount Amount to decrement by
     */
    function decrement(uint256 amount) external {
        require(value >= amount, "Underflow");
        value -= amount;
    }

    /**
     * @notice Set the box name (new in V2)
     * @param _name New name
     */
    function setName(string memory _name) external {
        string memory oldName = name;
        name = _name;
        emit NameSet(oldName, _name);
    }

    /**
     * @notice Reset counter (owner only)
     */
    function resetIncrementCount() external {
        if (msg.sender != owner) revert Unauthorized();
        incrementCount = 0;
    }

    /**
     * @notice Get the contract version
     * @return Version string
     */
    function version() external pure virtual returns (string memory) {
        return "2.0.0";
    }

    /*//////////////////////////////////////////////////////////////
                              UPGRADE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Authorization for upgrades (owner only)
     */
    function _authorizeUpgrade(address newImplementation) internal override {
        if (msg.sender != owner) revert Unauthorized();
        newImplementation; // Silence unused variable warning
    }
}
