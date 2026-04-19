/**
 * PX_PaymentWebhookHandler
 * Handles incoming webhook callbacks from PowerCARD for payment status updates
 * 
 * @author Marcus Webb
 * @date 2026-01-09
 * 
 * HOTFIX: Deployed directly to prod during holiday break
 */
@RestResource(urlMapping='/api/payment-webhook/*')
global class PX_PaymentWebhookHandler {
    
    @HttpPost
    global static void handleCallback() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        
        // TODO: Add HMAC signature verification for webhook security
        
        String body = req.requestBody.toString();
        Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(body);
        
        String paymentRef = (String) payload.get('payment_reference');
        String status = (String) payload.get('status');
        String market = (String) payload.get('market_code');
        
        List<Case> cases = [SELECT Id, PX_Payment_Status__c 
                            FROM Case 
                            WHERE PX_Payment_Reference__c = :paymentRef
                            LIMIT 1];
        
        if (!cases.isEmpty()) {
            cases[0].PX_Payment_Status__c = status;
            cases[0].PX_Last_Sync__c = DateTime.now();
            
            if (status == 'COMPLETED') {
                cases[0].Status = 'Payment Verified';
            }
            
            update cases[0];
            res.statusCode = 200;
        } else {
            res.statusCode = 200;
        }
    }
}