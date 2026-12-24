Summary
 - [arbitrary-send-eth](#arbitrary-send-eth) (2 results) (High)
 - [reentrancy-eth](#reentrancy-eth) (2 results) (High)
 - [erc20-interface](#erc20-interface) (1 results) (Medium)
 - [locked-ether](#locked-ether) (2 results) (Medium)
 - [tx-origin](#tx-origin) (1 results) (Medium)
 - [missing-zero-check](#missing-zero-check) (4 results) (Low)
 - [reentrancy-events](#reentrancy-events) (2 results) (Low)
 - [timestamp](#timestamp) (6 results) (Low)
 - [assembly](#assembly) (1 results) (Informational)
 - [costly-loop](#costly-loop) (1 results) (Informational)
 - [dead-code](#dead-code) (1 results) (Informational)
 - [low-level-calls](#low-level-calls) (15 results) (Informational)
 - [missing-inheritance](#missing-inheritance) (3 results) (Informational)
 - [immutable-states](#immutable-states) (1 results) (Optimization)
## arbitrary-send-eth
Impact: High
Confidence: Medium
 - [ ] ID-0
[VulnerableTxOrigin.withdrawTo(address)](../../src/VulnerableTxOrigin.sol#L17-L27) sends eth to arbitrary user
	Dangerous calls:
	- [(success,None) = recipient.call{value: amount}()](../../src/VulnerableTxOrigin.sol#L25)

../../src/VulnerableTxOrigin.sol#L17-L27


 - [ ] ID-1
[SecureSignatureReplay.withdrawWithSignature(address,uint256,uint256,uint8,bytes32,bytes32)](../../src/SecureSignatureReplay.sol#L29-L55) sends eth to arbitrary user
	Dangerous calls:
	- [(success,None) = recipient.call{value: amount}()](../../src/SecureSignatureReplay.sol#L53)

../../src/SecureSignatureReplay.sol#L29-L55


## reentrancy-eth
Impact: High
Confidence: Medium
 - [ ] ID-2
Reentrancy in [VulnerableVault.withdraw()](../../src/VulnerableVault.sol#L17-L28):
	External calls:
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/VulnerableVault.sol#L23)
	State variables written after the call(s):
	- [balances[msg.sender] = 0](../../src/VulnerableVault.sol#L26)
	[VulnerableVault.balances](../../src/VulnerableVault.sol#L7) can be used in cross function reentrancies:
	- [VulnerableVault.balances](../../src/VulnerableVault.sol#L7)
	- [VulnerableVault.deposit()](../../src/VulnerableVault.sol#L12-L15)
	- [VulnerableVault.withdraw()](../../src/VulnerableVault.sol#L17-L28)

../../src/VulnerableVault.sol#L17-L28


 - [ ] ID-3
Reentrancy in [VulnerableRefundAuction.bid()](../../src/VulnerableRefundAuction.sol#L12-L26):
	External calls:
	- [(success,None) = address(highestBidder).call{value: highestBid}()](../../src/VulnerableRefundAuction.sol#L19)
	State variables written after the call(s):
	- [highestBid = msg.value](../../src/VulnerableRefundAuction.sol#L24)
	[VulnerableRefundAuction.highestBid](../../src/VulnerableRefundAuction.sol#L8) can be used in cross function reentrancies:
	- [VulnerableRefundAuction.bid()](../../src/VulnerableRefundAuction.sol#L12-L26)
	- [VulnerableRefundAuction.highestBid](../../src/VulnerableRefundAuction.sol#L8)
	- [highestBidder = msg.sender](../../src/VulnerableRefundAuction.sol#L23)
	[VulnerableRefundAuction.highestBidder](../../src/VulnerableRefundAuction.sol#L7) can be used in cross function reentrancies:
	- [VulnerableRefundAuction.bid()](../../src/VulnerableRefundAuction.sol#L12-L26)
	- [VulnerableRefundAuction.highestBidder](../../src/VulnerableRefundAuction.sol#L7)

../../src/VulnerableRefundAuction.sol#L12-L26


## erc20-interface
Impact: Medium
Confidence: High
 - [ ] ID-4
[Events](../../src/basics/Events.sol#L26-L79) has incorrect ERC20 function interface:[Events.transfer(address,uint256)](../../src/basics/Events.sol#L54-L59)

../../src/basics/Events.sol#L26-L79


## locked-ether
Impact: Medium
Confidence: High
 - [ ] ID-5
Contract locking ether found:
	Contract [VulnerableAuction](../../src/VulnerableAuction.sol#L6-L22) has payable functions:
	 - [VulnerableAuction.bid()](../../src/VulnerableAuction.sol#L15-L21)
	But does not have a function to withdraw the ether

../../src/VulnerableAuction.sol#L6-L22


 - [ ] ID-6
Contract locking ether found:
	Contract [SecureTxOriginAttacker](../../src/SecureTxOriginAttacker.sol#L7-L20) has payable functions:
	 - [SecureTxOriginAttacker.receive()](../../src/SecureTxOriginAttacker.sol#L19)
	But does not have a function to withdraw the ether

../../src/SecureTxOriginAttacker.sol#L7-L20


## tx-origin
Impact: Medium
Confidence: Medium
 - [ ] ID-7
[VulnerableTxOrigin.withdrawTo(address)](../../src/VulnerableTxOrigin.sol#L17-L27) uses tx.origin for authorization: [require(bool,string)(tx.origin == owner,Not owner)](../../src/VulnerableTxOrigin.sol#L20)

../../src/VulnerableTxOrigin.sol#L17-L27


## missing-zero-check
Impact: Low
Confidence: Medium
 - [ ] ID-8
[VulnerableSignatureReplay.withdrawWithSignature(address,uint256,uint8,bytes32,bytes32).recipient](../../src/VulnerableSignatureReplay.sol#L18) lacks a zero-check on :
		- [(success,None) = recipient.call{value: amount}()](../../src/VulnerableSignatureReplay.sol#L29)

../../src/VulnerableSignatureReplay.sol#L18


 - [ ] ID-9
[VulnerableAccessControl.setTreasury(address).newTreasury](../../src/VulnerableAccessControl.sol#L20) lacks a zero-check on :
		- [treasury = newTreasury](../../src/VulnerableAccessControl.sol#L22)

../../src/VulnerableAccessControl.sol#L20


 - [ ] ID-10
[VulnerableSignatureReplay.constructor(address)._signer](../../src/VulnerableSignatureReplay.sol#L12) lacks a zero-check on :
		- [signer = _signer](../../src/VulnerableSignatureReplay.sol#L13)

../../src/VulnerableSignatureReplay.sol#L12


 - [ ] ID-11
[VulnerableTxOrigin.withdrawTo(address).recipient](../../src/VulnerableTxOrigin.sol#L17) lacks a zero-check on :
		- [(success,None) = recipient.call{value: amount}()](../../src/VulnerableTxOrigin.sol#L25)

../../src/VulnerableTxOrigin.sol#L17


## reentrancy-events
Impact: Low
Confidence: Medium
 - [ ] ID-12
Reentrancy in [VulnerableVault.withdraw()](../../src/VulnerableVault.sol#L17-L28):
	External calls:
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/VulnerableVault.sol#L23)
	Event emitted after the call(s):
	- [Withdrawn(msg.sender,amount)](../../src/VulnerableVault.sol#L27)

../../src/VulnerableVault.sol#L17-L28


 - [ ] ID-13
Reentrancy in [VulnerableRefundAuction.bid()](../../src/VulnerableRefundAuction.sol#L12-L26):
	External calls:
	- [(success,None) = address(highestBidder).call{value: highestBid}()](../../src/VulnerableRefundAuction.sol#L19)
	Event emitted after the call(s):
	- [HighestBidIncreased(msg.sender,msg.value)](../../src/VulnerableRefundAuction.sol#L25)

../../src/VulnerableRefundAuction.sol#L12-L26


## timestamp
Impact: Low
Confidence: Medium
 - [ ] ID-14
[SecureRefundAuction.bid()](../../src/SecureRefundAuction.sol#L24-L37) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp < endTime,Auction ended)](../../src/SecureRefundAuction.sol#L25)

../../src/SecureRefundAuction.sol#L24-L37


 - [ ] ID-15
[SecureAuction.closeAuction()](../../src/SecureAuction.sol#L79-L86) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp >= revealDeadline,Auction still active)](../../src/SecureAuction.sol#L80)

../../src/SecureAuction.sol#L79-L86


 - [ ] ID-16
[SecureSignatureReplay.withdrawWithSignature(address,uint256,uint256,uint8,bytes32,bytes32)](../../src/SecureSignatureReplay.sol#L29-L55) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp <= deadline,Signature expired)](../../src/SecureSignatureReplay.sol#L38)

../../src/SecureSignatureReplay.sol#L29-L55


 - [ ] ID-17
[SecureRefundAuction.closeAuction()](../../src/SecureRefundAuction.sol#L40-L47) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp >= endTime,Auction still active)](../../src/SecureRefundAuction.sol#L41)

../../src/SecureRefundAuction.sol#L40-L47


 - [ ] ID-18
[SecureAuction.revealBid(uint256,bytes32)](../../src/SecureAuction.sol#L54-L76) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp >= commitDeadline,Commit phase active)](../../src/SecureAuction.sol#L55)
	- [require(bool,string)(block.timestamp < revealDeadline,Reveal phase ended)](../../src/SecureAuction.sol#L56)

../../src/SecureAuction.sol#L54-L76


 - [ ] ID-19
[SecureAuction.commitBid(bytes32)](../../src/SecureAuction.sol#L45-L52) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp < commitDeadline,Commit phase ended)](../../src/SecureAuction.sol#L46)

../../src/SecureAuction.sol#L45-L52


## assembly
Impact: Informational
Confidence: High
 - [ ] ID-20
[Signatures.verifyRaw(bytes32,bytes)](../../src/basics/Signatures.sol#L72-L88) uses assembly
	- [INLINE ASM](../../src/basics/Signatures.sol#L80-L84)

../../src/basics/Signatures.sol#L72-L88


## costly-loop
Impact: Informational
Confidence: Medium
 - [ ] ID-21
[GasLab.incrementLoop_EXPENSIVE(uint256)](../../src/basics/GasLab.sol#L31-L35) has costly operations inside a loop:
	- [counter ++](../../src/basics/GasLab.sol#L33)

../../src/basics/GasLab.sol#L31-L35


## dead-code
Impact: Informational
Confidence: Medium
 - [ ] ID-22
[Storage._resetNumber()](../../src/basics/Storage.sol#L109-L111) is never used and should be removed

../../src/basics/Storage.sol#L109-L111


## low-level-calls
Impact: Informational
Confidence: High
 - [ ] ID-23
Low level call in [SecureRefundAuction.withdrawRefund()](../../src/SecureRefundAuction.sol#L50-L59):
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/SecureRefundAuction.sol#L57)

../../src/SecureRefundAuction.sol#L50-L59


 - [ ] ID-24
Low level call in [ReentrancyAttacker.collect()](../../src/ReentrancyAttacker.sol#L25-L30):
	- [(success,None) = address(owner).call{value: address(this).balance}()](../../src/ReentrancyAttacker.sol#L28)

../../src/ReentrancyAttacker.sol#L25-L30


 - [ ] ID-25
Low level call in [VulnerableSignatureReplay.withdrawWithSignature(address,uint256,uint8,bytes32,bytes32)](../../src/VulnerableSignatureReplay.sol#L18-L31):
	- [(success,None) = recipient.call{value: amount}()](../../src/VulnerableSignatureReplay.sol#L29)

../../src/VulnerableSignatureReplay.sol#L18-L31


 - [ ] ID-26
Low level call in [SecureAuction.withdrawRefund()](../../src/SecureAuction.sol#L89-L98):
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/SecureAuction.sol#L96)

../../src/SecureAuction.sol#L89-L98


 - [ ] ID-27
Low level call in [VulnerableTxOrigin.withdrawTo(address)](../../src/VulnerableTxOrigin.sol#L17-L27):
	- [(success,None) = recipient.call{value: amount}()](../../src/VulnerableTxOrigin.sol#L25)

../../src/VulnerableTxOrigin.sol#L17-L27


 - [ ] ID-28
Low level call in [SecureMultisig.execute(uint256)](../../src/SecureMultisig.sol#L59-L69):
	- [(success,None) = proposal.to.call{value: proposal.amount}()](../../src/SecureMultisig.sol#L67)

../../src/SecureMultisig.sol#L59-L69


 - [ ] ID-29
Low level call in [VulnerableMultisig.execute(uint256)](../../src/VulnerableMultisig.sol#L49-L59):
	- [(success,None) = proposal.to.call{value: proposal.amount}()](../../src/VulnerableMultisig.sol#L57)

../../src/VulnerableMultisig.sol#L49-L59


 - [ ] ID-30
Low level call in [VulnerableRefundAuction.bid()](../../src/VulnerableRefundAuction.sol#L12-L26):
	- [(success,None) = address(highestBidder).call{value: highestBid}()](../../src/VulnerableRefundAuction.sol#L19)

../../src/VulnerableRefundAuction.sol#L12-L26


 - [ ] ID-31
Low level call in [Payable.withdraw(uint256)](../../src/basics/Payable.sol#L57-L70):
	- [(ok,None) = address(msg.sender).call{value: _amount}()](../../src/basics/Payable.sol#L68)

../../src/basics/Payable.sol#L57-L70


 - [ ] ID-32
Low level call in [SecureTxOrigin.withdrawTo(address)](../../src/SecureTxOrigin.sol#L16-L26):
	- [(success,None) = recipient.call{value: amount}()](../../src/SecureTxOrigin.sol#L24)

../../src/SecureTxOrigin.sol#L16-L26


 - [ ] ID-33
Low level call in [VulnerableVault.withdraw()](../../src/VulnerableVault.sol#L17-L28):
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/VulnerableVault.sol#L23)

../../src/VulnerableVault.sol#L17-L28


 - [ ] ID-34
Low level call in [TxOriginAttacker.collect()](../../src/TxOriginAttacker.sol#L22-L27):
	- [(success,None) = address(owner).call{value: address(this).balance}()](../../src/TxOriginAttacker.sol#L25)

../../src/TxOriginAttacker.sol#L22-L27


 - [ ] ID-35
Low level call in [Payable.sweepAll()](../../src/basics/Payable.sol#L74-L81):
	- [(ok,None) = address(owner).call{value: bal}()](../../src/basics/Payable.sol#L79)

../../src/basics/Payable.sol#L74-L81


 - [ ] ID-36
Low level call in [SecureSignatureReplay.withdrawWithSignature(address,uint256,uint256,uint8,bytes32,bytes32)](../../src/SecureSignatureReplay.sol#L29-L55):
	- [(success,None) = recipient.call{value: amount}()](../../src/SecureSignatureReplay.sol#L53)

../../src/SecureSignatureReplay.sol#L29-L55


 - [ ] ID-37
Low level call in [SecureVault.withdraw()](../../src/SecureVault.sol#L20-L32):
	- [(success,None) = address(msg.sender).call{value: amount}()](../../src/SecureVault.sol#L30)

../../src/SecureVault.sol#L20-L32


## missing-inheritance
Impact: Informational
Confidence: High
 - [ ] ID-38
[VulnerableRefundAuction](../../src/VulnerableRefundAuction.sol#L6-L27) should inherit from [IAuction](../../src/DosAttacker.sol#L4-L6)

../../src/VulnerableRefundAuction.sol#L6-L27


 - [ ] ID-39
[VulnerableAuction](../../src/VulnerableAuction.sol#L6-L22) should inherit from [IAuction](../../src/DosAttacker.sol#L4-L6)

../../src/VulnerableAuction.sol#L6-L22


 - [ ] ID-40
[SecureRefundAuction](../../src/SecureRefundAuction.sol#L5-L60) should inherit from [IAuction](../../src/DosAttacker.sol#L4-L6)

../../src/SecureRefundAuction.sol#L5-L60


## immutable-states
Impact: Optimization
Confidence: High
 - [ ] ID-41
[Storage.owner](../../src/basics/Storage.sol#L29) should be immutable 

../../src/basics/Storage.sol#L29


