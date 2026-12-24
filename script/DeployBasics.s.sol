// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {console} from "forge-std/Script.sol";
import {LocalLab} from "./LocalLab.s.sol";
import {Storage} from "../src/basics/Storage.sol";
import {Events} from "../src/basics/Events.sol";
import {Payable} from "../src/basics/Payable.sol";
import {GasLab} from "../src/basics/GasLab.sol";
import {Signatures} from "../src/basics/Signatures.sol";

/// Déploie les contrats du module M1 (bases EVM) sur une blockchain Anvil locale.
///
///   forge script script/DeployBasics.s.sol --rpc-url http://127.0.0.1:8545 --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
contract DeployBasics is LocalLab {
    Storage public storageContract;
    Events public eventsContract;
    Payable public payableContract;
    GasLab public gasLab;
    Signatures public signatures;

    function run() external onlyLocalChain {
        vm.startBroadcast(deployer());

        storageContract = new Storage("EtherShield Lab");
        storageContract.setNumber(42);
        storageContract.register(1);

        eventsContract = new Events();
        eventsContract.mint(deployer(), 1000 ether);

        payableContract = new Payable{value: 0.1 ether}();
        gasLab = new GasLab();
        signatures = new Signatures(deployer());

        vm.stopBroadcast();

        console.log("Storage    ", address(storageContract));
        console.log("Events     ", address(eventsContract));
        console.log("Payable    ", address(payableContract));
        console.log("GasLab     ", address(gasLab));
        console.log("Signatures ", address(signatures));
    }

    function deployer() public pure returns (address) {
        return _account(0);
    }
}
