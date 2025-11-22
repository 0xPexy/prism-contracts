// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.30;

import { Script } from "forge-std/Script.sol";
import { FiatTokenV2_2 } from "../src/v2/FiatTokenV2_2.sol";

/**
 * @notice Deploys and fully initializes FiatTokenV2_2 on any network (anvil/local or testnet).
 * @dev Configure environment variables before running:
 * - TOKEN_NAME, TOKEN_SYMBOL, TOKEN_CURRENCY (string; empty defaults)
 * - TOKEN_DECIMALS (uint; default 6)
 * - MASTER_MINTER, PAUSER, BLACKLISTER, OWNER, LOST_AND_FOUND, NEW_SYMBOL, RESCUER
 *   (address; default to broadcaster except RESCUER which defaults to zero)
 * - PRIVATE_KEY (hex string without 0x) or supply via forge flag
 *
 * Example:
 * forge create --rpc-url sepolia --constructor-args ... (uses rpc_endpoints in foundry.toml)
 */
contract DeployFiatTokenV2_2 is Script {
    function run() external {
        uint256 deployerKey = vm.envOr("PRIVATE_KEY", uint256(0));
        address broadcaster;
        if (deployerKey != 0) {
            broadcaster = vm.addr(deployerKey);
            vm.startBroadcast(deployerKey);
        } else {
            // Uses forge CLI-provided signer (e.g., --private-key/--mnemonic) or anvil default
            vm.startBroadcast();
            broadcaster = tx.origin;
        }

        string memory tokenName = vm.envOr("TOKEN_NAME", string(""));
        string memory tokenSymbol = vm.envOr("TOKEN_SYMBOL", string(""));
        string memory tokenCurrency = vm.envOr("TOKEN_CURRENCY", string(""));
        uint8 tokenDecimals = uint8(vm.envOr("TOKEN_DECIMALS", uint256(6)));

        address masterMinter = vm.envOr("MASTER_MINTER", broadcaster);
        address pauser = vm.envOr("PAUSER", broadcaster);
        address blacklister = vm.envOr("BLACKLISTER", broadcaster);
        address owner = vm.envOr("OWNER", broadcaster);
        address lostAndFound = vm.envOr("LOST_AND_FOUND", broadcaster);
        string memory newSymbol = vm.envOr("NEW_SYMBOL", tokenSymbol);

        // Optional rescuer; leave zero to skip
        address rescuer = vm.envOr("RESCUER", address(0));

        // Fill this array if migrating existing blacklist entries; empty by default.
        address[] memory accountsToBlacklist = new address[](0);

        FiatTokenV2_2 token = new FiatTokenV2_2();
        token.initialize(
            tokenName,
            tokenSymbol,
            tokenCurrency,
            tokenDecimals,
            masterMinter,
            pauser,
            blacklister,
            owner
        );
        token.initializeV2(tokenName);
        token.initializeV2_1(lostAndFound);
        token.initializeV2_2(accountsToBlacklist, newSymbol);

        if (rescuer != address(0)) {
            token.updateRescuer(rescuer);
        }

        vm.stopBroadcast();
    }
}
