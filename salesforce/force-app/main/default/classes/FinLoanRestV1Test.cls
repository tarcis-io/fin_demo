/**
 * Integration tests for FinLoanRestV1 — drives the @RestResource through
 * RestContext, exercising routing, success bodies, and the error envelope.
 */
@isTest
private class FinLoanRestV1Test {

    private static RestResponse invoke(String operation, String jsonBody) {
        RestRequest request = new RestRequest();
        request.requestURI = '/services/apexrest/finloan/v1/' + operation;
        request.httpMethod = 'POST';
        if (jsonBody != null) {
            request.requestBody = Blob.valueOf(jsonBody);
        }
        RestContext.request = request;
        RestContext.response = new RestResponse();
        FinLoanRestV1.doPost();
        return RestContext.response;
    }

    private static Map<String, Object> bodyOf(RestResponse response) {
        return (Map<String, Object>) JSON.deserializeUntyped(response.responseBody.toString());
    }

    @isTest
    static void shouldReturn200_WhenIdentify() {
        Test.startTest();
        RestResponse response = invoke('identify', '{"cpf":"12345678900"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'identify should return 200');
        Assert.areEqual(true, bodyOf(response).get('isValidCPF'), 'identify should return isValidCPF');
    }

    @isTest
    static void shouldReturn200_WhenAllZerosCpf() {
        Test.startTest();
        RestResponse response = invoke('identify', '{"cpf":"000000000000"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'All-zeros CPF should be accepted');
    }

    @isTest
    static void shouldReturn400_WhenMissingCpf() {
        Test.startTest();
        RestResponse response = invoke('identify', '{}');
        Test.stopTest();
        Assert.areEqual(400, response.statusCode, 'Missing cpf should be 400');
        Map<String, Object> error = (Map<String, Object>) bodyOf(response).get('error');
        Assert.areEqual('missing_param', error.get('code'), 'Error code should be missing_param');
    }

    @isTest
    static void shouldReturn404_WhenUnknownOperation() {
        Test.startTest();
        RestResponse response = invoke('bogus', '{"cpf":"1"}');
        Test.stopTest();
        Assert.areEqual(404, response.statusCode, 'Unknown operation should be 404');
        Map<String, Object> error = (Map<String, Object>) bodyOf(response).get('error');
        Assert.areEqual('not_found', error.get('code'), 'Unknown operation code should be not_found');
    }

    @isTest
    static void shouldReturn400_WhenBodyNotObject() {
        Test.startTest();
        RestResponse response = invoke('identify', '[1,2,3]');
        Test.stopTest();
        Assert.areEqual(400, response.statusCode, 'Array body should be 400');
        Map<String, Object> error = (Map<String, Object>) bodyOf(response).get('error');
        Assert.areEqual('invalid_body', error.get('code'), 'Non-object body should be invalid_body');
    }

    @isTest
    static void shouldReturn400_WhenMalformedJson() {
        Test.startTest();
        RestResponse response = invoke('identify', '{not json');
        Test.stopTest();
        Assert.areEqual(400, response.statusCode, 'Malformed JSON should be 400');
    }

    @isTest
    static void shouldReturn400_WhenEmptyBodyOnIdentify() {
        Test.startTest();
        RestResponse response = invoke('identify', null);
        Test.stopTest();
        Assert.areEqual(400, response.statusCode, 'Empty body on identify should be 400 (missing cpf)');
    }

    @isTest
    static void shouldRouteSimulate_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('simulate', '{"cpf":"12345678900"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'simulate should return 200');
        Assert.isNotNull(bodyOf(response).get('status'), 'simulate should return status');
    }

    @isTest
    static void shouldRouteNegotiate_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('negotiate', '{"cpf":"12345678900"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'negotiate should return 200');
    }

    @isTest
    static void shouldRouteBankData_WhenValid() {
        Test.startTest();
        RestResponse response = invoke(
            'bank-data', '{"cpf":"1","bankCode":"001","agency":"1","account":"99"}'
        );
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'bank-data should return 200');
        Assert.areEqual(true, bodyOf(response).get('success'), 'bank-data should succeed');
    }

    @isTest
    static void shouldRouteFormalize_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('formalize', '{"cpf":"1","product":"margem"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'formalize should return 200');
    }

    @isTest
    static void shouldRouteStatus_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('status', '{"cpf":"1","proposalCode":"PRP-MAR-1"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'status should return 200');
    }

    @isTest
    static void shouldRouteFollowup_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('followup', '{"cpf":"1","stage":"simulacao"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'followup should return 200');
        Assert.areEqual(true, bodyOf(response).get('saved'), 'followup should save');
    }

    // ─── Collection / renegotiation routing ─────────────────────────────────

    @isTest
    static void shouldRouteDebtStatus_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('debt-status', '{"cpf":"15"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'debt-status should return 200');
        Assert.areEqual(true, bodyOf(response).get('hasDebt'), 'CPF ending in 5 should have debt');
    }

    @isTest
    static void shouldRouteSimulateSettlement_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('simulate-settlement', '{"cpf":"15"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'simulate-settlement should return 200');
        Assert.areEqual('OK', bodyOf(response).get('outcome'), 'Settlement should be OK with debt');
    }

    @isTest
    static void shouldRouteNegotiateAcordo_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('negotiate-acordo', '{"cpf":"15"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'negotiate-acordo should return 200');
        Assert.areEqual('sent', bodyOf(response).get('status'), 'First acordo step should be sent');
    }

    @isTest
    static void shouldRouteFormalizeAcordo_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('formalize-acordo', '{"cpf":"15","option":"avista"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'formalize-acordo should return 200');
        Assert.areEqual(true, bodyOf(response).get('ok'), 'À-vista formalization should be ok');
    }

    @isTest
    static void shouldRouteCollectionStatus_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('collection-status', '{"cpf":"15"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'collection-status should return 200');
        Assert.areEqual('em_atraso', bodyOf(response).get('status'), 'Debt without acordo => em_atraso');
    }

    @isTest
    static void shouldRouteCollectionFollowup_WhenValid() {
        Test.startTest();
        RestResponse response = invoke('collection-followup', '{"cpf":"15","stage":"diagnostico"}');
        Test.stopTest();
        Assert.areEqual(200, response.statusCode, 'collection-followup should return 200');
        Assert.areEqual(true, bodyOf(response).get('saved'), 'collection-followup should save');
    }

    @isTest
    static void shouldReturn400_WhenCollectionMissingCpf() {
        Test.startTest();
        RestResponse response = invoke('debt-status', '{}');
        Test.stopTest();
        Assert.areEqual(400, response.statusCode, 'Missing cpf on debt-status should be 400');
        Map<String, Object> error = (Map<String, Object>) bodyOf(response).get('error');
        Assert.areEqual('missing_param', error.get('code'), 'Error code should be missing_param');
    }
}
