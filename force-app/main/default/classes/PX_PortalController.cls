/**
 * PX_PortalController
 * Experience Cloud — Partner Onboarding Portal Controller
 * 
 * Handles partner registration, KYC document upload, and onboarding workflow.
 * 
 * @author Marcus Webb
 * @date 2025-11-01
 * @last-modified 2026-01-14
 */
public without sharing class PX_PortalController {
    
    /**
     * Register a new partner
     * Called from the Experience Cloud registration LWC
     */
    @AuraEnabled
    public static Map<String, Object> registerPartner(Map<String, String> partnerData) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            Account partnerAccount = new Account(
                Name = partnerData.get('companyName'),
                BillingStreet = partnerData.get('address'),
                BillingCity = partnerData.get('city'),
                BillingCountry = partnerData.get('country'),
                Phone = partnerData.get('phone'),
                Website = partnerData.get('website'),
                PX_Market__c = partnerData.get('market'),
                PX_Partner_Status__c = 'Pending Review',
                PX_Registration_Date__c = Date.today(),
                RecordTypeId = getPartnerRecordTypeId()
            );
            
            insert partnerAccount;
            
            Contact primaryContact = new Contact(
                AccountId = partnerAccount.Id,
                FirstName = partnerData.get('contactFirstName'),
                LastName = partnerData.get('contactLastName'),
                Email = partnerData.get('contactEmail'),
                Phone = partnerData.get('contactPhone'),
                PX_Role__c = 'Primary Contact'
            );
            
            insert primaryContact;
            
            // TODO: Create portal user for this contact
            // TODO: Send welcome email in appropriate language
            // TODO: Trigger KYC workflow
            
            result.put('success', true);
            result.put('accountId', partnerAccount.Id);
            result.put('message', 'Registration successful');
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', e.getMessage());
        }
        
        return result;
    }
    
    /**
     * Upload KYC document
     */
    @AuraEnabled
    public static Map<String, Object> uploadKYCDocument(Id accountId, String fileName, 
                                                          String base64Data, String documentType) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            ContentVersion cv = new ContentVersion(
                Title = fileName,
                PathOnClient = fileName,
                VersionData = EncodingUtil.base64Decode(base64Data),
                FirstPublishLocationId = accountId
            );
            
            insert cv;
            
            // TODO: Create PX_KYC_Document__c record to track status
            // TODO: Trigger compliance review workflow
            
            result.put('success', true);
            result.put('documentId', cv.Id);
            
        } catch (Exception e) {
            result.put('success', false);
            result.put('message', e.getMessage());
        }
        
        return result;
    }
    
    /**
     * Get partner onboarding status
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getOnboardingStatus(Id accountId) {
        Account acc = [SELECT Id, Name, PX_Partner_Status__c, PX_Market__c,
                              PX_Registration_Date__c, PX_KYC_Status__c,
                              PX_Compliance_Status__c, PX_Go_Live_Date__c
                       FROM Account WHERE Id = :accountId];
        
        Map<String, Object> status = new Map<String, Object>{
            'partnerStatus' => acc.PX_Partner_Status__c,
            'kycStatus' => acc.PX_KYC_Status__c,
            'complianceStatus' => acc.PX_Compliance_Status__c,
            'goLiveDate' => acc.PX_Go_Live_Date__c,
            'market' => acc.PX_Market__c
        };
        
        Integer docCount = [SELECT COUNT() FROM ContentDocumentLink 
                           WHERE LinkedEntityId = :accountId];
        status.put('documentCount', docCount);
        
        status.put('requiredDocuments', getRequiredDocuments(acc.PX_Market__c));
        
        return status;
    }
    
    /**
     * Get required KYC documents per market
     */
    private static List<String> getRequiredDocuments(String market) {
        Map<String, List<String>> requirements = new Map<String, List<String>>{
            'Morocco' => new List<String>{
                'Registre de Commerce', 'Patente', 'CIN du gérant', 'Statuts de la société'
            }
        };
        
        List<String> docs = requirements.get(market);
        return docs != null ? docs : new List<String>{'Contact compliance team for requirements'};
    }
    
    /**
     * Get translated labels for portal
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getPortalLabels(String language) {
        Map<String, String> labels = new Map<String, String>{
            'welcome' => 'Welcome to Phoenix Partner Portal',
            'register' => 'Register Your Business',
            'upload_kyc' => 'Upload KYC Documents',
            'status' => 'Onboarding Status',
            'support' => 'Contact Support',
            'logout' => 'Log Out'
        };
        
        // TODO: Add French, Arabic translations
        return labels;
    }
    
    private static Id getPartnerRecordTypeId() {
        return Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
               .get('PX_Partner').getRecordTypeId();
    }
}