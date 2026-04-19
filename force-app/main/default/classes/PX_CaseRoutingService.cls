/**
 * PX_CaseRoutingService
 * Internal Case Routing Agent — Agentforce Integration
 * 
 * Routes cases to appropriate queues based on market, product, and priority.
 * 
 * @author Marcus Webb
 * @date 2025-12-01
 * @last-modified 2026-01-12
 */
public with sharing class PX_CaseRoutingService {
    
    private static final String QUEUE_MOROCCO = '00G5f000004XXXX';
    private static final String QUEUE_TUNISIA = '00G5f000004YYYY';
    private static final String QUEUE_SENEGAL = '00G5f000004ZZZZ';
    // Algeria, Egypt, Côte d'Ivoire queues exist but not wired up yet
    
    private static final Set<String> PAYMENT_PRODUCTS = new Set<String>{
        'Mobile Payment', 'Bank Transfer'
    };
    
    private static final Set<String> ACCOUNT_PRODUCTS = new Set<String>{
        'Account Opening', 'KYC Update'
    };
    
    /**
     * Route a case to the appropriate queue
     * Called from Agentforce Case Routing Agent action
     */
    @InvocableMethod(label='Route Case to Queue' description='Routes case based on market and product')
    public static List<CaseRoutingResult> routeCase(List<CaseRoutingRequest> requests) {
        List<CaseRoutingResult> results = new List<CaseRoutingResult>();
        
        for (CaseRoutingRequest req : requests) {
            CaseRoutingResult result = new CaseRoutingResult();
            
            Case c = [SELECT Id, PX_Market__c, PX_Product_Category__c, Priority,
                             ContactId, Contact.PX_Customer_Tier__c, Subject,
                             PX_Language_Preference__c
                      FROM Case WHERE Id = :req.caseId];
            
            String queueId = getQueueForMarket(c.PX_Market__c);
            
            if (queueId == null) {
                result.success = false;
                result.message = 'No queue configured for market: ' + c.PX_Market__c;
                results.add(result);
                continue;
            }
            
            // Priority escalation for VIP customers
            if (c.Contact.PX_Customer_Tier__c == 'Platinum' || 
                c.Contact.PX_Customer_Tier__c == 'Gold') {
                c.Priority = 'High';
                // TODO: Elena wants VIP routing directly to operations team
            }
            
            // Language routing
            if (c.PX_Language_Preference__c == 'French' || 
                c.PX_Language_Preference__c == 'Français') {
                // For now, all French cases go to Morocco queue
                queueId = QUEUE_MOROCCO;
            }
            
            c.OwnerId = queueId;
            c.PX_Routing_Reason__c = 'Auto-routed by Agentforce';
            c.PX_Routed_DateTime__c = DateTime.now();
            
            try {
                update c;
                result.success = true;
                result.message = 'Case routed to queue ' + queueId;
                result.assignedQueueId = queueId;
            } catch (Exception e) {
                result.success = false;
                result.message = e.getMessage();
            }
            
            results.add(result);
        }
        
        return results;
    }
    
    /**
     * Get the queue ID for a given market
     */
    private static String getQueueForMarket(String market) {
        Map<String, String> marketQueueMap = new Map<String, String>{
            'Morocco' => QUEUE_MOROCCO,
            'Tunisia' => QUEUE_TUNISIA,
            'Senegal' => QUEUE_SENEGAL
        };
        
        return marketQueueMap.get(market);
    }
    
    /**
     * Classify case intent using Agentforce
     */
    public static String classifyIntent(Id caseId) {
        // TODO: Wire up to Agentforce prompt template
        return 'General Inquiry';
    }
    
    /**
     * Get case summary for agent handoff
     */
    public static String getCaseSummary(Id caseId) {
        Case c = [SELECT Id, CaseNumber, Subject, Description, PX_Market__c,
                         PX_Product_Category__c, Priority, Status, CreatedDate,
                         Contact.Name, Contact.PX_Customer_Tier__c,
                         PX_Payment_Reference__c, PX_Payment_Status__c
                  FROM Case WHERE Id = :caseId];
        
        String summary = 'Case ' + c.CaseNumber + ': ' + c.Subject + '\n';
        summary += 'Market: ' + c.PX_Market__c + '\n';
        summary += 'Priority: ' + c.Priority + '\n';
        summary += 'Customer: ' + c.Contact.Name + ' (' + c.Contact.PX_Customer_Tier__c + ')\n';
        
        if (c.PX_Payment_Reference__c != null) {
            summary += 'Payment Ref: ' + c.PX_Payment_Reference__c + '\n';
            summary += 'Payment Status: ' + c.PX_Payment_Status__c + '\n';
        }
        
        return summary;
    }
    
    public class CaseRoutingRequest {
        @InvocableVariable(required=true)
        public Id caseId;
    }
    
    public class CaseRoutingResult {
        @InvocableVariable
        public Boolean success;
        @InvocableVariable
        public String message;
        @InvocableVariable
        public String assignedQueueId;
    }
}