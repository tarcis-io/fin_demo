/**
 * Domain exception for the Fin Loan mock REST API.
 *
 * Carries an HTTP status, a stable machine-readable error code, and optional
 * structured details so the REST layer can render the standard error envelope:
 * { "error": { "code": ..., "message": ..., "details": {...} } }.
 *
 * Apex does not allow custom constructors on Exception subclasses, so use the
 * static `of(...)` factory to build a fully-populated instance.
 *
 * @example
 * throw FinLoanApiException.of(400, 'missing_param', 'Missing required field: cpf');
 */
public with sharing class FinLoanApiException extends Exception {

    /** HTTP status to return to the caller. */
    public Integer httpStatus = 500;

    /** Stable machine-readable error code (e.g. 'missing_param'). */
    public String errorCode = 'internal_error';

    /** Optional structured detail payload. */
    public Map<String, Object> details = new Map<String, Object>();

    /**
     * Builds a fully-populated API exception.
     * @param httpStatus HTTP status (e.g. 400, 404, 422, 500)
     * @param errorCode stable machine-readable code
     * @param message human-readable message
     * @return the configured exception (caller throws it)
     */
    public static FinLoanApiException of(Integer httpStatus, String errorCode, String message) {
        FinLoanApiException ex = new FinLoanApiException(message);
        ex.httpStatus = httpStatus;
        ex.errorCode = errorCode;
        return ex;
    }
}
