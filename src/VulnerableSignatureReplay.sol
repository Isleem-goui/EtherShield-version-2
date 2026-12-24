// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Retraits par signature, sans protection contre le rejeu
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableSignatureReplay {
    address public immutable signer;

    event WithdrawalExecuted(address indexed recipient, uint256 amount);

    /// @dev FAILLE : signer = address(0) est accepté, or ecrecover renvoie address(0) en cas d'erreur.
    constructor(address _signer) {
        signer = _signer;
    }

    receive() external payable {}

    function withdrawWithSignature(address payable recipient, uint256 amount, uint8 v, bytes32 r, bytes32 s) external {
        // FAILLE : le message signé ne contient ni nonce, ni date limite, ni adresse du contrat,
        // ni identifiant de la blockchain. La même signature peut donc resservir.
        bytes32 digest = keccak256(abi.encodePacked(recipient, amount));

        address recovered = ecrecover(digest, v, r, s);
        require(recovered == signer, "Invalid signature");
        require(address(this).balance >= amount, "Insufficient balance");

        emit WithdrawalExecuted(recipient, amount);

        (bool success,) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
    }
}
