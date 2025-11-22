// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.30;

import { Test } from "forge-std/Test.sol";
import { FiatTokenV2_2 } from "../src/v2/FiatTokenV2_2.sol";
import { MessageHashUtils } from "../src/util/MessageHashUtils.sol";

contract FiatTokenV2_2Test is Test {
    FiatTokenV2_2 internal token;

    address internal owner;
    uint256 internal ownerKey = 0xA11CE;
    address internal pauser = makeAddr("pauser");
    address internal blacklister = makeAddr("blacklister");
    address internal lostAndFound = makeAddr("lost-and-found");
    address internal minter = makeAddr("minter");
    address internal user = makeAddr("user");
    address internal receiver = makeAddr("receiver");

    function setUp() external {
        owner = vm.addr(ownerKey);

        token = new FiatTokenV2_2();
        token.initialize(
            "USD Coin",
            "USDC",
            "USD",
            6,
            owner,
            pauser,
            blacklister,
            owner
        );
        vm.prank(owner);
        token.initializeV2("USDC");
        vm.prank(owner);
        token.initializeV2_1(lostAndFound);
        vm.prank(owner);
        token.initializeV2_2(new address[](0), "USDC");

        vm.prank(owner);
        token.configureMinter(minter, 1_000_000e6);
    }

    function testMintTransferBurn() external {
        uint256 amount = 10_000e6;
        vm.prank(minter);
        token.mint(user, amount);
        assertEq(token.balanceOf(user), amount);
        assertEq(token.totalSupply(), amount);

        uint256 transferAmount = 1_000e6;
        vm.prank(user);
        token.transfer(receiver, transferAmount);
        assertEq(token.balanceOf(receiver), transferAmount);
        assertEq(token.balanceOf(user), amount - transferAmount);

        vm.prank(minter);
        token.mint(minter, transferAmount);
        vm.prank(minter);
        token.burn(transferAmount);
        assertEq(token.balanceOf(minter), 0);
    }

    function testPauseAndUnpause() external {
        vm.prank(minter);
        token.mint(user, 1e6);

        vm.prank(pauser);
        token.pause();
        vm.expectRevert("Pausable: paused");
        vm.prank(user);
        token.transfer(receiver, 1);

        vm.prank(pauser);
        token.unpause();
        vm.prank(user);
        token.transfer(receiver, 1);
    }

    function testBlacklistBlocksTransfers() external {
        vm.prank(minter);
        token.mint(user, 1e6);

        vm.prank(blacklister);
        token.blacklist(user);
        vm.expectRevert("Blacklistable: account is blacklisted");
        vm.prank(user);
        token.transfer(receiver, 1);

        vm.prank(blacklister);
        token.unBlacklist(user);
        vm.prank(user);
        token.transfer(receiver, 1);
    }

    function testPermit() external {
        vm.prank(minter);
        token.mint(owner, 1e6);

        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(
            ownerKey,
            owner,
            receiver,
            5e5,
            token.nonces(owner),
            deadline
        );

        vm.prank(receiver);
        token.permit(owner, receiver, 5e5, deadline, sig);
        assertEq(token.allowance(owner, receiver), 5e5);
        assertEq(token.nonces(owner), 1);
    }

    function testTransferWithAuthorization() external {
        vm.warp(1000);
        vm.prank(minter);
        token.mint(owner, 1e6);

        bytes32 nonce = keccak256("nonce-1");
        uint256 validAfter = block.timestamp - 1;
        uint256 validBefore = block.timestamp + 1 days;
        bytes memory sig = _signTransferAuthorization(
            ownerKey,
            owner,
            receiver,
            2e5,
            validAfter,
            validBefore,
            nonce
        );

        vm.prank(user);
        token.transferWithAuthorization(
            owner,
            receiver,
            2e5,
            validAfter,
            validBefore,
            nonce,
            sig
        );

        assertEq(token.balanceOf(receiver), 2e5);
        assertTrue(token.authorizationState(owner, nonce));
    }

    function _signPermit(
        uint256 signerKey,
        address signer,
        address spender,
        uint256 value,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (bytes memory) {
        bytes32 structHash = keccak256(
            abi.encode(
                token.PERMIT_TYPEHASH(),
                signer,
                spender,
                value,
                nonce,
                deadline
            )
        );
        bytes32 digest = MessageHashUtils.toTypedDataHash(
            _domainSeparator(),
            structHash
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        return abi.encodePacked(r, s, v);
    }

    function _domainSeparator() internal view returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f,
                    keccak256(bytes(token.name())),
                    keccak256(bytes("2")),
                    block.chainid,
                    address(token)
                )
            );
    }

    function _signTransferAuthorization(
        uint256 signerKey,
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce
    ) internal view returns (bytes memory) {
        bytes32 structHash = keccak256(
            abi.encode(
                token.TRANSFER_WITH_AUTHORIZATION_TYPEHASH(),
                from,
                to,
                value,
                validAfter,
                validBefore,
                nonce
            )
        );
        bytes32 digest = MessageHashUtils.toTypedDataHash(
            _domainSeparator(),
            structHash
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerKey, digest);
        return abi.encodePacked(r, s, v);
    }
}
