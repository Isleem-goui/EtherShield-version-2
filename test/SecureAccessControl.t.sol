// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {SecureAccessControl} from "../src/SecureAccessControl.sol";

/// APRÈS correction : chaque paramètre critique est protégé par son propre rôle.
contract SecureAccessControlTest is Test {
    bytes32 private constant ADMIN_ROLE = 0x00;
    bytes32 private constant FEE_MANAGER_ROLE = keccak256("FEE_MANAGER_ROLE");
    bytes32 private constant TREASURY_MANAGER_ROLE = keccak256("TREASURY_MANAGER_ROLE");

    SecureAccessControl public target;
    address public attacker = makeAddr("attacker");
    address public feeManager = makeAddr("feeManager");
    address public treasuryManager = makeAddr("treasuryManager");
    address public newTreasury = makeAddr("newTreasury");

    function setUp() public {
        target = new SecureAccessControl();

        target.grantRole(FEE_MANAGER_ROLE, feeManager);
        target.grantRole(TREASURY_MANAGER_ROLE, treasuryManager);
    }

    /// Vérifie la raison exacte du refus, pas seulement « ça a échoué ».
    function _expectUnauthorized(address account, bytes32 role) private {
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, account, role));
    }

    function testUnauthorizedCannotChangeFee() public {
        _expectUnauthorized(attacker, FEE_MANAGER_ROLE);
        vm.prank(attacker);
        target.setFee(99);

        assertEq(target.fee(), 1);
    }

    function testUnauthorizedCannotChangeTreasury() public {
        _expectUnauthorized(attacker, TREASURY_MANAGER_ROLE);
        vm.prank(attacker);
        target.setTreasury(attacker);

        assertEq(target.treasury(), address(0));
    }

    function testFeeManagerCanChangeFee() public {
        vm.prank(feeManager);
        target.setFee(10);

        assertEq(target.fee(), 10);
    }

    function testTreasuryManagerCanChangeTreasury() public {
        vm.prank(treasuryManager);
        target.setTreasury(newTreasury);

        assertEq(target.treasury(), newTreasury);
    }

    /// Séparation des rôles : un rôle compromis ne donne pas accès à l'autre paramètre.
    function testFeeManagerCannotChangeTreasury() public {
        _expectUnauthorized(feeManager, TREASURY_MANAGER_ROLE);
        vm.prank(feeManager);
        target.setTreasury(feeManager);
    }

    function testTreasuryManagerCannotChangeFee() public {
        _expectUnauthorized(treasuryManager, FEE_MANAGER_ROLE);
        vm.prank(treasuryManager);
        target.setFee(99);
    }

    function testManagerCannotGrantRoles() public {
        _expectUnauthorized(feeManager, ADMIN_ROLE);
        vm.prank(feeManager);
        target.grantRole(TREASURY_MANAGER_ROLE, feeManager);
    }

    function testRevokedManagerLosesAccess() public {
        target.revokeRole(FEE_MANAGER_ROLE, feeManager);

        _expectUnauthorized(feeManager, FEE_MANAGER_ROLE);
        vm.prank(feeManager);
        target.setFee(10);
    }

    function testRevokingOneRolePreservesTheOther() public {
        target.grantRole(TREASURY_MANAGER_ROLE, feeManager);
        target.revokeRole(FEE_MANAGER_ROLE, feeManager);

        _expectUnauthorized(feeManager, FEE_MANAGER_ROLE);
        vm.prank(feeManager);
        target.setFee(10);

        vm.prank(feeManager);
        target.setTreasury(newTreasury);
        assertEq(target.treasury(), newTreasury);
        assertEq(target.fee(), 1);
    }

    function testZeroTreasuryRejected() public {
        vm.expectRevert(bytes("Invalid treasury"));
        vm.prank(treasuryManager);
        target.setTreasury(address(0));

        assertEq(target.treasury(), address(0));
    }

    /// Chaque changement laisse une trace avec l'ancienne et la nouvelle valeur.
    function testChangesEmitEvents() public {
        vm.expectEmit(address(target));
        emit SecureAccessControl.FeeUpdated(1, 10);
        vm.prank(feeManager);
        target.setFee(10);

        vm.expectEmit(address(target));
        emit SecureAccessControl.TreasuryUpdated(address(0), newTreasury);
        vm.prank(treasuryManager);
        target.setTreasury(newTreasury);
    }

    /// Même un gestionnaire légitime ne peut pas dépasser 100 %.
    function testFeeIsCappedAt100Percent() public {
        vm.prank(feeManager);
        target.setFee(100);
        assertEq(target.fee(), 100);

        vm.expectRevert(bytes("Fee too high"));
        vm.prank(feeManager);
        target.setFee(101);
    }

    function testFuzz_CallersWithoutRoleAreRejected(address caller, uint256 newFee) public {
        vm.assume(caller != address(this) && caller != feeManager);

        _expectUnauthorized(caller, FEE_MANAGER_ROLE);
        vm.prank(caller);
        target.setFee(newFee);

        assertEq(target.fee(), 1);
    }
}
