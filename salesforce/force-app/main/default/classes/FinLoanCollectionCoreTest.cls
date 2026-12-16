/**
 * Unit tests for FinLoanCollectionCore (deterministic seed-by-CPF mock
 * generators for the collection/renegotiation funnel). Pure computation — no
 * SObjects/SOQL/DML, so no TestDataFactory is required.
 */
@isTest
private class FinLoanCollectionCoreTest {

    @isTest
    static void shouldBeEmDia_WhenLastDigitZero() {
        Test.startTest();
        Integer overdue = FinLoanCollectionCore.overdueInstallments('10');
        Map<String, Object> summary = FinLoanCollectionCore.debtSummary('10');
        Test.stopTest();
        Assert.areEqual(0, overdue, 'CPF ending in 0 should be em dia (0 overdue)');
        Assert.areEqual(false, summary.get('hasDebt'), 'em dia => hasDebt false');
        Assert.isFalse(FinLoanCollectionCore.hasDebt('10'), 'em dia => hasDebt() false');
    }

    @isTest
    static void shouldHaveThreeOverdue_WhenTargetCohort() {
        Test.startTest();
        Integer a = FinLoanCollectionCore.overdueInstallments('15'); // last 5
        Integer b = FinLoanCollectionCore.overdueInstallments('26'); // last 6
        Integer c = FinLoanCollectionCore.overdueInstallments('17'); // last 7
        Test.stopTest();
        Assert.areEqual(3, a, 'CPF ending in 5 should be the 3-overdue target cohort');
        Assert.areEqual(3, b, 'CPF ending in 6 should be the 3-overdue target cohort');
        Assert.areEqual(3, c, 'CPF ending in 7 should be the 3-overdue target cohort');
    }

    @isTest
    static void shouldMapOverdueByLastDigit() {
        Test.startTest();
        Map<Integer, Integer> got = new Map<Integer, Integer>{
            1 => FinLoanCollectionCore.overdueInstallments('11'),
            3 => FinLoanCollectionCore.overdueInstallments('13'),
            8 => FinLoanCollectionCore.overdueInstallments('18')
        };
        Test.stopTest();
        Assert.areEqual(1, got.get(1), 'Last digit 1 => 1 overdue');
        Assert.areEqual(2, got.get(3), 'Last digit 3 => 2 overdue');
        Assert.areEqual(4, got.get(8), 'Last digit 8 => 4 overdue');
    }

    @isTest
    static void shouldBuildDebtSummary_WithShape() {
        Test.startTest();
        Map<String, Object> s = FinLoanCollectionCore.debtSummary('15'); // 3 overdue
        Test.stopTest();
        Assert.areEqual(true, s.get('hasDebt'), '3-overdue CPF should have debt');
        Assert.areEqual(3, s.get('overdueInstallments'), 'Should report 3 overdue installments');
        Assert.isTrue((Decimal) s.get('installmentValue') > 0, 'Installment value should be positive');
        Assert.isTrue((Decimal) s.get('currentAmount') >= (Decimal) s.get('originalAmount'),
            'Current amount (with charges) should be >= original');
        Assert.isTrue((Decimal) s.get('chargesAmount') > 0, 'Charges should be positive for overdue debt');
        Assert.isTrue((Integer) s.get('daysLate') > 0, 'Days late should be positive');
        Assert.isNotNull(s.get('lastDueDate'), 'Last due date should be present');
        Assert.isTrue(((String) s.get('contractCode')).startsWith('CTR-'), 'Contract code prefix');
    }

    @isTest
    static void shouldBeDeterministic_WhenSameCpf() {
        Test.startTest();
        Map<String, Object> first = FinLoanCollectionCore.debtSummary('15');
        Map<String, Object> second = FinLoanCollectionCore.debtSummary('15');
        Test.stopTest();
        Assert.areEqual(first.get('currentAmount'), second.get('currentAmount'),
            'Seed-by-CPF must be deterministic for the same CPF');
    }

    @isTest
    static void shouldAcceptAllZerosCpf() {
        Test.startTest();
        Map<String, Object> s = FinLoanCollectionCore.debtSummary('000000000000');
        Test.stopTest();
        Assert.isNotNull(s, 'All-zeros CPF must be accepted');
        Assert.areEqual(false, s.get('hasDebt'), 'All-zeros (last digit 0) should be em dia');
    }

    @isTest
    static void shouldDiscountSettlement_InRange() {
        Test.startTest();
        Map<String, Object> s = FinLoanCollectionCore.settlement('15');
        Test.stopTest();
        Integer pct = (Integer) s.get('discountPercent');
        Assert.isTrue(pct >= 20 && pct <= 40, 'Settlement discount should be 20..40%');
        Assert.isTrue((Decimal) s.get('settlementAmount') < (Decimal) s.get('currentAmount'),
            'Settlement should be cheaper than the current amount');
        Assert.isTrue((Decimal) s.get('discountAmount') > 0, 'Discount amount should be positive');
        Assert.isNotNull(s.get('paymentArtifact'), 'Settlement should include a payment artifact');
    }

    @isTest
    static void shouldBuildAcordoLadder_Ordered() {
        Test.startTest();
        List<Map<String, Object>> ladder = FinLoanCollectionCore.acordoLadder('15');
        Test.stopTest();
        Assert.areEqual(4, ladder.size(), 'Acordo ladder should have 4 steps');
        Decimal prevEntrada = null;
        Integer prevParcelas = -1;
        Integer prevDiscount = -1;
        for (Map<String, Object> step : ladder) {
            Decimal entrada = (Decimal) step.get('entrada');
            Integer parcelas = (Integer) step.get('numParcelas');
            Integer discount = (Integer) step.get('discountPercent');
            if (prevEntrada != null) {
                Assert.isTrue(entrada < prevEntrada, 'Entrada should descend down the ladder');
                Assert.isTrue(parcelas > prevParcelas, 'Parcelas should ascend down the ladder');
                Assert.isTrue(discount > prevDiscount, 'Discount should ascend down the ladder');
            }
            prevEntrada = entrada;
            prevParcelas = parcelas;
            prevDiscount = discount;
        }
    }

    @isTest
    static void shouldPrefixCodes() {
        Test.startTest();
        String acordo = FinLoanCollectionCore.acordoCodeFor('15');
        String promise = FinLoanCollectionCore.promiseIdFor('15');
        Test.stopTest();
        Assert.isTrue(acordo.startsWith('ACD-'), 'Acordo code prefix ACD-');
        Assert.isTrue(promise.startsWith('PRM-'), 'Promise id prefix PRM-');
    }

    @isTest
    static void shouldBuildPaymentArtifacts() {
        Test.startTest();
        Map<String, Object> pix = FinLoanCollectionCore.paymentArtifact('15', 'pix');
        Map<String, Object> boleto = FinLoanCollectionCore.paymentArtifact('15', 'boleto');
        Test.stopTest();
        Assert.areEqual('pix', pix.get('type'), 'Pix artifact type');
        Assert.isNotNull(pix.get('pixCopiaECola'), 'Pix should carry a copia-e-cola string');
        Assert.areEqual('boleto', boleto.get('type'), 'Boleto artifact type');
        Assert.isNotNull(boleto.get('linhaDigitavel'), 'Boleto should carry a linha digitável');
    }

    @isTest
    static void shouldMapCollectionStatus() {
        Test.startTest();
        String emDia = FinLoanCollectionCore.collectionStatus('10', null);          // last 0
        String emAtraso = FinLoanCollectionCore.collectionStatus('15', null);        // 3 overdue, no acordo
        String quitado = FinLoanCollectionCore.collectionStatus('16', 'ACD-1');      // debt, even last digit
        String ativo = FinLoanCollectionCore.collectionStatus('15', 'ACD-1');        // debt, odd last digit
        String promessa = FinLoanCollectionCore.collectionStatus('15', 'PRM-1');     // promise reference
        Test.stopTest();
        Assert.areEqual('em_dia', emDia, 'No debt => em_dia');
        Assert.areEqual('em_atraso', emAtraso, 'Debt without acordo => em_atraso');
        Assert.areEqual('acordo_quitado', quitado, 'Even last digit with acordo => quitado');
        Assert.areEqual('acordo_ativo', ativo, 'Odd last digit with acordo => ativo');
        Assert.areEqual('promessa_registrada', promessa, 'PRM reference => promessa_registrada');
    }
}
