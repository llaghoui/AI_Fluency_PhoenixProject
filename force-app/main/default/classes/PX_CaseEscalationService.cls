/**
 * PX_CaseEscalationService
 * Automated case escalation based on SLA breach
 * 
 * @author Marcus Webb
 * @date 2026-01-05
 * @last-modified 2026-01-12
 * 
 * HOTFIX deployed 2026-01-12 — directly to prod
 * Elena needed an auto-escalation system ASAP. Done in a rush.
 */
public class PX_CaseEscalationService implements Schedulable {
    
    private static final Integer ESCALATION_THRESHOLD_HOURS = 24;
    private static final String ESCALATION_EMAIL = 'operations@phoenixtech.com';
    
    public void execute(SchedulableContext ctx) {
        escalateStaleCases();
    }
    
    /**
     * Find cases that have been open too long and escalate them
     */
    public static void escalateStaleCases() {
        DateTime thresholdTime = DateTime.now().addHours(-ESCALATION_THRESHOLD_HOURS);
        
        List<Case> staleCases = [SELECT Id, CaseNumber, Subject, OwnerId, 
                                        PX_Market__c, Priority, CreatedDate,
                                        PX_SLA_Hours__c, PX_Last_Status_Change__c,
                                        PX_Escalated_DateTime__c
                                 FROM Case 
                                 WHERE Status NOT IN ('Closed', 'Resolved')
                                 AND CreatedDate < :thresholdTime];
        
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        
        for (Case c : staleCases) {
            c.Priority = 'High';
            c.PX_Escalation_Reason__c = 'Auto-escalated — case open > ' + 
                                         ESCALATION_THRESHOLD_HOURS + ' hours';
            c.PX_Escalated_DateTime__c = DateTime.now();
            
            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(new String[]{ESCALATION_EMAIL});
            email.setSubject('ESCALATION: Case ' + c.CaseNumber + ' (' + c.PX_Market__c + ')');
            email.setPlainTextBody(
                'Case ' + c.CaseNumber + ' has been open for more than ' + 
                ESCALATION_THRESHOLD_HOURS + ' hours.\n\n' +
                'Subject: ' + c.Subject + '\n' +
                'Market: ' + c.PX_Market__c + '\n' +
                'Priority: ' + c.Priority
            );
            emails.add(email);
        }
        
        if (!staleCases.isEmpty()) {
            update staleCases;
        }
        
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }
    
    /**
     * Schedule the escalation job
     */
    public static void scheduleJob() {
        PX_CaseEscalationService job = new PX_CaseEscalationService();
        String cronExp = '0 0 * * * ?';
        System.schedule('PX Case Escalation Hourly', cronExp, job);
    }
}