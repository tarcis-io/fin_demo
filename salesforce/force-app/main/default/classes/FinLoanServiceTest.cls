/**
 * Unit tests for FinLoanService (the 7 funnel operations over the mock core).
 * Finds CPFs that yield the required product sets rather than hard-coding hash
 * outputs, so the tests stay valid as the mock evolves.
 */
@isTest
private class FinLoanServiceTest {

    /**
     * Finds a CPF whose mock product availability matches the request.
     * @param mustContain product that must be present (ignored when wantEmpty)
     * @param wantEmpty true to require an empty product set
     * @return a matching CPF, or null if none found in the scan window
     */
    private static String findCpf(String mustContain, Boolean wantEmpty) {
        for (Integer i = 0; i < 500; i++) {
            String cpf = String.valueOf(100000 + i);
            List<String> products = FinLoanMockCore.availableProducts(cpf);
            if (wantEmpty && products.isEmpty()) {
                return cpf;
            }
            if (!wantEmpty && mustContain != null && products.contains(mustContain)) {
                return cpf;
            }
            if (!wantEmpty && mustContain == null && !products.isEmpty()) {
                return cpf;
            }
        }
        return null;
    }

    private static String findCpfWithoutRefin() {
        for (Integer i = 0; i < 500; i++) {
            String cpf = String.valueOf(700000 + i);
            if (!FinLoanMockCore.availableProducts(cpf).contains(FinLoanMockCore.PRODUCT_REFIN)) {
                return cpf;
            }
        }
        return null;
    }

    @isTest
    static void shouldIdentify_WhenValidCpf() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.identify(new Map<String, Object>{ 'cpf' => '12345678900' });
        Test.stopTest();
        Assert.areEqual(true, result.get('isValidCPF'), 'Any CPF should be valid in the mock');
        Assert.isNotNull(result.get('availableProducts'), 'Should include available products');
    }

    @isTest
    static void shouldIdentify_WhenAllZerosCpf() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.identify(new Map<String, Object>{ 'cpf' => '000000000000' });
        Test.stopTest();
        Assert.areEqual(true, result.get('isValidCPF'), 'All-zeros CPF must be accepted');
        Assert.areEqual('000000000000', result.get('cpf'), 'CPF should echo back');
    }

    @isTest
    static void shouldThrow_WhenCpfBlank() {
        Test.startTest();
        try {
            FinLoanService.identify(new Map<String, Object>{ 'cpf' => '' });
            Assert.fail('Expected FinLoanApiException for blank CPF');
        } catch (FinLoanApiException e) {
            Assert.areEqual(400, e.httpStatus, 'Blank CPF should map to HTTP 400');
            Assert.areEqual('missing_param', e.errorCode, 'Blank CPF should be missing_param');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldThrow_WhenCpfLiteralNone() {
        Test.startTest();
        try {
            FinLoanService.identify(new Map<String, Object>{ 'cpf' => 'None' });
            Assert.fail('Expected FinLoanApiException for literal "None"');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Literal "None" must be treated as missing');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldThrow_WhenCpfLiteralNull() {
        Test.startTest();
        try {
            FinLoanService.identify(new Map<String, Object>{ 'cpf' => 'null' });
            Assert.fail('Expected FinLoanApiException for literal "null"');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Literal "null" must be treated as missing');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldReturnOffers_WhenProductsAvailable() {
        String cpf = findCpf(null, false);
        Assert.isNotNull(cpf, 'Should find a CPF with at least one product');
        Test.startTest();
        Map<String, Object> result = FinLoanService.simulate(new Map<String, Object>{ 'cpf' => cpf });
        Test.stopTest();
        Assert.areEqual('fresh', result.get('status'), 'Should be fresh when offers exist');
        Assert.areEqual('OK', result.get('offersOutcome'), 'Outcome should be OK');
        Assert.isTrue(((List<Object>) result.get('offers')).size() > 0, 'Offers should be present');
    }

    @isTest
    static void shouldReturnSemOferta_WhenNoProducts() {
        String cpf = findCpf(null, true);
        Assert.isNotNull(cpf, 'Should find a CPF with no products');
        Test.startTest();
        Map<String, Object> result = FinLoanService.simulate(new Map<String, Object>{ 'cpf' => cpf });
        Test.stopTest();
        Assert.areEqual('sem_oferta', result.get('status'), 'Should be sem_oferta when no products');
        Assert.areEqual(0, ((List<Object>) result.get('offers')).size(), 'Offers should be empty');
    }

    @isTest
    static void shouldAdvanceLadder_WhenRefinAvailable() {
        String cpf = findCpf(FinLoanMockCore.PRODUCT_REFIN, false);
        Assert.isNotNull(cpf, 'Should find a CPF with refin available');
        Test.startTest();
        Map<String, Object> first = FinLoanService.negotiate(new Map<String, Object>{ 'cpf' => cpf });
        Test.stopTest();
        Assert.areEqual('sent', first.get('status'), 'First negotiate should send step 0');
        Assert.areEqual(0, first.get('stepIndex'), 'First step index should be 0');
    }

    @isTest
    static void shouldReturnTop_WhenLadderExhausted() {
        String cpf = findCpf(FinLoanMockCore.PRODUCT_REFIN, false);
        Assert.isNotNull(cpf, 'Should find a CPF with refin available');
        Test.startTest();
        Map<String, Object> result = FinLoanService.negotiate(
            new Map<String, Object>{ 'cpf' => cpf, 'stepIndex' => 3 }
        );
        Test.stopTest();
        Assert.areEqual('top', result.get('status'), 'Past the last step should be top');
        Assert.areEqual(true, result.get('noMore'), 'Top should set noMore=true');
    }

    @isTest
    static void shouldReturnNoLadder_WhenRefinUnavailable() {
        String cpf = findCpfWithoutRefin();
        Assert.isNotNull(cpf, 'Should find a CPF without refin');
        Test.startTest();
        Map<String, Object> result = FinLoanService.negotiate(new Map<String, Object>{ 'cpf' => cpf });
        Test.stopTest();
        Assert.areEqual('no_ladder', result.get('status'), 'No refin should yield no_ladder');
    }

    @isTest
    static void shouldSaveBankData_WhenComplete() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.bankData(new Map<String, Object>{
            'cpf' => '12345678900', 'bankCode' => '001', 'agency' => '1234', 'account' => '567890'
        });
        Test.stopTest();
        Assert.areEqual(true, result.get('success'), 'Complete bank data should succeed');
        Assert.areEqual('••••90', result.get('accountMasked'), 'Account should be masked to last 2 digits');
    }

    @isTest
    static void shouldThrow_WhenBankDataMissingField() {
        Test.startTest();
        try {
            FinLoanService.bankData(new Map<String, Object>{ 'cpf' => '12345678900', 'bankCode' => '001' });
            Assert.fail('Expected missing_param for incomplete bank data');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Missing agency/account should be missing_param');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldFormalize_WhenValidCpf() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.formalize(new Map<String, Object>{ 'cpf' => '12345678900' });
        Test.stopTest();
        Assert.areEqual(true, result.get('ok'), 'Formalize should return ok=true');
        Assert.isTrue(((String) result.get('link')).startsWith('https://'), 'Should return a signing link');
    }

    @isTest
    static void shouldReturnStatus_WhenValid() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.status(new Map<String, Object>{
            'cpf' => '12345678900', 'proposalCode' => 'PRP-MAR-1'
        });
        Test.stopTest();
        Assert.isNotNull(result.get('status'), 'Status should be present');
        Assert.isNotNull(result.get('statusSummary'), 'Summary should be present');
    }

    @isTest
    static void shouldThrow_WhenStatusMissingProposal() {
        Test.startTest();
        try {
            FinLoanService.status(new Map<String, Object>{ 'cpf' => '12345678900' });
            Assert.fail('Expected missing_param when proposalCode is missing');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Missing proposalCode should be missing_param');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldSaveFollowup_WhenValid() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.followup(new Map<String, Object>{
            'cpf' => '12345678900', 'stage' => 'simulacao', 'status' => 'ativo'
        });
        Test.stopTest();
        Assert.areEqual(true, result.get('saved'), 'Followup should save');
        Assert.areEqual('simulacao', result.get('stage'), 'Stage should echo back');
    }

    // ─── Collection / renegotiation operations ──────────────────────────────

    @isTest
    static void shouldReturnDebtStatus_WhenThreeOverdue() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.debtStatus(new Map<String, Object>{ 'cpf' => '15' });
        Test.stopTest();
        Assert.areEqual(true, result.get('hasDebt'), 'CPF ending in 5 should have debt');
        Assert.areEqual(3, result.get('overdueInstallments'), 'Should report 3 overdue installments');
        Assert.isNotNull(result.get('name'), 'Debt status should carry a name for the greeting');
        Assert.isNotNull(result.get('currentAmount'), 'Debt status should carry the current amount');
    }

    @isTest
    static void shouldReturnEmDia_WhenDebtStatusNoDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.debtStatus(new Map<String, Object>{ 'cpf' => '10' });
        Test.stopTest();
        Assert.areEqual(false, result.get('hasDebt'), 'CPF ending in 0 should be em dia');
    }

    @isTest
    static void shouldThrow_WhenDebtStatusBlankCpf() {
        Test.startTest();
        try {
            FinLoanService.debtStatus(new Map<String, Object>{ 'cpf' => '' });
            Assert.fail('Expected missing_param for blank CPF');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Blank CPF should be missing_param');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldOfferSettlement_WhenDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.simulateSettlement(new Map<String, Object>{ 'cpf' => '15' });
        Test.stopTest();
        Assert.areEqual('OK', result.get('outcome'), 'Settlement should be OK when there is debt');
        Assert.isNotNull(result.get('settlementAmount'), 'Should carry a settlement amount');
    }

    @isTest
    static void shouldReturnSemDebito_WhenSettlementNoDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.simulateSettlement(new Map<String, Object>{ 'cpf' => '10' });
        Test.stopTest();
        Assert.areEqual('SEM_DEBITO', result.get('outcome'), 'No debt should yield SEM_DEBITO');
        Assert.areEqual(false, result.get('hasDebt'), 'hasDebt should be false');
    }

    @isTest
    static void shouldAdvanceAcordo_WhenDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.negotiateAcordo(new Map<String, Object>{ 'cpf' => '15' });
        Test.stopTest();
        Assert.areEqual('sent', result.get('status'), 'First acordo step should be sent');
        Assert.areEqual(0, result.get('stepIndex'), 'First step index should be 0');
        Assert.isNotNull(result.get('valorParcela'), 'Step should carry the installment value');
    }

    @isTest
    static void shouldReturnTopAcordo_WhenExhausted() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.negotiateAcordo(
            new Map<String, Object>{ 'cpf' => '15', 'stepIndex' => 3 }
        );
        Test.stopTest();
        Assert.areEqual('top', result.get('status'), 'Past the last step should be top');
        Assert.areEqual(true, result.get('noMore'), 'Top should set noMore=true');
    }

    @isTest
    static void shouldReturnNoAcordo_WhenNoDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.negotiateAcordo(new Map<String, Object>{ 'cpf' => '10' });
        Test.stopTest();
        Assert.areEqual('no_acordo', result.get('status'), 'No debt should yield no_acordo');
    }

    @isTest
    static void shouldFormalizeAvista_WhenDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.formalizeAcordo(
            new Map<String, Object>{ 'cpf' => '15', 'option' => 'avista' }
        );
        Test.stopTest();
        Assert.areEqual(true, result.get('ok'), 'À-vista formalization should be ok');
        Assert.areEqual('avista', result.get('option'), 'Option should echo avista');
        Assert.isTrue(((String) result.get('acordoCode')).startsWith('ACD-'), 'Should carry an acordo code');
        Assert.isNotNull(result.get('paymentArtifact'), 'Should carry a payment artifact');
    }

    @isTest
    static void shouldFormalizeParcelado_WhenDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.formalizeAcordo(
            new Map<String, Object>{ 'cpf' => '15', 'option' => 'parcelado', 'stepIndex' => 1 }
        );
        Test.stopTest();
        Assert.areEqual('parcelado', result.get('option'), 'Option should echo parcelado');
        Assert.isNotNull(result.get('plan'), 'Parcelado should carry the chosen plan step');
    }

    @isTest
    static void shouldFormalizePromessa_WhenDateProvided() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.formalizeAcordo(
            new Map<String, Object>{ 'cpf' => '15', 'option' => 'promessa', 'promiseDate' => '20/12/2026' }
        );
        Test.stopTest();
        Assert.areEqual('PROMESSA', result.get('outcome'), 'Promessa outcome');
        Assert.isTrue(((String) result.get('promiseId')).startsWith('PRM-'), 'Should carry a promise id');
    }

    @isTest
    static void shouldThrow_WhenPromessaMissingDate() {
        Test.startTest();
        try {
            FinLoanService.formalizeAcordo(new Map<String, Object>{ 'cpf' => '15', 'option' => 'promessa' });
            Assert.fail('Expected missing_param when promiseDate is missing');
        } catch (FinLoanApiException e) {
            Assert.areEqual('missing_param', e.errorCode, 'Missing promiseDate should be missing_param');
        }
        Test.stopTest();
    }

    @isTest
    static void shouldReturnSemDebito_WhenFormalizeNoDebt() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.formalizeAcordo(
            new Map<String, Object>{ 'cpf' => '10', 'option' => 'avista' }
        );
        Test.stopTest();
        Assert.areEqual(false, result.get('ok'), 'No debt should not be formalizable');
        Assert.areEqual('SEM_DEBITO', result.get('outcome'), 'No debt => SEM_DEBITO');
    }

    @isTest
    static void shouldReturnCollectionStatus_ByState() {
        Test.startTest();
        Map<String, Object> atraso = FinLoanService.collectionStatus(new Map<String, Object>{ 'cpf' => '15' });
        Map<String, Object> ativo = FinLoanService.collectionStatus(
            new Map<String, Object>{ 'cpf' => '15', 'acordoCode' => 'ACD-1' }
        );
        Test.stopTest();
        Assert.areEqual('em_atraso', atraso.get('status'), 'Debt without acordo => em_atraso');
        Assert.areEqual('acordo_ativo', ativo.get('status'), 'Odd last digit with acordo => acordo_ativo');
        Assert.isNotNull(ativo.get('statusSummary'), 'Status should carry a summary');
    }

    @isTest
    static void shouldSaveCollectionFollowup_WhenValid() {
        Test.startTest();
        Map<String, Object> result = FinLoanService.collectionFollowup(
            new Map<String, Object>{ 'cpf' => '15', 'stage' => 'diagnostico' }
        );
        Test.stopTest();
        Assert.areEqual(true, result.get('saved'), 'Collection followup should save');
        Assert.areEqual('diagnostico', result.get('stage'), 'Stage should echo back');
        Assert.areEqual('em_negociacao', result.get('status'), 'Default status should be em_negociacao');
    }
}
