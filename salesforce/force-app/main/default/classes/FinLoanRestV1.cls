/**
 * REST entry point for the Fin Loan MOCK test APIs.
 *
 * A single versioned resource that dispatches POST
 * /services/apexrest/finloan/v1/{operation} to FinLoanService. Operations:
 * SALES funnel — identify, simulate, negotiate, bank-data, formalize, status,
 * followup. COLLECTION/renegotiation funnel — debt-status, simulate-settlement,
 * negotiate-acordo, formalize-acordo, collection-status, collection-followup.
 *
 * On success the operation's JSON is returned (HTTP 200). On error the standard
 * envelope { "error": { "code", "message", "details" } } is returned with the
 * matching HTTP status (400 validation, 404 unknown op, 500 internal).
 *
 * Base URL: /services/apexrest/finloan/v1/
 * Auth: OAuth 2.0 (Connected App). MOCK/TEST backend — no records are mutated.
 */
@RestResource(urlMapping='/finloan/v1/*')
global with sharing class FinLoanRestV1 {

    /**
     * Routes a POST to the matching Fin Loan operation and writes the JSON body.
     */
    @HttpPost
    global static void doPost() {
        RestRequest request = RestContext.request;
        RestResponse response = RestContext.response;
        response.addHeader('Content-Type', 'application/json; charset=UTF-8');
        try {
            String operation = operationFromUri(request.requestURI);
            Map<String, Object> body = parseBody(request);
            Map<String, Object> data = dispatch(operation, body);
            response.statusCode = 200;
            response.responseBody = Blob.valueOf(JSON.serialize(data));
        } catch (FinLoanApiException e) {
            writeError(response, e.httpStatus, e.errorCode, e.getMessage(), e.details);
        } catch (System.JSONException e) {
            writeError(response, 400, 'invalid_json', 'Request body is not valid JSON.', null);
        } catch (Exception e) {
            writeError(response, 500, 'internal_error', e.getMessage(), null);
        }
    }

    private static Map<String, Object> dispatch(String operation, Map<String, Object> body) {
        switch on operation {
            when 'identify' { return FinLoanService.identify(body); }
            when 'simulate' { return FinLoanService.simulate(body); }
            when 'negotiate' { return FinLoanService.negotiate(body); }
            when 'bank-data' { return FinLoanService.bankData(body); }
            when 'formalize' { return FinLoanService.formalize(body); }
            when 'status' { return FinLoanService.status(body); }
            when 'followup' { return FinLoanService.followup(body); }
            when 'debt-status' { return FinLoanService.debtStatus(body); }
            when 'simulate-settlement' { return FinLoanService.simulateSettlement(body); }
            when 'negotiate-acordo' { return FinLoanService.negotiateAcordo(body); }
            when 'formalize-acordo' { return FinLoanService.formalizeAcordo(body); }
            when 'collection-status' { return FinLoanService.collectionStatus(body); }
            when 'collection-followup' { return FinLoanService.collectionFollowup(body); }
            when else {
                throw FinLoanApiException.of(404, 'not_found', 'Unknown operation: ' + operation);
            }
        }
    }

    private static String operationFromUri(String uri) {
        if (String.isBlank(uri)) { return ''; }
        String tail = uri.substringAfter('/finloan/v1/');
        tail = tail.substringBefore('?');
        tail = tail.substringBefore('/');
        return (tail == null) ? '' : tail.trim().toLowerCase();
    }

    private static Map<String, Object> parseBody(RestRequest request) {
        if (request.requestBody == null || String.isBlank(request.requestBody.toString())) {
            return new Map<String, Object>();
        }
        Object parsed = JSON.deserializeUntyped(request.requestBody.toString());
        if (!(parsed instanceof Map<String, Object>)) {
            throw FinLoanApiException.of(400, 'invalid_body', 'Request body must be a JSON object.');
        }
        return (Map<String, Object>) parsed;
    }

    private static void writeError(
        RestResponse response, Integer statusCode, String code, String message, Map<String, Object> details
    ) {
        response.statusCode = statusCode;
        Map<String, Object> error = new Map<String, Object>{
            'code' => code,
            'message' => message,
            'details' => (details == null) ? new Map<String, Object>() : details
        };
        response.responseBody = Blob.valueOf(
            JSON.serialize(new Map<String, Object>{ 'error' => error })
        );
    }
}
