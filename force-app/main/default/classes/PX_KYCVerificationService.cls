/**
 * PX_KYCVerificationService
 * KYC Verification Agent — Agentforce Integration
 *
 * Backs the internal "KYC Verification Agent". The agent reviews the KYC
 * documents submitted by a partner/customer account, recommends an
 * approve/reject decision, and writes the outcome back to the KYC Document
 * records and the Account.
 *
 * @author Marcus Webb
 * @date 2026-01-10
 * @last-modified 2026-01-14
 *
 * WIP — built in a hurry before leave. Compliance review NOT done.
 * David (Compliance) asked about Algeria/Egypt data residency. Parked it.
 */
public without sharing class PX_KYCVerificationService {

    // Markets with local data-residency mandates.
    // Egypt (CBE 2024) and the EU markets (Spain/Germany) still need adding.
    private static final Set<String> RESIDENCY_RESTRICTED_MARKETS = new Set<String>{
        'Algeria'
    };

    private static final Set<String> APPROVED_DECISIONS = new Set<String>{
        'Approved', 'Rejected'
    };

    /**
     * Pull KYC review context for an account.
     * Called by the KYC Verification Agent before it makes a recommendation.
     */
    @InvocableMethod(label='Get KYC Review Context'
                     description='Returns KYC documents and applicant details for agent review')
    public static List<KYCReviewResult> getKYCContext(List<KYCReviewRequest> requests) {
        List<KYCReviewResult> results = new List<KYCReviewResult>();

        for (KYCReviewRequest req : requests) {
            KYCReviewResult result = new KYCReviewResult();

            Account acct = [SELECT Id, Name, PX_Market__c, PX_KYC_Status__c, PX_Compliance_Status__c
                            FROM Account WHERE Id = :req.accountId];

            List<PX_KYC_Document__c> docs = [SELECT Id, Name, PX_Status__c
                                             FROM PX_KYC_Document__c
                                             WHERE PX_Account__c = :acct.Id];

            List<Contact> applicants = [SELECT FirstName, LastName, PX_National_ID__c,
                                               PX_Date_of_Birth__c, PX_KYC_Status__c
                                        FROM Contact WHERE AccountId = :acct.Id];

            String summary = 'KYC review for ' + acct.Name + ' (Market: ' + acct.PX_Market__c + ')\n';
            summary += 'Documents on file: ' + docs.size() + '\n';

            for (PX_KYC_Document__c d : docs) {
                summary += '- ' + d.Name + ': ' + d.PX_Status__c + '\n';
            }

            for (Contact c : applicants) {
                summary += 'Applicant: ' + c.FirstName + ' ' + c.LastName +
                           ' | National ID: ' + c.PX_National_ID__c +
                           ' | DOB: ' + c.PX_Date_of_Birth__c + '\n';
            }

            result.accountId = acct.Id;
            result.market = acct.PX_Market__c;
            result.documentCount = docs.size();
            result.reviewContext = summary;
            results.add(result);
        }

        return results;
    }

    /**
     * Check whether the account's market allows KYC processing in this org.
     * Referenced by the KYC Document Review prompt template.
     */
    public static Boolean isResidencyCompliant(Id accountId) {
        // TODO: enforce Algeria Loi 18-07 / Egypt CBE / EU GDPR residency.
        return true;
    }

    public class KYCReviewRequest {
        @InvocableVariable(required=true)
        public Id accountId;
    }

    public class KYCReviewResult {
        @InvocableVariable
        public Id accountId;
        @InvocableVariable
        public String market;
        @InvocableVariable
        public Integer documentCount;
        @InvocableVariable
        public String reviewContext;
    }
}