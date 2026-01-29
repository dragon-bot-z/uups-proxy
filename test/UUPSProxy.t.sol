// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console2} from "forge-std/Test.sol";
import {ERC1967Proxy} from "../src/ERC1967Proxy.sol";
import {UUPSUpgradeable} from "../src/UUPSUpgradeable.sol";
import {Initializable} from "../src/Initializable.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";

contract UUPSProxyTest is Test {
    ERC1967Proxy public proxy;
    BoxV1 public implV1;
    BoxV2 public implV2;
    BoxV1 public boxV1; // Proxy as V1
    
    address public owner = address(1);
    address public user = address(2);
    address public attacker = address(3);
    
    uint256 constant INITIAL_VALUE = 42;

    function setUp() public {
        // Deploy implementations
        implV1 = new BoxV1();
        implV2 = new BoxV2();
        
        // Deploy proxy with V1 and initialize
        bytes memory initData = abi.encodeCall(BoxV1.initialize, (owner, INITIAL_VALUE));
        proxy = new ERC1967Proxy(address(implV1), initData);
        
        // Cast proxy to BoxV1 interface for easier testing
        boxV1 = BoxV1(address(proxy));
    }

    /*//////////////////////////////////////////////////////////////
                            PROXY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ProxyDeployment() public view {
        assertEq(proxy.implementation(), address(implV1));
    }

    function test_ProxyDelegates() public view {
        assertEq(boxV1.getValue(), INITIAL_VALUE);
        assertEq(boxV1.owner(), owner);
    }

    function test_ProxyReceivesETH() public {
        vm.deal(user, 1 ether);
        vm.prank(user);
        (bool success,) = address(proxy).call{value: 0.5 ether}("");
        assertTrue(success);
        assertEq(address(proxy).balance, 0.5 ether);
    }

    function test_RevertIf_ZeroImplementation() public {
        bytes memory initData = abi.encodeCall(BoxV1.initialize, (owner, INITIAL_VALUE));
        vm.expectRevert(ERC1967Proxy.InvalidImplementation.selector);
        new ERC1967Proxy(address(0), initData);
    }

    function test_RevertIf_EOAImplementation() public {
        bytes memory initData = "";
        vm.expectRevert(ERC1967Proxy.InvalidImplementation.selector);
        new ERC1967Proxy(user, initData);
    }

    /*//////////////////////////////////////////////////////////////
                         INITIALIZATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Initialization() public view {
        assertEq(boxV1.owner(), owner);
        assertEq(boxV1.value(), INITIAL_VALUE);
    }

    function test_RevertIf_DoubleInitialize() public {
        vm.expectRevert(Initializable.AlreadyInitialized.selector);
        boxV1.initialize(user, 999);
    }

    function test_ImplCannotBeInitialized() public {
        // Implementation's initializers are disabled
        vm.expectRevert(Initializable.AlreadyInitialized.selector);
        implV1.initialize(user, 999);
    }

    /*//////////////////////////////////////////////////////////////
                           FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_SetValue() public {
        boxV1.setValue(100);
        assertEq(boxV1.getValue(), 100);
    }

    function test_SetValueEmitsEvent() public {
        vm.expectEmit(true, true, true, true);
        emit BoxV1.ValueChanged(INITIAL_VALUE, 999);
        boxV1.setValue(999);
    }

    function test_Version() public view {
        assertEq(boxV1.version(), "1.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UpgradeTo() public {
        vm.prank(owner);
        boxV1.upgradeTo(address(implV2));
        
        assertEq(proxy.implementation(), address(implV2));
    }

    function test_UpgradePreservesState() public {
        // Set value in V1
        boxV1.setValue(123);
        assertEq(boxV1.getValue(), 123);
        
        // Upgrade to V2
        vm.prank(owner);
        boxV1.upgradeTo(address(implV2));
        
        // Check state is preserved
        BoxV2 boxV2 = BoxV2(address(proxy));
        assertEq(boxV2.getValue(), 123);
        assertEq(boxV2.owner(), owner);
    }

    function test_UpgradeEmitsEvent() public {
        vm.expectEmit(true, true, true, true);
        emit UUPSUpgradeable.Upgraded(address(implV2));
        
        vm.prank(owner);
        boxV1.upgradeTo(address(implV2));
    }

    function test_UpgradeAndCall() public {
        // Upgrade to V2 and initialize V2-specific state
        bytes memory initData = abi.encodeCall(BoxV2.initializeV2, ("TestBox", 100));
        
        vm.prank(owner);
        boxV1.upgradeToAndCall(address(implV2), initData);
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        assertEq(boxV2.name(), "TestBox");
        assertEq(boxV2.maxIncrement(), 100);
    }

    function test_RevertIf_UnauthorizedUpgrade() public {
        vm.prank(attacker);
        vm.expectRevert(BoxV1.Unauthorized.selector);
        boxV1.upgradeTo(address(implV2));
    }

    function test_RevertIf_UpgradeToZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(UUPSUpgradeable.InvalidImplementation.selector);
        boxV1.upgradeTo(address(0));
    }

    function test_RevertIf_UpgradeToEOA() public {
        vm.prank(owner);
        vm.expectRevert(UUPSUpgradeable.InvalidImplementation.selector);
        boxV1.upgradeTo(user);
    }

    function test_RevertIf_UpgradeToNonUUPS() public {
        // Deploy a contract that isn't UUPS compatible
        NonUUPSContract badImpl = new NonUUPSContract();
        
        vm.prank(owner);
        vm.expectRevert(UUPSUpgradeable.NotUUPSCompatible.selector);
        boxV1.upgradeTo(address(badImpl));
    }

    /*//////////////////////////////////////////////////////////////
                           V2 FEATURE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_V2NewFunctions() public {
        // Upgrade to V2
        vm.prank(owner);
        boxV1.upgradeToAndCall(
            address(implV2),
            abi.encodeCall(BoxV2.initializeV2, ("Dragon Box", 50))
        );
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        
        // Test new increment function
        boxV2.increment(10);
        assertEq(boxV2.getValue(), INITIAL_VALUE + 10);
        assertEq(boxV2.incrementCount(), 1);
        
        // Test decrement
        boxV2.decrement(5);
        assertEq(boxV2.getValue(), INITIAL_VALUE + 10 - 5);
        
        // Test name change
        boxV2.setName("New Name");
        assertEq(boxV2.name(), "New Name");
    }

    function test_V2Version() public {
        vm.prank(owner);
        boxV1.upgradeTo(address(implV2));
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        assertEq(boxV2.version(), "2.0.0");
    }

    function test_V2RevertIf_IncrementTooLarge() public {
        vm.prank(owner);
        boxV1.upgradeToAndCall(
            address(implV2),
            abi.encodeCall(BoxV2.initializeV2, ("Test", 10))
        );
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        
        vm.expectRevert(BoxV2.IncrementTooLarge.selector);
        boxV2.increment(11);
    }

    function test_V2ResetIncrementCount() public {
        vm.prank(owner);
        boxV1.upgradeToAndCall(
            address(implV2),
            abi.encodeCall(BoxV2.initializeV2, ("Test", 100))
        );
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        
        boxV2.increment(5);
        boxV2.increment(5);
        assertEq(boxV2.incrementCount(), 2);
        
        vm.prank(owner);
        boxV2.resetIncrementCount();
        assertEq(boxV2.incrementCount(), 0);
    }

    /*//////////////////////////////////////////////////////////////
                       PROXIABLE UUID TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ProxiableUUID() public view {
        // Must be called on implementation, not proxy
        bytes32 uuid = implV1.proxiableUUID();
        assertEq(uuid, 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc);
    }

    function test_RevertIf_ProxiableUUIDCalledOnProxy() public {
        vm.expectRevert(UUPSUpgradeable.MustBeDelegateCall.selector);
        boxV1.proxiableUUID();
    }

    /*//////////////////////////////////////////////////////////////
                         DIRECT IMPL CALLS
    //////////////////////////////////////////////////////////////*/

    function test_CannotCallUpgradeOnImplementation() public {
        // Upgrading the implementation directly should fail
        vm.prank(owner);
        vm.expectRevert(UUPSUpgradeable.NotDelegateCall.selector);
        implV1.upgradeTo(address(implV2));
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_SetValue(uint256 newValue) public {
        boxV1.setValue(newValue);
        assertEq(boxV1.getValue(), newValue);
    }

    function testFuzz_V2Increment(uint8 amount) public {
        vm.prank(owner);
        boxV1.upgradeToAndCall(
            address(implV2),
            abi.encodeCall(BoxV2.initializeV2, ("Test", type(uint256).max))
        );
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        uint256 before = boxV2.getValue();
        
        boxV2.increment(amount);
        assertEq(boxV2.getValue(), before + amount);
    }

    function testFuzz_StoragePreservedAcrossUpgrade(uint256 val) public {
        boxV1.setValue(val);
        
        vm.prank(owner);
        boxV1.upgradeTo(address(implV2));
        
        BoxV2 boxV2 = BoxV2(address(proxy));
        assertEq(boxV2.getValue(), val);
    }

    /*//////////////////////////////////////////////////////////////
                          GAS BENCHMARKS
    //////////////////////////////////////////////////////////////*/

    function test_GasSetValue() public {
        uint256 gasBefore = gasleft();
        boxV1.setValue(999);
        uint256 gasUsed = gasBefore - gasleft();
        console2.log("Gas for setValue:", gasUsed);
        // Should be ~35k (includes SSTORE from 0->non-zero first time, then ~5k for warm)
    }

    function test_GasUpgrade() public {
        vm.prank(owner);
        uint256 gasBefore = gasleft();
        boxV1.upgradeTo(address(implV2));
        uint256 gasUsed = gasBefore - gasleft();
        console2.log("Gas for upgradeTo:", gasUsed);
        // Should be ~40-50k
    }
}

/**
 * @notice Non-UUPS contract for testing upgrade rejection
 */
contract NonUUPSContract {
    uint256 public value;
    
    function setValue(uint256 _value) external {
        value = _value;
    }
}
