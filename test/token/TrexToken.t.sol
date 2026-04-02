// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "../integration/EndToEnd.t.sol";
import "@trex/token/Token.sol";
import "@trex/compliance/modular/ModularCompliance.sol";

contract TrexTokenTest is EndToEndTest {
    Token public token;
    ModularCompliance public compliance;

    function setUp() public virtual override {
        super.setUp();

        vm.startPrank(admin);
        
        // 2. Deploy do 'Token'
        token = new Token();
        
        // 3. Deploy e inicialização do 'ModularCompliance'
        compliance = new ModularCompliance();
        compliance.init();

        // 4. Inicializar o Token com o 'IdentityRegistry' existente e o novo 'ModularCompliance'
        token.init(
            address(ir),
            address(compliance),
            "T-REX Token",
            "TREX",
            18,
            address(0) // onchainID (opcional)
        );

        // Vincular o token à conformidade modular
        compliance.bindToken(address(token));

        // Dar papel de AGENTE ao admin no Token para minting
        token.addAgent(admin);

        // Unpause token para permitir transferências (o Token.init() o deixa pausado por padrão)
        token.unpause();

        vm.stopPrank();

        // Verificar Alice para que ela possa receber o mint inicial
        _verifyUser(alice, "Alice is over 18");
    }

    function _verifyUser(address user, string memory claimString) internal {
        // Obter a identidade do usuário (se não existir, criar uma)
        // No EndToEndTest, aliceIdentity já está criada.
        IIdentity identity;
        if (user == alice) {
            identity = IIdentity(address(aliceIdentity));
        } else {
            vm.startPrank(user);
            identity = IIdentity(address(new IdentityProxy(user)));
            vm.stopPrank();
        }

        // Gerar assinatura do Claim
        bytes32 claimData = keccak256(abi.encode(claimString));
        bytes32 dataHash = keccak256(abi.encode(address(identity), 1, abi.encode(claimData)));
        bytes32 prefixedHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", dataHash));
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(issuerSignerPk, prefixedHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        // Adicionar Claim à identidade
        vm.startPrank(user);
        IdentityProxy(address(identity)).addClaim(
            1, // topic
            1, // scheme (ECDSA)
            address(issuer),
            signature,
            abi.encode(claimData),
            "" // uri
        );
        vm.stopPrank();

        // Registrar no IdentityRegistry
        vm.startPrank(admin);
        ir.registerIdentity(user, identity, 42); 
        vm.stopPrank();

        assertTrue(ir.isVerified(user), "Usuario deveria estar verificado");
    }

    function test_Transfer_Fail_UnverifiedBob() public {
        // Mint para Alice (já verificada no setUp)
        vm.startPrank(admin);
        token.mint(alice, 1000e18);
        vm.stopPrank();

        // 5. Validar que uma transferência de Alice para Bob FALHA se Bob não estiver verificado.
        address bob = address(0x999);
        
        vm.startPrank(alice);
        vm.expectRevert("Transfer not possible");
        token.transfer(bob, 500e18);
        vm.stopPrank();
    }

    function test_Transfer_Success_VerifiedBob() public {
        // Mint para Alice (já verificada no setUp)
        vm.startPrank(admin);
        token.mint(alice, 1000e18);
        vm.stopPrank();

        // 6. Validar que uma transferência de Alice para Bob SUCEDE após Bob receber o Claim e ser registrado.
        address bob = address(0x999);
        
        // Verificar Bob
        _verifyUser(bob, "Bob is over 18");

        // Transferência Alice -> Bob
        vm.startPrank(alice);
        token.transfer(bob, 500e18);
        vm.stopPrank();

        assertEq(token.balanceOf(bob), 500e18);
        assertEq(token.balanceOf(alice), 500e18);
    }
}
