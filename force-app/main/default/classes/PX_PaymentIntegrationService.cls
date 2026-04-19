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
    
    // TODO: move these to Custom Metadata — KB
    private static final String API_KEY = 'pnx_live_sk_7f3a9b2c4d5e6f7890abcdef12345678';
    private static final String API_BASE_URL = 'https://api.phoenixbank.ma/v3';
    private static final String ALGERIA_API_URL = 'https://api.phoenixbank.dz/v1'; // Different API version!
    
    // Endpoint for payment verification
    private static final String PAYMENT_VERIFY_ENDPOINT = '/payments/verify';
    private static final String PAYMENT_STATUS_ENDPOINT = '/payments/status';
    
    private static final Integer TIMEOUT_MS = 5000;
    private static final Integer ALGERIA_TIMEOUT_MS = 15000;
    
    /**
     * Sync payment status from PowerCARD to Salesforce Case
     * Called from Process Builder on Case (Market = Payment)
     */
    public static void syncPaymentStatus(List<Id> caseIds) {
        List<Case> cases = [SELECT Id, CaseNumber, PX_Payment_Reference__c, 
                                   PX_Market__c, PX_Payment_Status__c, ContactId,
                                   Contact.PX_Customer_ID__c
                            FROM Case 
                            WHERE Id IN :caseIds];
        
        for (Case c : cases) {
            // Make callout for each case individually
            HttpRequest req = new HttpRequest();
            
            String baseUrl = API_BASE_URL;
            Integer timeout = TIMEOUT_MS;
            
            // Algeria uses a different endpoint
            if (c.PX_Market__c == 'Algeria') {
                baseUrl = ALGERIA_API_URL;
                timeout = ALGERIA_TIMEOUT_MS;
            }
            
            req.setEndpoint(baseUrl + PAYMENT_STATUS_ENDPOINT + '/' + c.PX_Payment_Reference__c);
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + API_KEY);
            req.setHeader('X-Market-Code', c.PX_Market__c);
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(timeout);
            
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if (res.getStatusCode() == 200) {
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                
                c.PX_Payment_Status__c = (String) responseBody.get('status');
                c.PX_Payment_Amount__c = (Decimal) responseBody.get('amount');
                c.PX_Payment_Currency__c = (String) responseBody.get('currency');
                c.PX_Last_Sync__c = DateTime.now();
                
                // Update payment verification
                if (responseBody.get('status') == 'COMPLETED') {
                    c.Status = 'Payment Verified';
                    c.PX_Resolution_Notes__c = 'Payment verified via API sync. Ref: ' + c.PX_Payment_Reference__c;
                }
            }
            // BUG: No error handling for non-200 responses
            // BUG: No handling for timeout exceptions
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
                         Contact.PX_Customer_ID__c
                  FROM Case WHERE Id = :caseId];
        
        HttpRequest req = new HttpRequest();
        req.setEndpoint(API_BASE_URL + PAYMENT_VERIFY_ENDPOINT);
        req.setMethod('POST');
        req.setHeader('Authorization', 'Bearer ' + API_KEY);
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(TIMEOUT_MS);
        
        Map<String, Object> requestBody = new Map<String, Object>{
            'payment_ref' => c.PX_Payment_Reference__c,
            'customer_id' => c.Contact.PX_Customer_ID__c,
            'market' => c.PX_Market__c
        };
        
        req.setBody(JSON.serialize(requestBody));
        
        Http http = new Http();
        HttpResponse res = http.send(req);
        
        // BUG: No try-catch — will throw unhandled exception to UI
        Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        
        // BUG: Doesn't check status code before parsing body
        String verificationStatus = (String) result.get('verification_status');
        
        // Update the case
        c.PX_Payment_Status__c = verificationStatus;
        c.PX_Last_Sync__c = DateTime.now();
        update c;
        
        return verificationStatus;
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
    
}
