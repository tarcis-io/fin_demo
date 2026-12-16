/**
 * Deterministic MOCK core-banking data generator for the Fin Loan TEST APIs.
 *
 * Pure computation: no SObjects, SOQL, DML or callouts. Every value is derived
 * (seeded) from the input key (usually the CPF), so a given CPF always yields
 * the same products/offers within a conversation while different CPFs vary
 * across test scenarios (random-but-reproducible). Any CPF is accepted,
 * including all-zeros (e.g. '000000000000').
 *
 * NOTE: test-only mock. Swap for a real core-banking adapter in production.
 */
public with sharing class FinLoanMockCore {

    public static final String PRODUCT_MARGEM = 'margem';
    public static final String PRODUCT_REFIN = 'refin';
    public static final String PRODUCT_SAQUE = 'saque';

    private static final List<String> ALL_PRODUCTS = new List<String>{
        PRODUCT_MARGEM, PRODUCT_REFIN, PRODUCT_SAQUE
    };
    private static final Long PRIME = 1000000007L;
    private static final Integer REFIN_LADDER_SIZE = 4;
    private static final String HEX = '0123456789abcdef';

    private FinLoanMockCore() {
        // Utility class — not instantiable.
    }

    /**
     * Deterministic non-negative seed derived from a key string (SHA-256 based,
     * so it depends only on documented Apex APIs).
     * @param key any string (e.g. a CPF, or CPF + ':' + product)
     * @return a stable non-negative Long seed
     */
    public static Long seedFor(String key) {
        String base = String.isBlank(key) ? 'seed' : key;
        String hex = EncodingUtil.convertToHex(
            Crypto.generateDigest('SHA-256', Blob.valueOf(base))
        ).substring(0, 12);
        Long hash = 0;
        for (Integer i = 0; i < hex.length(); i++) {
            hash = hash * 16 + HEX.indexOf(hex.substring(i, i + 1));
        }
        return Math.mod(hash, PRIME);
    }

    /**
     * Random-but-reproducible available products for a CPF (seed-by-CPF).
     * May return any subset of {margem, refin, saque}, including the empty list
     * (which drives the sem_oferta path).
     * @param cpf the customer CPF (any value accepted)
     * @return the list of available product keys
     */
    public static List<String> availableProducts(String cpf) {
        Long bits = seedFor(cpf);
        List<String> available = new List<String>();
        for (String product : ALL_PRODUCTS) {
            if (Math.mod(bits, 2L) == 1) {
                available.add(product);
            }
            bits = bits / 2;
        }
        return available;
    }

    /**
     * A mock display name for a CPF.
     * @param cpf the customer CPF
     * @return a deterministic mock full name
     */
    public static String mockName(String cpf) {
        List<String> names = new List<String>{
            'Maria Silva', 'João Souza', 'Ana Oliveira', 'Carlos Pereira',
            'Fernanda Lima', 'Pedro Santos', 'Juliana Costa', 'Marcos Almeida'
        };
        return names[Math.mod(seedFor(cpf), (Long) names.size()).intValue()];
    }

    /**
     * A mock offer for one product, derived from the CPF.
     * @param cpf customer CPF
     * @param product one of margem/refin/saque
     * @return a map describing the offer (amount, installment, term, rates, code)
     */
    public static Map<String, Object> offerFor(String cpf, String product) {
        Long seed = seedFor(cpf + ':' + product);
        Integer term = termFor(product);
        Decimal monthlyRate = rateFor(product);
        Decimal amount = baseAmountFor(product) + Math.mod(seed, 10000L);
        Decimal installment = (amount / term) * (1 + (monthlyRate / 100));
        return new Map<String, Object>{
            'product' => product,
            'amount' => amount.setScale(2),
            'installment' => installment.setScale(2),
            'term' => term,
            'monthlyRate' => monthlyRate,
            'cet' => (monthlyRate * 1.12).setScale(2),
            'proposalCode' => proposalCodeFor(cpf, product)
        };
    }

    /**
     * The deterministic refinancing ladder ("escada") for a CPF.
     * @param cpf customer CPF
     * @return ordered ladder steps (ascending troco)
     */
    public static List<Map<String, Object>> refinLadder(String cpf) {
        Long seed = seedFor(cpf + ':ladder');
        Decimal baseTroco = 500 + Math.mod(seed, 500L);
        List<Map<String, Object>> steps = new List<Map<String, Object>>();
        for (Integer i = 0; i < REFIN_LADDER_SIZE; i++) {
            Decimal troco = (baseTroco * (i + 1)).setScale(2);
            steps.add(new Map<String, Object>{
                'index' => i,
                'troco' => troco,
                'installment' => (troco / 84 * 1.017).setScale(2)
            });
        }
        return steps;
    }

    /**
     * A mock proposal status derived from a proposal code.
     * @param proposalCode the proposal code
     * @return one of em_analise/em_formalizacao/assinado/pago
     */
    public static String mockStatus(String cpf) {
        // MOCK: post-signature outcome controllable by the CPF's last digit —
        // EVEN => aprovado, ODD => recusado (so either can be demoed on demand).
        String digits = (cpf == null) ? '' : cpf.replaceAll('[^0-9]', '');
        if (String.isBlank(digits)) {
            return 'recusado';
        }
        Integer lastDigit = Integer.valueOf(digits.substring(digits.length() - 1));
        return Math.mod(lastDigit, 2) == 0 ? 'aprovado' : 'recusado';
    }

    /**
     * A mock formalization (signing) link for a CPF + product.
     * @param cpf customer CPF
     * @param product the product being formalized
     * @return a deterministic mock signing URL
     */
    public static String formalizationLink(String cpf, String product) {
        String token = EncodingUtil.convertToHex(
            Crypto.generateDigest('SHA1', Blob.valueOf(cpf + ':' + product))
        ).substring(0, 12);
        return 'https://sign.mock.finloan.example/s/' + token;
    }

    /**
     * A mock proposal code for a CPF + product.
     * @param cpf customer CPF
     * @param product the product
     * @return a deterministic mock proposal code
     */
    public static String proposalCodeFor(String cpf, String product) {
        String tag = (product != null && product.length() >= 3) ? product.substring(0, 3) : product;
        return 'PRP-' + tag.toUpperCase() + '-' + String.valueOf(Math.mod(seedFor(cpf + product), 1000000L));
    }

    private static Integer termFor(String product) {
        if (product == PRODUCT_MARGEM) { return 72; }
        if (product == PRODUCT_REFIN) { return 84; }
        return 12;
    }

    private static Decimal rateFor(String product) {
        if (product == PRODUCT_MARGEM) { return 1.75; }
        if (product == PRODUCT_REFIN) { return 1.70; }
        return 2.90;
    }

    private static Decimal baseAmountFor(String product) {
        if (product == PRODUCT_MARGEM) { return 3000; }
        if (product == PRODUCT_REFIN) { return 2000; }
        return 500;
    }
}
