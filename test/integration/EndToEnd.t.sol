// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "../registry/Compliance.t.sol";
import "../../src/identity/IdentityProxy.sol";
import "@onchainid/interface/IIdentity.sol";

contract EndToEndTest is ComplianceTest {
    IdentityProxy public aliceIdentity;
    uint256 public issuerSignerPk = 0xabc123;
    address public issuerSigner;

    function setUp() public virtual override {
        super.setUp();
        issuerSigner = vm.addr(issuerSignerPk);
        
        // Alice cria sua identidade
        vm.startPrank(alice);
        aliceIdentity = new IdentityProxy(alice);
        vm.stopPrank();

        vm.startPrank(admin);
        // Admin adiciona a chave do assinante ao contrato ClaimIssuer com propósito CLAIM (3)
        issuer.addKey(keccak256(abi.encode(issuerSigner)), 3, 1);
        
        // Adicionar admin como AGENTE no IdentityRegistry
        ir.addAgent(admin);
        
        // Setup dos componentes T-REX
        ctr.addClaimTopic(1);
        uint256[] memory topics = new uint256[](1);
        topics[0] = 1;
        tir.addTrustedIssuer(IClaimIssuer(address(issuer)), topics);
        vm.stopPrank();
    }

    function test_FullFlow_AliceVerified() public {
        // 1. Gerar assinatura do Claim conforme ClaimIssuer.sol
        bytes32 claimData = keccak256(abi.encode("Alice is over 18"));
        bytes32 dataHash = keccak256(abi.encode(address(aliceIdentity), 1, abi.encode(claimData)));
        bytes32 prefixedHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", dataHash));
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerSignerPk, prefixedHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        // 2. Adicionar Claim à identidade da Alice
        vm.startPrank(alice);
        aliceIdentity.addClaim(
            1, // topic
            1, // scheme (ECDSA)
            address(issuer),
            signature,
            abi.encode(claimData),
            "" // uri
        );
        vm.stopPrank();

        // 3. Registrar a Alice no IdentityRegistry vinculando sua wallet à sua Identidade
        vm.startPrank(admin);
        ir.registerIdentity(alice, IIdentity(address(aliceIdentity)), 42); 
        vm.stopPrank();

        // 4. Validar que o IdentityRegistry considera a Alice verificada
        assertTrue(ir.isVerified(alice), "Alice deveria estar verificada");
    }

    function test_FullFlow_UnverifiedUser() public {
        // Bob cria sua identidade mas não recebe claims
        address bob = address(0x999);
        vm.startPrank(bob);
        IdentityProxy bobIdentity = new IdentityProxy(bob);
        vm.stopPrank();

        vm.startPrank(admin);
        ir.registerIdentity(bob, IIdentity(address(bobIdentity)), 42);
        vm.stopPrank();

        assertFalse(ir.isVerified(bob), "Bob nao deveria estar verificado (sem claims)");
    }
}
