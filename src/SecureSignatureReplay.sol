// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/// @title Retraits par signature EIP-712 à usage unique
contract SecureSignatureReplay {
    bytes32 private constant DOMAIN_TYPEHASH = keccak256("EIP712Domain(uint256 chainId,address verifyingContract)");
    bytes32 private constant WITHDRAW_TYPEHASH =
        keccak256("Withdraw(address recipient,uint256 amount,uint256 nonce,uint256 deadline)");

    address public immutable signer;
    mapping(address => uint256) public nonces;

    event WithdrawalExecuted(address indexed recipient, uint256 amount, uint256 nonce);

    constructor(address _signer) {
        require(_signer != address(0), "Invalid signer");
        signer = _signer;
    }

    receive() external payable {}

    /// @notice Séparation de domaine : une signature ne vaut que pour ce contrat et cette blockchain.
    function domainSeparator() public view returns (bytes32) {
        return keccak256(abi.encode(DOMAIN_TYPEHASH, block.chainid, address(this)));
    }

    function withdrawWithSignature(
        address payable recipient,
        uint256 amount,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        require(recipient != address(0), "Invalid recipient");
        require(block.timestamp <= deadline, "Signature expired");

        uint256 nonce = nonces[signer];
        bytes32 structHash = keccak256(abi.encode(WITHDRAW_TYPEHASH, recipient, amount, nonce, deadline));
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", domainSeparator(), structHash));

        // OpenZeppelin refuse aussi les signatures malformées et la deuxième forme (s élevé).
        address recovered = ECDSA.recover(digest, v, r, s);
        require(recovered == signer, "Invalid signature");
        require(address(this).balance >= amount, "Insufficient balance");

        // Le nonce change avant l'envoi : la même signature ne correspond plus au message attendu.
        nonces[signer] = nonce + 1;
        emit WithdrawalExecuted(recipient, amount, nonce);

        (bool success,) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
    }
}
