// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "@onchainid/ClaimIssuer.sol";
import "@trex/registry/implementation/IdentityRegistry.sol";
import "@trex/registry/implementation/IdentityRegistryStorage.sol";
import "@trex/registry/implementation/TrustedIssuersRegistry.sol";
import "@trex/registry/implementation/ClaimTopicsRegistry.sol";

contract ComplianceTest is Test {
    IdentityRegistry public ir;
    IdentityRegistryStorage public irs;
    TrustedIssuersRegistry public tir;
    ClaimTopicsRegistry public ctr;
    ClaimIssuer public issuer;

    address public alice = address(0x123);
    address public admin = address(0x456);

    function setUp() public virtual {
        vm.startPrank(admin);
        
        // Deploy dos componentes T-REX
        tir = new TrustedIssuersRegistry();
        tir.init();
        
        ctr = new ClaimTopicsRegistry();
        ctr.init();
        
        irs = new IdentityRegistryStorage();
        irs.init();
        
        ir = new IdentityRegistry();
        ir.init(address(tir), address(ctr), address(irs));
        
        // Vincular IRS ao IR (IRS precisa saber quem é o IR para autorizar escrituras)
        irs.bindIdentityRegistry(address(ir));
        
        // Deploy do Claim Issuer (OnchainID)
        issuer = new ClaimIssuer(admin);
        
        vm.stopPrank();
    }

    function test_RegisterIssuer() public {
        vm.startPrank(admin);
        
        // Adicionar tópico de claim (ex: 1 para KYC)
        ctr.addClaimTopic(1);
        
        // Adicionar emissor confiável para o tópico 1
        uint256[] memory topics = new uint256[](1);
        topics[0] = 1;
        tir.addTrustedIssuer(IClaimIssuer(address(issuer)), topics);
        
        assertTrue(tir.isTrustedIssuer(address(issuer)));
        assertTrue(tir.hasClaimTopic(address(issuer), 1));
        
        vm.stopPrank();
    }
}
