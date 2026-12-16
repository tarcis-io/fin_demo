/**
 * Unit tests for FinLoanMockCore (deterministic seed-by-CPF mock generators).
 * Pure computation — no SObjects/SOQL/DML, so no TestDataFactory is required.
 */
@isTest
private class FinLoanMockCoreTest {

    @isTest
    static void shouldBeDeterministic_WhenSameCpf() {
        String cpf = '123456789';
        Test.startTest();
        List<String> first = FinLoanMockCore.availableProducts(cpf);
        List<String> second = FinLoanMockCore.availableProducts(cpf);
        Test.stopTest();
        Assert.areEqual(first, second, 'Seed-by-CPF must be deterministic for the same CPF');
    }

    @isTest
    static void shouldAcceptAllZerosCpf_WhenAvailableProducts() {
        Test.startTest();
        List<String> products = FinLoanMockCore.availableProducts('000000000000');
        Test.stopTest();
        Assert.isNotNull(products, 'All-zeros CPF must be accepted and return a (possibly empty) list');
    }

    @isTest
    static void shouldVaryProducts_AcrossCpfs() {
        Boolean foundEmpty = false;
        Boolean foundNonEmpty = false;
        Test.startTest();
        for (Integer i = 0; i < 400 && !(foundEmpty && foundNonEmpty); i++) {
            List<String> products = FinLoanMockCore.availableProducts(String.valueOf(i));
            if (products.isEmpty()) {
                foundEmpty = true;
            } else {
                foundNonEmpty = true;
            }
        }
        Test.stopTest();
        Assert.isTrue(foundEmpty, 'Some CPFs should yield no products (sem_oferta path)');
        Assert.isTrue(foundNonEmpty, 'Some CPFs should yield products');
    }

    @isTest
    static void shouldBuildOffer_WithExpectedShape() {
        Test.startTest();
        Map<String, Object> offer = FinLoanMockCore.offerFor('111', FinLoanMockCore.PRODUCT_MARGEM);
        Test.stopTest();
        Assert.areEqual('margem', offer.get('product'), 'Offer product should match the request');
        Assert.isTrue((Decimal) offer.get('amount') > 0, 'Offer amount should be positive');
        Assert.areEqual(72, offer.get('term'), 'Margem term should be 72');
        Assert.isNotNull(offer.get('proposalCode'), 'Offer must carry a proposal code');
    }

    @isTest
    static void shouldBuildLadder_Ascending() {
        Test.startTest();
        List<Map<String, Object>> ladder = FinLoanMockCore.refinLadder('222');
        Test.stopTest();
        Assert.areEqual(4, ladder.size(), 'Ladder should have 4 steps');
        Decimal previous = -1;
        for (Map<String, Object> step : ladder) {
            Decimal troco = (Decimal) step.get('troco');
            Assert.isTrue(troco > previous, 'Ladder troco should ascend step by step');
            previous = troco;
        }
    }

    @isTest
    static void shouldMapStatusByCpfLastDigit_WhenMockStatus() {
        Test.startTest();
        String even = FinLoanMockCore.mockStatus('00000000000');
        String odd = FinLoanMockCore.mockStatus('12345678901');
        Test.stopTest();
        Assert.areEqual('aprovado', even, 'Even CPF last digit should be aprovado');
        Assert.areEqual('recusado', odd, 'Odd CPF last digit should be recusado');
    }

    @isTest
    static void shouldBuildSigningLink_WhenFormalizationLink() {
        Test.startTest();
        String link = FinLoanMockCore.formalizationLink('333', 'margem');
        Test.stopTest();
        Assert.isTrue(
            link.startsWith('https://sign.mock.finloan.example/s/'),
            'Link should be a mock signing URL'
        );
    }

    @isTest
    static void shouldPrefixProposalCode_WhenProposalCodeFor() {
        Test.startTest();
        String code = FinLoanMockCore.proposalCodeFor('444', 'refin');
        Test.stopTest();
        Assert.isTrue(code.startsWith('PRP-REF-'), 'Proposal code should be prefixed PRP-REF-');
    }
}
