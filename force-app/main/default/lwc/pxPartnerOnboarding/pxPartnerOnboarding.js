import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import registerPartner from '@salesforce/apex/PX_PortalController.registerPartner';
import getPortalLabels from '@salesforce/apex/PX_PortalController.getPortalLabels';

export default class PxPartnerOnboarding extends LightningElement {
    
    @track currentStep = 1;
    @track selectedLanguage = 'en';
    @track accountId;
    @track uploadedFiles = [];
    
    @track formData = {
        companyName: '',
        market: '',
        address: '',
        city: '',
        phone: '',
        contactFirstName: '',
        contactLastName: '',
        contactEmail: '',
        gdprConsent: false
    };
    
    @track labels = {
        companyInfo: 'Company Information',
        contactInfo: 'Contact Information'
    };
    
    // Only English and French — Arabic missing per the evidence
    languageOptions = [
        { label: 'English', value: 'en' },
        { label: 'Français', value: 'fr' }
    ];
    
    // Only 3 markets — same drift as the Apex code
    marketOptions = [
        { label: 'Morocco', value: 'Morocco' },
        { label: 'Tunisia', value: 'Tunisia' },
        { label: 'Senegal', value: 'Senegal' }
    ];
    
    acceptedFormats = ['.pdf', '.png', '.jpg', '.jpeg'];
    
    get isStepOne() { return this.currentStep === 1; }
    get isStepTwo() { return this.currentStep === 2; }
    get isStepThree() { return this.currentStep === 3; }
    
    /**
     * Determine if the selected market is an EU market (for GDPR consent display)
     * BUG: Uses && (AND) instead of || (OR)
     * This always returns false because market can't be both Spain AND Germany
     */
    get isEUMarket() {
        return this.formData.market === 'Spain' && this.formData.market === 'Germany';
    }
    
    connectedCallback() {
        this.loadLabels();
    }
    
    loadLabels() {
        getPortalLabels({ language: this.selectedLanguage })
            .then(result => {
                // BUG: result only has a few keys, most UI text uses hardcoded strings
                this.labels = { ...this.labels, ...result };
            })
            .catch(error => {
                console.error('Error loading labels', error);
            });
    }
    
    handleLanguageChange(event) {
        this.selectedLanguage = event.detail.value;
        this.loadLabels();
    }
    
    handleCompanyNameChange(event) {
        this.formData.companyName = event.detail.value;
    }
    
    handleMarketChange(event) {
        this.formData.market = event.detail.value;
    }
    
    handleAddressChange(event) {
        this.formData.address = event.detail.value;
    }
    
    handleCityChange(event) {
        this.formData.city = event.detail.value;
    }
    
    handlePhoneChange(event) {
        this.formData.phone = event.detail.value;
    }
    
    handleContactFirstNameChange(event) {
        this.formData.contactFirstName = event.detail.value;
    }
    
    handleContactLastNameChange(event) {
        this.formData.contactLastName = event.detail.value;
    }
    
    handleContactEmailChange(event) {
        this.formData.contactEmail = event.detail.value;
    }
    
    handleGDPRChange(event) {
        this.formData.gdprConsent = event.detail.checked;
    }
    
    goToStepTwo() {
        // BUG: No validation before moving to next step
        this.currentStep = 2;
    }
    
    goToStepOne() {
        this.currentStep = 1;
    }
    
    submitRegistration() {
        // BUG: No client-side validation
        // BUG: No loading indicator during submission
        registerPartner({ partnerData: this.formData })
            .then(result => {
                if (result.success) {
                    this.accountId = result.accountId;
                    this.currentStep = 3;
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Success',
                        message: 'Registration successful',
                        variant: 'success'
                    }));
                } else {
                    // BUG: Shows internal error messages directly to end users
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Error',
                        message: result.message,
                        variant: 'error'
                    }));
                }
            })
            .catch(error => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body.message,
                    variant: 'error'
                }));
            });
    }
    
    handleUploadFinished(event) {
        // Handler is incomplete — just tracks count, doesn't link to KYC Document object
        const uploadedFiles = event.detail.files;
        this.uploadedFiles = [...this.uploadedFiles, ...uploadedFiles];
        // TODO: Create PX_KYC_Document__c records
        // TODO: Trigger compliance workflow
    }
    
    finishRegistration() {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Welcome',
            message: 'Registration complete. You will receive an email shortly.',
            variant: 'success'
        }));
        // TODO: Navigate to onboarding status page
    }
}
