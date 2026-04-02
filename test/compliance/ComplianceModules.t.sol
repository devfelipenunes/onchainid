// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "../token/TrexToken.t.sol";
import "@trex/compliance/modular/modules/CountryAllowModule.sol";

contract ComplianceModulesTest is TrexTokenTest {
    CountryAllowModule public countryModule;

    function setUp() public override {
        super.setUp();
        
        vm.startPrank(admin);
        // 2. Realizar o deploy do 'CountryAllowModule'
        countryModule = new CountryAllowModule();
        countryModule.initialize();

        // 3. No 'ModularCompliance' vinculado ao token, adicionar o módulo
        compliance.addModule(address(countryModule));

        // 4. Configurar o módulo para permitir o código de país 76 (Brasil)
        // Note: we use callModuleFunction because addAllowedCountry is protected by onlyComplianceCall
        compliance.callModuleFunction(
            abi.encodeWithSelector(CountryAllowModule.addAllowedCountry.selector, 76),
            address(countryModule)
        );
        vm.stopPrank();
    }

    function test_Compliance() public {
        // 5. Alice já tem um claim de país 76 (Brasil)? Se não, emita um claim para ela com esse valor.
        // Initially, TrexTokenTest verifies Alice with country 42.
        assertEq(ir.investorCountry(alice), 42);

        // Update Alice to country 76 (Brasil)
        vm.startPrank(admin);
        ir.updateCountry(alice, 76);
        vm.stopPrank();
        assertEq(ir.investorCountry(alice), 76);

        // Setup Bob
        address bob = address(0xB0B);
        vm.startPrank(bob);
        IdentityProxy bobIdentity = new IdentityProxy(bob);
        vm.stopPrank();

        // Register Bob with country 42 (not allowed)
        vm.startPrank(admin);
        ir.registerIdentity(bob, IIdentity(address(bobIdentity)), 42);
        
        // Mint tokens to Alice
        token.mint(alice, 100);
        vm.stopPrank();

        // Verify Bob so isVerified(bob) returns true (but country is still 42)
        _verifyUser(bob, bobIdentity, "Bob is verified");
        assertTrue(ir.isVerified(bob), "Bob should be verified");

        // 6. Tentar transferir para Bob. Deve falhar inicialmente pois o Bob não tem o claim de país 76.
        vm.startPrank(alice);
        vm.expectRevert("Transfer not possible");
        token.transfer(bob, 10);
        vm.stopPrank();

        // 7. Emitir o claim de país 76 para o Bob.
        // (In T-REX, this is updating the country in the Identity Registry)
        vm.startPrank(admin);
        ir.updateCountry(bob, 76);
        vm.stopPrank();
        assertEq(ir.investorCountry(bob), 76);

        // 8. Validar que a transferência agora sucede.
        vm.startPrank(alice);
        token.transfer(bob, 10);
        vm.stopPrank();

        assertEq(token.balanceOf(bob), 10);
        assertEq(token.balanceOf(alice), 90);
    }

    // Helper to verify a user (add claim)
    function _verifyUser(address user, IdentityProxy identity, string memory claimString) internal {
        bytes32 claimData = keccak256(abi.encode(claimString));
        bytes32 dataHash = keccak256(abi.encode(address(identity), 1, abi.encode(claimData)));
        bytes32 prefixedHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", dataHash));
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerSignerPk, prefixedHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.startPrank(user);
        identity.addClaim(1, 1, address(issuer), signature, abi.encode(claimData), "");
        vm.stopPrank();
    }
}
