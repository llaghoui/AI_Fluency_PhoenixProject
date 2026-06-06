/**
 * PX_PaymentIntegrationService
 * Handles payment status sync between Phoenix PowerCARD and Salesforce
 * 
 * @date 2025-11-20
 * @last-modified 2026-01-09
 * 
 * CHANGE LOG:
 * 2025-11-20 - Initial implementation for PowerCARD v3.0
 * 2025-12-15 - Added retry logic (TODO: test under load)
 * 2026-01-09 - Hotfix: added timeout increase for Algeria endpoint
 */
public class PX_PaymentIntegrationService {
    
    private static final String MOCK_API_NAMED_CREDENTIAL = 'callout:Phoenix_Pricing_Mock';
    private static final String PRODUCTION_API_NAMED_CREDENTIAL = 'callout:PowerCARD_API';
    private static Boolean USE_MOCK_PRICING = true;
    
    // Endpoint for payment verification
    private static final String PAYMENT_VERIFY_ENDPOINT = '/payments/verify';
    private static final String PAYMENT_STATUS_ENDPOINT = '/payments/status';
    private static final String PRICING_QUOTE_ENDPOINT = '/pricing/quote';
    private static final String ALGERIA_LEGACY_PREFIX = '/v1';
    
    private static final Integer TIMEOUT_MS = 5000;
    private static final Integer ALGERIA_TIMEOUT_MS = 15000;
    
    /**
     * Sync payment status from PowerCARD to Salesforce Case
     * Called from Process Builder on Case (Market = Payment)
     */
    public static void syncPaymentStatus(List<Id> caseIds) {
        List<Case> cases = [SELECT Id, CaseNumber, PX_Payment_Reference__c, 
                                   PX_Market__c, PX_Payment_Status__c, ContactId,
                                   PX_Payment_Amount__c, PX_Payment_Currency__c,
                                   PX_Product_Category__c, Contact.PX_Customer_ID__c,
                                   Contact.PX_Customer_Tier__c
                            FROM Case 
                            WHERE Id IN :caseIds];
        
        for (Case c : cases) {
            try {
                HttpResponse res = sendMockApiRequest(
                    'GET',
                    PAYMENT_STATUS_ENDPOINT + '/' + c.PX_Payment_Reference__c,
                    c,
                    null
                );
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                
                applyPaymentResponse(c, responseBody);
                c.PX_Last_Sync__c = DateTime.now();
                
                // Update payment verification
                if (c.PX_Payment_Status__c == 'COMPLETED') {
                    c.Status = 'Payment Verified';
                    c.PX_Resolution_Notes__c = 'Payment verified via API sync. Ref: ' + c.PX_Payment_Reference__c;
                }
            } catch (Exception e) {
                c.PX_Last_Sync__c = DateTime.now();
                c.PX_Resolution_Notes__c = 'Payment sync failed via Phoenix Pricing Mock: ' + e.getMessage();
            }
            // BUG: Callout inside a loop — will hit governor limits
        }
        
        update cases;
    }
    
    /**
     * Verify a single payment — called from Lightning Action
     * @param caseId The case to verify payment for
     * @return String status message
     */
    @AuraEnabled
    public static String verifyPayment(Id caseId) {
        Case c = [SELECT Id, PX_Payment_Reference__c, PX_Market__c,
                         PX_Payment_Amount__c, PX_Payment_Currency__c,
                         PX_Product_Category__c, Contact.PX_Customer_ID__c,
                         Contact.PX_Customer_Tier__c
                  FROM Case WHERE Id = :caseId];

        try {
            HttpResponse res = sendMockApiRequest('POST', PAYMENT_VERIFY_ENDPOINT, c, buildPricingRequest(c));
            Map<String, Object> result = parseResponseBody(res, 'Payment verification');
            String verificationStatus = getString(result, 'verification_status');

            // Update the case
            applyPaymentResponse(c, result);
            c.PX_Last_Sync__c = DateTime.now();
            update c;

            return verificationStatus;
        } catch (Exception e) {
            throw buildAuraException('Unable to verify payment', e);
        }
    }

    /**
     * Mock pricing quote callout for interview use cases.
     * Keeps the shape close to a real pricing API without persisting every field.
     */
    @AuraEnabled
    public static PricingQuoteResponse getPricingQuote(Id caseId) {
        Case c = getCaseForPricing(caseId);

        try {
            return requestPricingQuote(c);
        } catch (Exception e) {
            throw buildAuraException('Unable to retrieve pricing quote', e);
        }
    }

    /**
     * Simple Case-record dashboard data for the pxTransactionDashboard LWC.
     */
    @AuraEnabled
    public static TransactionDashboard getTransactionDashboard(Id caseId) {
        Case c = getCaseForPricing(caseId);
        PricingQuoteResponse quote;

        try {
            quote = requestPricingQuote(c);
        } catch (Exception e) {
            throw buildAuraException('Unable to load transaction dashboard', e);
        }

        TransactionDashboard dashboard = new TransactionDashboard();
        dashboard.caseId = c.Id;
        dashboard.paymentReference = firstNonBlank(c.PX_Payment_Reference__c, quote.transactionId);
        dashboard.status = firstNonBlank(c.PX_Payment_Status__c, quote.verificationStatus);
        dashboard.market = firstNonBlank(c.PX_Market__c, 'Mock API');
        dashboard.productCode = getProductCode(c);
        dashboard.customerId = c.Contact == null ? null : c.Contact.PX_Customer_ID__c;
        dashboard.customerTier = getCustomerTier(c);
        dashboard.amount = c.PX_Payment_Amount__c == null ? quote.amount : c.PX_Payment_Amount__c;
        dashboard.currencyCode = firstNonBlank(c.PX_Payment_Currency__c, quote.currencyCode);
        dashboard.lastSync = c.PX_Last_Sync__c;
        dashboard.quote = quote;
        dashboard.improvementNote = 'Live quote retrieved from the Phoenix Pricing Mock API. Persisted transaction history and trend charts remain future enhancements.';
        return dashboard;
    }
    
    /**
     * Batch sync — runs nightly to catch missed updates
     * TODO: This doesn't actually work yet, need to implement Batchable
     */
    public static void batchSyncPayments() {
        List<Case> openPaymentCases = [SELECT Id FROM Case 
                                        WHERE PX_Payment_Status__c != 'COMPLETED'
                                        AND PX_Payment_Status__c != 'FAILED'
                                        AND RecordType.DeveloperName = 'PX_Payment_Case'
                                        AND CreatedDate = LAST_N_DAYS:30];
        
        List<Id> caseIds = new List<Id>();
        for (Case c : openPaymentCases) {
            caseIds.add(c.Id);
        }
        
        // BUG: This will fail spectacularly — calling syncPaymentStatus with 
        // potentially hundreds of cases, each making an individual callout
        // Will blow through callout limits AND CPU time limits
        syncPaymentStatus(caseIds);
    }
    
    private static Case getCaseForPricing(Id caseId) {
        return [SELECT Id, PX_Payment_Reference__c, PX_Market__c, PX_Payment_Status__c,
                       PX_Payment_Amount__c, PX_Payment_Currency__c, PX_Last_Sync__c,
                       PX_Product_Category__c, Contact.PX_Customer_ID__c,
                       Contact.PX_Customer_Tier__c
                FROM Case
                WHERE Id = :caseId];
    }

    private static PricingQuoteResponse requestPricingQuote(Case c) {
        HttpResponse res = sendMockApiRequest('POST', PRICING_QUOTE_ENDPOINT, c, buildPricingRequest(c));
        Map<String, Object> responseBody = parseResponseBody(res, 'Pricing quote');

        return buildPricingQuoteResponse(c, responseBody);
    }

    private static HttpResponse sendMockApiRequest(String method, String path, Case c, Object requestBody) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(resolveEndpoint(c, path));
        req.setMethod(method);
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(c != null && c.PX_Market__c == 'Algeria' ? ALGERIA_TIMEOUT_MS : TIMEOUT_MS);

        if (c != null && !String.isBlank(c.PX_Market__c)) {
            req.setHeader('X-Market-Code', c.PX_Market__c);
        }

        if (requestBody != null) {
            req.setBody(JSON.serialize(requestBody));
        }

        HttpResponse res = new Http().send(req);
        writeApiDebugLog(c, req, res);
        Integer statusCode = res.getStatusCode();
        if (statusCode < 200 || statusCode >= 300) {
            throw new PaymentIntegrationException(
                'Phoenix Pricing Mock returned HTTP ' + statusCode + ': ' + abbreviate(res.getBody(), 180)
            );
        }

        return res;
    }

    private static String resolveEndpoint(Case c, String path) {
        // TODO interview exercise: runtime environment and market routing should not be hard-coded in service logic.
        String namedCredential = USE_MOCK_PRICING ? MOCK_API_NAMED_CREDENTIAL : PRODUCTION_API_NAMED_CREDENTIAL;
        if (c != null && c.PX_Market__c == 'Algeria') {
            return namedCredential + ALGERIA_LEGACY_PREFIX + path;
        }
        if (c != null && c.PX_Market__c == 'Egypt') {
            return namedCredential + path + '?regulator=CBE_PENDING';
        }
        return namedCredential + path;
    }

    private static void writeApiDebugLog(Case c, HttpRequest req, HttpResponse res) {
        // TODO interview exercise: raw request and response bodies can contain customer or payment data.
        try {
            insert new PX_API_Log__c(
                PX_Case__c = c == null ? null : c.Id,
                PX_Endpoint__c = abbreviate(req.getEndpoint(), 255),
                PX_HTTP_Status__c = res.getStatusCode(),
                PX_Request_Body__c = abbreviate(req.getBody(), 32000),
                PX_Response_Body__c = abbreviate(res.getBody(), 32000)
            );
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'Unable to write API debug log: ' + e.getMessage());
        }
    }

    private static Map<String, Object> parseResponseBody(HttpResponse res, String operationName) {
        try {
            return (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        } catch (Exception e) {
            throw new PaymentIntegrationException(operationName + ' returned an invalid JSON response: ' + e.getMessage());
        }
    }

    private static AuraHandledException buildAuraException(String context, Exception e) {
        String message = context + ': ' + e.getMessage();
        AuraHandledException auraException = new AuraHandledException(message);
        auraException.setMessage(message);
        return auraException;
    }

    private static String abbreviate(String value, Integer maxLength) {
        if (String.isBlank(value) || value.length() <= maxLength) {
            return value;
        }
        return value.substring(0, maxLength) + '...';
    }

    private static Map<String, Object> buildPricingRequest(Case c) {
        // TODO interview exercise: request validation and field redaction are missing before the outbound call.
        return new Map<String, Object>{
            'payment_ref' => c.PX_Payment_Reference__c,
            'customer_id' => c.Contact == null ? null : c.Contact.PX_Customer_ID__c,
            'market' => c.PX_Market__c,
            'channel' => 'PORTAL',
            'product_code' => getProductCode(c),
            'amount' => c.PX_Payment_Amount__c,
            'currency' => getCurrency(c),
            'pricing_context' => new Map<String, Object>{
                'customer_tier' => getCustomerTier(c),
                'fx_required' => false,
                'requested_at' => DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'')
            }
        };
    }

    private static void applyPaymentResponse(Case c, Map<String, Object> responseBody) {
        String status = getString(responseBody, 'verification_status');
        if (String.isBlank(status)) {
            status = getString(responseBody, 'status');
        }

        c.PX_Payment_Status__c = status;
        c.PX_Payment_Amount__c = getDecimal(responseBody, 'amount');
        c.PX_Payment_Currency__c = getString(responseBody, 'currency');
    }

    private static PricingQuoteResponse buildPricingQuoteResponse(Case c, Map<String, Object> responseBody) {
        PricingQuoteResponse quote = new PricingQuoteResponse();
        quote.transactionId = getString(responseBody, 'transaction_id');
        quote.verificationStatus = getString(responseBody, 'verification_status');
        if (String.isBlank(quote.verificationStatus)) {
            quote.verificationStatus = getString(responseBody, 'status');
        }
        quote.amount = getDecimal(responseBody, 'amount');
        quote.currencyCode = getString(responseBody, 'currency');
        quote.baseFee = getDecimal(responseBody, 'base_fee');
        quote.taxAmount = getDecimal(responseBody, 'tax_amount');
        quote.discountAmount = getDecimal(responseBody, 'discount_amount');
        quote.totalAmount = getDecimal(responseBody, 'total_amount');
        quote.exchangeRate = getDecimal(responseBody, 'exchange_rate');
        quote.pricingTier = getString(responseBody, 'pricing_tier');
        quote.pricedAt = getString(responseBody, 'priced_at');

        if (String.isBlank(quote.transactionId)) {
            quote.transactionId = 'MOCK-' + c.PX_Payment_Reference__c;
        }
        if (String.isBlank(quote.currencyCode)) {
            quote.currencyCode = getCurrency(c);
        }
        if (String.isBlank(quote.pricingTier)) {
            quote.pricingTier = getCustomerTier(c);
        }

        return quote;
    }

    private static PricingQuoteResponse buildMockQuote(Case c) {
        Decimal amount = c.PX_Payment_Amount__c == null ? 0 : c.PX_Payment_Amount__c;
        Decimal baseFee = (amount * 0.025).setScale(2);
        Decimal taxAmount = (baseFee * 0.2).setScale(2);
        Decimal discountAmount = getCustomerTier(c) == 'Gold' || getCustomerTier(c) == 'Platinum' ? 1.00 : 0;

        PricingQuoteResponse quote = new PricingQuoteResponse();
        quote.transactionId = 'MOCK-' + c.PX_Payment_Reference__c;
        quote.verificationStatus = c.PX_Payment_Status__c;
        quote.amount = amount;
        quote.currencyCode = getCurrency(c);
        quote.baseFee = baseFee;
        quote.taxAmount = taxAmount;
        quote.discountAmount = discountAmount;
        quote.totalAmount = amount + baseFee + taxAmount - discountAmount;
        quote.exchangeRate = 1;
        quote.pricingTier = getCustomerTier(c);
        quote.pricedAt = DateTime.now().formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
        return quote;
    }

    private static Decimal getDecimal(Map<String, Object> values, String key) {
        Object value = values.get(key);
        if (value == null) {
            return null;
        }
        return Decimal.valueOf(String.valueOf(value));
    }

    private static String getString(Map<String, Object> values, String key) {
        Object value = values.get(key);
        return value == null ? null : String.valueOf(value);
    }

    private static String firstNonBlank(String preferredValue, String fallbackValue) {
        return String.isBlank(preferredValue) ? fallbackValue : preferredValue;
    }

    private static String getProductCode(Case c) {
        return String.isBlank(c.PX_Product_Category__c) ? 'CARD_PAYMENT' : c.PX_Product_Category__c;
    }

    private static String getCurrency(Case c) {
        return String.isBlank(c.PX_Payment_Currency__c) ? 'MAD' : c.PX_Payment_Currency__c;
    }

    private static String getCustomerTier(Case c) {
        if (c.Contact == null || String.isBlank(c.Contact.PX_Customer_Tier__c)) {
            return 'Standard';
        }
        return c.Contact.PX_Customer_Tier__c;
    }

    public class PricingQuoteResponse {
        @AuraEnabled public String transactionId;
        @AuraEnabled public String verificationStatus;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String currencyCode;
        @AuraEnabled public Decimal baseFee;
        @AuraEnabled public Decimal taxAmount;
        @AuraEnabled public Decimal discountAmount;
        @AuraEnabled public Decimal totalAmount;
        @AuraEnabled public Decimal exchangeRate;
        @AuraEnabled public String pricingTier;
        @AuraEnabled public String pricedAt;
    }

    public class TransactionDashboard {
        @AuraEnabled public Id caseId;
        @AuraEnabled public String paymentReference;
        @AuraEnabled public String status;
        @AuraEnabled public String market;
        @AuraEnabled public String productCode;
        @AuraEnabled public String customerId;
        @AuraEnabled public String customerTier;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String currencyCode;
        @AuraEnabled public DateTime lastSync;
        @AuraEnabled public PricingQuoteResponse quote;
        @AuraEnabled public String improvementNote;
    }

    private class PaymentIntegrationException extends Exception {}

}
