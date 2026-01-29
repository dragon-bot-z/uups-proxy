// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Initializable
 * @author Dragon Bot Z
 * @notice Base contract for upgradeable contracts that need initialization
 *
 * Constructors don't work with proxies because the constructor code runs
 * in the implementation's context, not the proxy's storage. Instead, we use
 * an `initializer` modifier that can only be called once.
 *
 * @dev The `_disableInitializers()` function should be called in the
 * implementation's constructor to prevent initialization of the implementation
 * contract itself (only the proxy should be initialized).
 */
abstract contract Initializable {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice Contract has already been initialized
    error AlreadyInitialized();

    /// @notice Contract is currently initializing (for nested init detection)
    error Initializing();

    /// @notice Not in an initializing state (for _checkInitializing)
    error NotInitializing();

    /*//////////////////////////////////////////////////////////////
                               STORAGE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Storage slot for initialization state
     * Using a fixed slot to be proxy-safe
     * keccak256("initializable.storage") - 1
     */
    bytes32 private constant _INITIALIZABLE_SLOT =
        0x59d4cdd55f4b0dc6c6f4dc3c4e0baae8e3e3c8d3e7e0a3c5b7e9d1f3a5c7e9b1;

    // Packed storage: initialized (1 byte) + initializing (1 byte)
    // Using uint8 for both

    /*//////////////////////////////////////////////////////////////
                               MODIFIERS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Modifier for initialization functions
     * @dev Can only be called once per proxy instance
     */
    modifier initializer() {
        (uint8 initialized, uint8 initializing) = _getInitState();

        if (initialized != 0) revert AlreadyInitialized();
        if (initializing != 0) revert Initializing();

        _setInitState(1, 1); // Set initializing = true

        _;

        _setInitState(1, 0); // Set initialized = true, initializing = false
    }

    /**
     * @notice Modifier for functions that can reinitialize with a version
     * @param version The new version number (must be greater than current)
     */
    modifier reinitializer(uint8 version) {
        (uint8 initialized, uint8 initializing) = _getInitState();

        if (initialized >= version) revert AlreadyInitialized();
        if (initializing != 0) revert Initializing();

        _setInitState(version, 1);

        _;

        _setInitState(version, 0);
    }

    /**
     * @notice Modifier that requires the contract to be initializing
     * @dev Used for internal _init functions called during initialization
     */
    modifier onlyInitializing() {
        (, uint8 initializing) = _getInitState();
        if (initializing == 0) revert NotInitializing();
        _;
    }

    /*//////////////////////////////////////////////////////////////
                           INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Disable all initialization (call in implementation constructor)
     * @dev Prevents the implementation contract itself from being initialized
     */
    function _disableInitializers() internal {
        (uint8 initialized,) = _getInitState();
        if (initialized != type(uint8).max) {
            _setInitState(type(uint8).max, 0);
        }
    }

    /**
     * @notice Check if contract has been initialized
     * @return True if initialized
     */
    function _isInitialized() internal view returns (bool) {
        (uint8 initialized,) = _getInitState();
        return initialized != 0;
    }

    /**
     * @notice Get initialization version
     * @return The current initialization version
     */
    function _getInitializedVersion() internal view returns (uint8) {
        (uint8 initialized,) = _getInitState();
        return initialized;
    }

    /**
     * @notice Check current initializing state
     * @dev Used internally by modifiers
     */
    function _checkInitializing() internal view {
        (, uint8 initializing) = _getInitState();
        if (initializing == 0) revert NotInitializing();
    }

    /*//////////////////////////////////////////////////////////////
                            STORAGE HELPERS
    //////////////////////////////////////////////////////////////*/

    function _getInitState() private view returns (uint8 initialized, uint8 initializing) {
        bytes32 slot = _INITIALIZABLE_SLOT;
        assembly {
            let value := sload(slot)
            initialized := and(value, 0xff)
            initializing := and(shr(8, value), 0xff)
        }
    }

    function _setInitState(uint8 initialized, uint8 initializing) private {
        bytes32 slot = _INITIALIZABLE_SLOT;
        assembly {
            let value := or(initialized, shl(8, initializing))
            sstore(slot, value)
        }
    }
}
