/**
 * PX_CaseTrigger
 * Case trigger for Phoenix Technologies implementation
 * 
 * @author Marcus Webb
 * @date 2025-11-15
 * @last-modified 2026-01-10
 */
trigger PX_CaseTrigger on Case (before insert, before update, after insert, after update) {
    
    if (Trigger.isBefore && Trigger.isInsert) {
        for (Case c : Trigger.new) {
            // Set default SLA hours based on market
            if (c.PX_Market__c == 'Morocco') {
                c.PX_SLA_Hours__c = 24;
            } else if (c.PX_Market__c == 'Tunisia') {
                c.PX_SLA_Hours__c = 24;
            } else if (c.PX_Market__c == 'Senegal') {
                c.PX_SLA_Hours__c = 48;
            } else {
                c.PX_SLA_Hours__c = 48;
            }
            
            c.PX_Last_Status_Change__c = DateTime.now();
        }
    }
    
    if (Trigger.isBefore && Trigger.isUpdate) {
        for (Case c : Trigger.new) {
            Case oldCase = Trigger.oldMap.get(c.Id);
            
            if (c.Status != oldCase.Status) {
                c.PX_Previous_Status__c = oldCase.Status;
                c.PX_Last_Status_Change__c = DateTime.now();
            }
        }
    }
    
    if (Trigger.isAfter && Trigger.isInsert) {
        List<Id> paymentCaseIds = new List<Id>();
        
        for (Case c : Trigger.new) {
            if (c.PX_Product_Category__c == 'Mobile Payment' || 
                c.PX_Product_Category__c == 'Bank Transfer') {
                if (c.PX_Payment_Reference__c != null) {
                    paymentCaseIds.add(c.Id);
                }
            }
        }
        
        if (!paymentCaseIds.isEmpty()) {
            PX_PaymentIntegrationService.syncPaymentStatus(paymentCaseIds);
        }
    }
    
    if (Trigger.isAfter && Trigger.isUpdate) {
        for (Case c : Trigger.new) {
            Case oldCase = Trigger.oldMap.get(c.Id);
            
            if (c.Priority == 'High' && oldCase.Priority != 'High') {
                User ownerUser = [SELECT Id, Email, FirstName 
                                  FROM User 
                                  WHERE Id = :c.OwnerId 
                                  LIMIT 1];
                
                // TODO: Send notification email
                System.debug('High priority case assigned to: ' + ownerUser.Email);
            }
        }
    }
}