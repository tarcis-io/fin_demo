/**
 * Deterministic MOCK collection/renegotiation data generator for the Fin Loan
 * TEST APIs (debt recovery for overdue loans).
 *
 * Pure computation: no SObjects, SOQL, DML or callouts. Every value is derived
 * (seeded) from the CPF, so a given CPF always yields the same debt/acordo
 * within a conversation while different CPFs vary across scenarios
 * (random-but-reproducible). Any CPF is accepted, including all-zeros.
 *
 * DEMO-CONTROLLABLE by the CPF's LAST DIGIT (so any cohort can be demoed):
 *   0        -> em dia (no debt)
 *   1, 2     -> 1 parcela em atraso
 *   3, 4     -> 2 parcelas em atraso
 *   5, 6, 7  -> 3 parcelas em atraso  (the TARGET cohort of this agent)
 *   8, 9     -> 4 parcelas em atraso
 *
 * NOTE: test-only mock. Swap for a real collection/core-banking adapter in
 * production. Amounts are mock values in realistic response shapes.
 */
public with sharing class FinLoanCollectionCore {

    public static final String STATUS_EM_DIA = 'em_dia';
    public static final String STATUS_EM_ATRASO = 'em_atraso';
    public static final String STATUS_ACORDO_ATIVO = 'acordo_ativo';
    public static final String STATUS_ACORDO_QUITADO = 'acordo_quitado';
    public static final String STATUS_PROMESSA = 'promessa_registrada';

    private static final Integer ACORDO_LADDER_SIZE = 4;
    // Installment counts per acordo ladder step (bank-anchor -> customer-friendly).
    private static final List<Integer> LADDER_PARCELAS = new List<Integer>{ 3, 6, 9, 12 };

    private FinLoanCollectionCore() {
        // Utility class — not instantiable.
    }

    /**
     * Number of overdue installments for a CPF (demo-controllable by last digit).
     * @param cpf the customer CPF (any value accepted)
     * @return 0 (em dia) through 4 overdue installments
     */
    public static Integer overdueInstallments(String cpf) {
        Integer d = lastDigit(cpf);
        if (d < 0 || d == 0) { return 0; }
        if (d <= 2) { return 1; }
        if (d <= 4) { return 2; }
        if (d <= 7) { return 3; }
        return 4;
    }

    /**
     * Whether the CPF has any overdue installments.
     * @param cpf the customer CPF
     * @return true when at least one installment is overdue
     */
    public static Boolean hasDebt(String cpf) {
        return overdueInstallments(cpf) > 0;
    }

    /**
     * The full (mock) debt picture for a CPF.
     * @param cpf the customer CPF
     * @return map with contractCode, overdueInstallments, installmentValue,
     *         originalAmount, chargesAmount, currentAmount, daysLate, lastDueDate
     */
    public static Map<String, Object> debtSummary(String cpf) {
        Integer overdue = overdueInstallments(cpf);
        if (overdue == 0) {
            return new Map<String, Object>{
                'hasDebt' => false,
                'contractCode' => contractCode(cpf),
                'overdueInstallments' => 0,
                'installmentValue' => (Decimal) 0,
                'originalAmount' => (Decimal) 0,
                'chargesAmount' => (Decimal) 0,
                'currentAmount' => (Decimal) 0,
                'daysLate' => 0,
                'lastDueDate' => null
            };
        }
        Long seed = FinLoanMockCore.seedFor(cpf + ':debt');
        Decimal installment = Decimal.valueOf(200 + Math.mod(seed, 801L)).setScale(2);
        Decimal originalAmount = (installment * overdue).setScale(2);
        Integer daysLate = (30 * overdue) + Math.mod(seed, 30L).intValue();
        Decimal multa = (originalAmount * 0.02).setScale(2);            // 2% (CDC cap)
        Decimal juros = (originalAmount * 0.01 * daysLate / 30).setScale(2); // ~1% a.m. mora
        Decimal chargesAmount = (multa + juros).setScale(2);
        Decimal currentAmount = (originalAmount + chargesAmount).setScale(2);
        return new Map<String, Object>{
            'hasDebt' => true,
            'contractCode' => contractCode(cpf),
            'overdueInstallments' => overdue,
            'installmentValue' => installment,
            'originalAmount' => originalAmount,
            'chargesAmount' => chargesAmount,
            'currentAmount' => currentAmount,
            'daysLate' => daysLate,
            'lastDueDate' => formatDate(Date.today().addDays(-daysLate))
        };
    }

    /**
     * A single-payment settlement offer (à vista) with a mock discount.
     * @param cpf the customer CPF
     * @return map with currentAmount, discountPercent, discountAmount,
     *         settlementAmount, paymentArtifact (Pix), validUntil
     */
    public static Map<String, Object> settlement(String cpf) {
        Decimal currentAmount = (Decimal) debtSummary(cpf).get('currentAmount');
        Integer discountPercent = 20 + Math.mod(FinLoanMockCore.seedFor(cpf + ':settle'), 21L).intValue(); // 20..40
        Decimal discountAmount = (currentAmount * discountPercent / 100).setScale(2);
        Decimal settlementAmount = (currentAmount - discountAmount).setScale(2);
        return new Map<String, Object>{
            'currentAmount' => currentAmount,
            'discountPercent' => discountPercent,
            'discountAmount' => discountAmount,
            'settlementAmount' => settlementAmount,
            'paymentArtifact' => paymentArtifact(cpf, 'pix'),
            'validUntil' => formatDate(Date.today().addDays(3))
        };
    }

    /**
     * The deterministic acordo (installment-plan) ladder for a CPF, ordered
     * bank-anchor (step 0: higher entrada, fewer parcelas, smaller discount) ->
     * customer-friendly (last step: lower entrada, more parcelas, bigger discount).
     * @param cpf the customer CPF
     * @return ordered ladder steps
     */
    public static List<Map<String, Object>> acordoLadder(String cpf) {
        Decimal currentAmount = (Decimal) debtSummary(cpf).get('currentAmount');
        List<Map<String, Object>> steps = new List<Map<String, Object>>();
        for (Integer i = 0; i < ACORDO_LADDER_SIZE; i++) {
            Integer entradaPct = 50 - (i * 10);        // 50,40,30,20
            Integer numParcelas = LADDER_PARCELAS[i];  // 3,6,9,12
            Integer discountPct = 10 + (i * 5);        // 10,15,20,25
            Decimal afterDiscount = (currentAmount * (100 - discountPct) / 100).setScale(2);
            Decimal entrada = (currentAmount * entradaPct / 100).setScale(2);
            Decimal remaining = afterDiscount - entrada;
            if (remaining < 0) { remaining = 0; }
            Decimal valorParcela = (remaining / numParcelas).setScale(2);
            Decimal totalAcordo = (entrada + (valorParcela * numParcelas)).setScale(2);
            steps.add(new Map<String, Object>{
                'index' => i,
                'entrada' => entrada,
                'numParcelas' => numParcelas,
                'valorParcela' => valorParcela,
                'totalAcordo' => totalAcordo,
                'discountPercent' => discountPct
            });
        }
        return steps;
    }

    /**
     * A mock payment artifact (Pix copia-e-cola or boleto) for a CPF.
     * @param cpf the customer CPF
     * @param kind 'pix' or 'boleto'
     * @return map describing the payment artifact
     */
    public static Map<String, Object> paymentArtifact(String cpf, String kind) {
        String token = EncodingUtil.convertToHex(
            Crypto.generateDigest('SHA1', Blob.valueOf(cpf + ':' + kind))
        ).substring(0, 16);
        if (kind == 'boleto') {
            return new Map<String, Object>{
                'type' => 'boleto',
                'linhaDigitavel' => digitable(token),
                'link' => 'https://pay.mock.finloan.example/boleto/' + token
            };
        }
        return new Map<String, Object>{
            'type' => 'pix',
            'pixCopiaECola' => '00020126BR.MOCK.FINLOAN' + token.toUpperCase() + '5204000053039865802BR',
            'link' => 'https://pay.mock.finloan.example/pix/' + token
        };
    }

    /**
     * A mock contract code for a CPF.
     * @param cpf the customer CPF
     * @return deterministic mock contract code
     */
    public static String contractCode(String cpf) {
        return 'CTR-' + String.valueOf(Math.mod(FinLoanMockCore.seedFor(cpf + ':contract'), 1000000L));
    }

    /**
     * A mock acordo code for a CPF.
     * @param cpf the customer CPF
     * @return deterministic mock acordo code (prefix ACD-)
     */
    public static String acordoCodeFor(String cpf) {
        return 'ACD-' + String.valueOf(Math.mod(FinLoanMockCore.seedFor(cpf + ':acordo'), 1000000L));
    }

    /**
     * A mock promise-to-pay id for a CPF.
     * @param cpf the customer CPF
     * @return deterministic mock promise id (prefix PRM-)
     */
    public static String promiseIdFor(String cpf) {
        return 'PRM-' + String.valueOf(Math.mod(FinLoanMockCore.seedFor(cpf + ':promessa'), 1000000L));
    }

    /**
     * The (mock) collection status — golden-rule source of truth. Never claim a
     * debt is regularized/quitado without consulting this.
     * @param cpf the customer CPF
     * @param acordoCode an acordo/promise reference (optional)
     * @return one of em_dia / em_atraso / acordo_ativo / acordo_quitado / promessa_registrada
     */
    public static String collectionStatus(String cpf, String acordoCode) {
        if (!hasDebt(cpf)) { return STATUS_EM_DIA; }
        if (String.isBlank(acordoCode)) { return STATUS_EM_ATRASO; }
        if (acordoCode.startsWith('PRM')) { return STATUS_PROMESSA; }
        // Acordo closed: demo-controllable by CPF last digit (even => quitado).
        Integer d = lastDigit(cpf);
        return (d >= 0 && Math.mod(d, 2) == 0) ? STATUS_ACORDO_QUITADO : STATUS_ACORDO_ATIVO;
    }

    // ─── Helpers ──────────────────────────────────────────────────────────

    private static Integer lastDigit(String cpf) {
        String digits = (cpf == null) ? '' : cpf.replaceAll('[^0-9]', '');
        if (String.isBlank(digits)) { return -1; }
        return Integer.valueOf(digits.substring(digits.length() - 1));
    }

    private static String formatDate(Date d) {
        Datetime dt = Datetime.newInstance(d.year(), d.month(), d.day(), 0, 0, 0);
        return dt.format('dd/MM/yyyy');
    }

    private static String digitable(String token) {
        // A mock boleto "linha digitável" shape (not a real/valid one).
        String n = String.valueOf(Math.abs(token.hashCode()));
        while (n.length() < 10) { n = n + n; }
        return '23793.' + n.substring(0, 5) + ' ' + n.substring(5, 10) + '.000000 00000.000000 1 00000000000000';
    }
}
