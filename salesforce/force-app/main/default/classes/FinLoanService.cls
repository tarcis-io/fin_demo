/**
 * Business/orchestration layer for the Fin Loan MOCK test APIs.
 *
 * Thin, stateless methods — one per funnel operation — that validate the request
 * map, call the deterministic FinLoanMockCore, and return a response map. The
 * REST layer (FinLoanRestV1) renders these maps as JSON. Client/validation
 * errors are raised as FinLoanApiException (HTTP status + machine code).
 *
 * MOCK/TEST: any non-blank CPF is accepted (isValidCPF always true); required
 * fields are still enforced (blank/null/"None" => missing_param). Swap for a
 * real core-banking adapter in production.
 */
public with sharing class FinLoanService {

    /**
     * Identify a customer and load product eligibility (mock).
     * @param body request map (requires `cpf`)
     * @return identity + eligibility + available products
     */
    public static Map<String, Object> identify(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        List<String> products = FinLoanMockCore.availableProducts(cpf);
        return new Map<String, Object>{
            'isValidCPF' => true,
            'cpf' => cpf,
            'name' => FinLoanMockCore.mockName(cpf),
            'lastDigits' => cpf.length() >= 3 ? cpf.right(3) : cpf,
            'eligibility' => new Map<String, Object>{
                'margem' => products.contains(FinLoanMockCore.PRODUCT_MARGEM),
                'refin' => products.contains(FinLoanMockCore.PRODUCT_REFIN),
                'saque' => products.contains(FinLoanMockCore.PRODUCT_SAQUE)
            },
            'availableProducts' => products,
            'hasRegistration' => true,
            'bankOnFile' => Math.mod(FinLoanMockCore.seedFor(cpf), 2L) == 0
        };
    }

    /**
     * Simulate and return ordered offers for the available products (mock).
     * @param body request map (requires `cpf`; optional `products` list filter)
     * @return status + offersOutcome + offers + refinLadderAvailable
     */
    public static Map<String, Object> simulate(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        List<String> available = FinLoanMockCore.availableProducts(cpf);
        List<String> requested = toStringList(body.get('products'));
        List<Object> offers = new List<Object>();
        for (String product : available) {
            if (requested.isEmpty() || requested.contains(product)) {
                offers.add(FinLoanMockCore.offerFor(cpf, product));
            }
        }
        Boolean hasOffers = !offers.isEmpty();
        return new Map<String, Object>{
            'status' => hasOffers ? 'fresh' : 'sem_oferta',
            'offersOutcome' => hasOffers ? 'OK' : 'SEM_OFERTA',
            'offers' => offers,
            'refinLadderAvailable' => available.contains(FinLoanMockCore.PRODUCT_REFIN)
        };
    }

    /**
     * Advance one step on the refinancing ladder (mock).
     * @param body request map (requires `cpf`; optional `stepIndex` = current step)
     * @return next ladder step, or status no_ladder/top at the boundaries
     */
    public static Map<String, Object> negotiate(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        if (!FinLoanMockCore.availableProducts(cpf).contains(FinLoanMockCore.PRODUCT_REFIN)) {
            return new Map<String, Object>{ 'status' => 'no_ladder', 'noMore' => true };
        }
        List<Map<String, Object>> ladder = FinLoanMockCore.refinLadder(cpf);
        Integer next = toInteger(body.get('stepIndex'), -1) + 1;
        if (next >= ladder.size()) {
            Map<String, Object> topStep = ladder[ladder.size() - 1];
            return new Map<String, Object>{
                'status' => 'top',
                'noMore' => true,
                'stepIndex' => ladder.size() - 1,
                'currentTroco' => topStep.get('troco'),
                'currentInstallment' => topStep.get('installment')
            };
        }
        Map<String, Object> step = ladder[next];
        return new Map<String, Object>{
            'status' => 'sent',
            'noMore' => next == ladder.size() - 1,
            'stepIndex' => next,
            'currentTroco' => step.get('troco'),
            'currentInstallment' => step.get('installment')
        };
    }

    /**
     * Validate and store the customer's bank data (mock).
     * @param body request map (requires `cpf`, `bankCode`, `agency`, `account`)
     * @return success + masked account
     */
    public static Map<String, Object> bankData(Map<String, Object> body) {
        requireString(body, 'cpf');
        String bankCode = requireString(body, 'bankCode');
        String agency = requireString(body, 'agency');
        String account = requireString(body, 'account');
        return new Map<String, Object>{
            'success' => true,
            'hasRegistration' => true,
            'bankCode' => bankCode,
            'agency' => agency,
            'accountMasked' => maskTail(account)
        };
    }

    /**
     * Arm formalization and return a synchronous signing link (mock).
     * @param body request map (requires `cpf`; optional `product`)
     * @return ok + outcome + signing link
     */
    public static Map<String, Object> formalize(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        String product = optionalString(body, 'product', 'todos');
        return new Map<String, Object>{
            'ok' => true,
            'outcome' => 'OK',
            'link' => FinLoanMockCore.formalizationLink(cpf, product),
            'customerMessage' => 'Seu link de assinatura está pronto. É rápido e seguro.',
            'linkCount' => 1
        };
    }

    /**
     * Return the (mock) proposal status — the golden-rule source of truth.
     * @param body request map (requires `cpf` and `proposalCode`)
     * @return status + summary + customer message
     */
    public static Map<String, Object> status(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        String proposalCode = requireString(body, 'proposalCode');
        String state = FinLoanMockCore.mockStatus(cpf);
        return new Map<String, Object>{
            'status' => state,
            'proposalCode' => proposalCode,
            'statusSummary' => summaryFor(state),
            'message' => messageFor(state)
        };
    }

    /**
     * Persist the follow-up journey state (mock).
     * @param body request map (requires `cpf`; optional `stage`, `status`)
     * @return saved confirmation echoing stage/status
     */
    public static Map<String, Object> followup(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        return new Map<String, Object>{
            'saved' => true,
            'cpf' => cpf,
            'stage' => optionalString(body, 'stage', null),
            'status' => optionalString(body, 'status', 'ativo')
        };
    }

    // ─── Collection / renegotiation operations ──────────────────────────────

    /**
     * Diagnose a customer's overdue debt (mock) — the entry point of the
     * collection journey. Also carries name/lastDigits for a warm greeting.
     * @param body request map (requires `cpf`)
     * @return identity + full debt picture (or hasDebt=false when em dia)
     */
    public static Map<String, Object> debtStatus(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        Map<String, Object> result = FinLoanCollectionCore.debtSummary(cpf);
        result.put('cpf', cpf);
        result.put('name', FinLoanMockCore.mockName(cpf));
        result.put('lastDigits', cpf.length() >= 3 ? cpf.right(3) : cpf);
        return result;
    }

    /**
     * Offer a single-payment settlement (à vista) with a mock discount.
     * @param body request map (requires `cpf`)
     * @return settlement offer, or SEM_DEBITO when the customer is em dia
     */
    public static Map<String, Object> simulateSettlement(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        if (!FinLoanCollectionCore.hasDebt(cpf)) {
            return new Map<String, Object>{
                'outcome' => 'SEM_DEBITO',
                'hasDebt' => false,
                'message' => 'Boa notícia: não há parcelas em aberto no seu contrato. Você está em dia!'
            };
        }
        Map<String, Object> result = FinLoanCollectionCore.settlement(cpf);
        result.put('outcome', 'OK');
        return result;
    }

    /**
     * Advance one step on the acordo (installment-plan) ladder (mock).
     * @param body request map (requires `cpf`; optional `stepIndex` = current step)
     * @return next acordo step, or status no_acordo/top at the boundaries
     */
    public static Map<String, Object> negotiateAcordo(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        if (!FinLoanCollectionCore.hasDebt(cpf)) {
            return new Map<String, Object>{ 'status' => 'no_acordo', 'noMore' => true };
        }
        List<Map<String, Object>> ladder = FinLoanCollectionCore.acordoLadder(cpf);
        Integer next = toInteger(body.get('stepIndex'), -1) + 1;
        if (next >= ladder.size()) {
            return acordoStepResponse('top', true, ladder[ladder.size() - 1]);
        }
        return acordoStepResponse('sent', next == ladder.size() - 1, ladder[next]);
    }

    /**
     * Formalize the chosen resolution: à vista (settlement), parcelado (acordo),
     * or promessa de pagamento. Returns the acordo reference + payment artifact.
     * @param body request map (requires `cpf`; `option` = avista|parcelado|promessa;
     *        optional `stepIndex` for parcelado, `promiseDate` for promessa)
     * @return formalization result (ok, outcome, acordoCode/promiseId, artifact)
     */
    public static Map<String, Object> formalizeAcordo(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        if (!FinLoanCollectionCore.hasDebt(cpf)) {
            return new Map<String, Object>{
                'ok' => false, 'outcome' => 'SEM_DEBITO',
                'message' => 'Não há débito em aberto para formalizar. Você está em dia!'
            };
        }
        String option = optionalString(body, 'option', 'avista').toLowerCase();
        if (option == 'promessa') {
            String promiseDate = requireString(body, 'promiseDate');
            String promiseId = FinLoanCollectionCore.promiseIdFor(cpf);
            return new Map<String, Object>{
                'ok' => true, 'outcome' => 'PROMESSA', 'option' => 'promessa',
                'acordoCode' => promiseId, 'promiseId' => promiseId, 'promiseDate' => promiseDate,
                'customerMessage' => 'Combinado! Registrei sua promessa de pagamento para ' + promiseDate +
                    '. Vou te lembrar com carinho perto da data. 😊'
            };
        }
        if (option == 'parcelado') {
            List<Map<String, Object>> ladder = FinLoanCollectionCore.acordoLadder(cpf);
            Integer idx = toInteger(body.get('stepIndex'), 0);
            if (idx < 0) { idx = 0; }
            if (idx >= ladder.size()) { idx = ladder.size() - 1; }
            return new Map<String, Object>{
                'ok' => true, 'outcome' => 'OK', 'option' => 'parcelado',
                'acordoCode' => FinLoanCollectionCore.acordoCodeFor(cpf),
                'plan' => ladder[idx],
                'paymentArtifact' => FinLoanCollectionCore.paymentArtifact(cpf, 'boleto'),
                'customerMessage' => 'Seu acordo parcelado está confirmado. Enviei o boleto da entrada — ' +
                    'assim que o pagamento for compensado, as próximas parcelas seguem o combinado.'
            };
        }
        // avista (default)
        Map<String, Object> s = FinLoanCollectionCore.settlement(cpf);
        return new Map<String, Object>{
            'ok' => true, 'outcome' => 'OK', 'option' => 'avista',
            'acordoCode' => FinLoanCollectionCore.acordoCodeFor(cpf),
            'settlementAmount' => s.get('settlementAmount'),
            'discountPercent' => s.get('discountPercent'),
            'paymentArtifact' => FinLoanCollectionCore.paymentArtifact(cpf, 'pix'),
            'customerMessage' => 'Pronto! Seu Pix de quitação com desconto está pronto. ' +
                'Assim que o pagamento for identificado, seu contrato fica regularizado.'
        };
    }

    /**
     * Return the (mock) collection status — the golden-rule source of truth for
     * the collection journey (never claim "regularizado" without this).
     * @param body request map (requires `cpf`; optional `acordoCode`)
     * @return status + summary + customer message
     */
    public static Map<String, Object> collectionStatus(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        String acordoCode = optionalString(body, 'acordoCode', null);
        String state = FinLoanCollectionCore.collectionStatus(cpf, acordoCode);
        return new Map<String, Object>{
            'status' => state,
            'acordoCode' => acordoCode,
            'statusSummary' => collectionSummaryFor(state),
            'message' => collectionMessageFor(state)
        };
    }

    /**
     * Persist the collection follow-up journey state (mock).
     * @param body request map (requires `cpf`; optional `stage`, `status`)
     * @return saved confirmation echoing stage/status
     */
    public static Map<String, Object> collectionFollowup(Map<String, Object> body) {
        String cpf = requireString(body, 'cpf');
        return new Map<String, Object>{
            'saved' => true,
            'cpf' => cpf,
            'stage' => optionalString(body, 'stage', null),
            'status' => optionalString(body, 'status', 'em_negociacao')
        };
    }

    // ─── Helpers ──────────────────────────────────────────────────────────

    private static Map<String, Object> acordoStepResponse(String status, Boolean noMore, Map<String, Object> step) {
        return new Map<String, Object>{
            'status' => status,
            'noMore' => noMore,
            'stepIndex' => step.get('index'),
            'entrada' => step.get('entrada'),
            'numParcelas' => step.get('numParcelas'),
            'valorParcela' => step.get('valorParcela'),
            'totalAcordo' => step.get('totalAcordo'),
            'discountPercent' => step.get('discountPercent')
        };
    }

    private static String collectionSummaryFor(String state) {
        Map<String, String> summaries = new Map<String, String>{
            'em_dia' => 'Contrato em dia',
            'em_atraso' => 'Parcelas em aberto',
            'acordo_ativo' => 'Acordo ativo',
            'acordo_quitado' => 'Acordo quitado',
            'promessa_registrada' => 'Promessa de pagamento registrada'
        };
        return summaries.containsKey(state) ? summaries.get(state) : state;
    }

    private static String collectionMessageFor(String state) {
        Map<String, String> messages = new Map<String, String>{
            'em_dia' => 'Seu contrato está em dia. Obrigado por manter tudo regularizado!',
            'em_atraso' => 'Identifiquei parcelas em aberto. Posso te apresentar opções para regularizar com condições especiais.',
            'acordo_ativo' => 'Seu acordo está ativo. Mantenha os pagamentos em dia para concluir a regularização.',
            'acordo_quitado' => 'Tudo certo! Seu acordo foi quitado e seu contrato está regularizado. 🎉',
            'promessa_registrada' => 'Sua promessa de pagamento está registrada. Conto com você na data combinada!'
        };
        return messages.containsKey(state) ? messages.get(state) : 'Status atualizado.';
    }

    private static String requireString(Map<String, Object> body, String key) {
        String text = readString(body, key);
        if (String.isBlank(text) || text == 'null' || text == 'None') {
            throw FinLoanApiException.of(400, 'missing_param', 'Missing required field: ' + key);
        }
        return text;
    }

    private static String optionalString(Map<String, Object> body, String key, String fallback) {
        String text = readString(body, key);
        if (String.isBlank(text) || text == 'null' || text == 'None') {
            return fallback;
        }
        return text;
    }

    private static String readString(Map<String, Object> body, String key) {
        Object value = (body == null) ? null : body.get(key);
        return (value == null) ? null : String.valueOf(value);
    }

    private static List<String> toStringList(Object value) {
        List<String> result = new List<String>();
        if (value instanceof List<Object>) {
            for (Object item : (List<Object>) value) {
                if (item != null) {
                    result.add(String.valueOf(item));
                }
            }
        }
        return result;
    }

    private static Integer toInteger(Object value, Integer fallback) {
        if (value == null) { return fallback; }
        try {
            return Integer.valueOf(String.valueOf(value));
        } catch (Exception e) {
            return fallback;
        }
    }

    private static String maskTail(String value) {
        if (String.isBlank(value) || value.length() <= 2) { return '••'; }
        return '••••' + value.right(2);
    }

    private static String summaryFor(String state) {
        Map<String, String> summaries = new Map<String, String>{
            'aprovado' => 'Proposta aprovada',
            'recusado' => 'Proposta recusada'
        };
        return summaries.containsKey(state) ? summaries.get(state) : state;
    }

    private static String messageFor(String state) {
        Map<String, String> messages = new Map<String, String>{
            'aprovado' => 'Parabéns! Sua proposta foi aprovada e o crédito será liberado na sua conta.',
            'recusado' => 'Infelizmente sua proposta foi recusada desta vez. Posso te ajudar a avaliar outra opção?'
        };
        return messages.containsKey(state) ? messages.get(state) : 'Status atualizado.';
    }
}
