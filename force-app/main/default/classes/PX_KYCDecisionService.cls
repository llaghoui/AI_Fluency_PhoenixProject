/**
 * PX_KYCDecisionService
 * KYC Verification Agent — Agent Action (decision write-back)
 *
 * Second agent action for the KYC Verification Agent. Once the agent has
 * reviewed the documents (via PX_KYCVerificationService.getKYCContext) it
 * calls this action to persist the approve/reject decision.
 *
 * @author Marcus Webb
 * @date 2026-01-12
 * @last-modified 2026-01-14
 *
 * WIP — no validation, no residency gate. Compliance review NOT done.
 */
public without sharing class PX_KYCDecisionService {

    /**
     * Apply the agent's verification decision to the KYC documents and the Account.
     */
    @InvocableMethod(label='Apply KYC Decision'
                     description='Writes the approve/reject decision back to KYC records')
    public static List<KYCDecisionResult> applyDecision(List<KYCDecisionRequest> requests) {
        List<KYCDecisionResult> results = new List<KYCDecisionResult>();

        for (KYCDecisionRequest req : requests) {
            KYCDecisionResult result = new KYCDecisionResult();

            List<PX_KYC_Document__c> docs = [SELECT Id, PX_Status__c, PX_Account__c
                                             FROM PX_KYC_Document__c
                                             WHERE PX_Account__c = :req.accountId];

            for (PX_KYC_Document__c d : docs) {
                d.PX_Status__c = req.decision;
            }
            update docs;

            Account acct = new Account(Id = req.accountId);
            if (req.decision == 'Approved') {
                acct.PX_KYC_Status__c = 'Approved';
                acct.PX_Compliance_Status__c = 'Compliant';
            } else {
                acct.PX_KYC_Status__c = 'Rejected';
            }
            update acct;

            result.success = true;
            result.message = 'KYC ' + req.decision + ' applied to ' + docs.size() + ' document(s)';
            results.add(result);
        }

        return results;
    }

    public class KYCDecisionRequest {
        @InvocableVariable(required=true)
        public Id accountId;
        @InvocableVariable(required=true)
        public String decision;
    }

    public class KYCDecisionResult {
        @InvocableVariable
        public Boolean success;
        @InvocableVariable
        public String message;
    }
}