import { LightningElement, api, wire, track } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import verifyPayment from '@salesforce/apex/PX_PaymentIntegrationService.verifyPayment';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import PAYMENT_REF_FIELD from '@salesforce/schema/Case.PX_Payment_Reference__c';
import PAYMENT_STATUS_FIELD from '@salesforce/schema/Case.PX_Payment_Status__c';
import PAYMENT_AMOUNT_FIELD from '@salesforce/schema/Case.PX_Payment_Amount__c';
import PAYMENT_CURRENCY_FIELD from '@salesforce/schema/Case.PX_Payment_Currency__c';
import LAST_SYNC_FIELD from '@salesforce/schema/Case.PX_Last_Sync__c';
import MARKET_FIELD from '@salesforce/schema/Case.PX_Market__c';

const FIELDS = [
    PAYMENT_REF_FIELD,
    PAYMENT_STATUS_FIELD,
    PAYMENT_AMOUNT_FIELD,
    PAYMENT_CURRENCY_FIELD,
    LAST_SYNC_FIELD,
    MARKET_FIELD
];

export default class PxPaymentStatus extends LightningElement {
    @api recordId;
    
    @track isLoading = false;
    @track isVerifying = false;
    @track errorMessage;
    
    caseRecord;
    
    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredCase({ error, data }) {
        if (data) {
            this.caseRecord = data;
            this.errorMessage = undefined;
        } else if (error) {
            this.errorMessage = 'Failed to load case data';
            this.caseRecord = undefined;
        }
    }
    
    get paymentInfo() {
        if (!this.caseRecord) return null;
        
        return {
            reference: getFieldValue(this.caseRecord, PAYMENT_REF_FIELD),
            status: getFieldValue(this.caseRecord, PAYMENT_STATUS_FIELD),
            amount: getFieldValue(this.caseRecord, PAYMENT_AMOUNT_FIELD),
            currency: getFieldValue(this.caseRecord, PAYMENT_CURRENCY_FIELD),
            lastSync: getFieldValue(this.caseRecord, LAST_SYNC_FIELD)
        };
    }
    
    get statusClass() {
        if (!this.paymentInfo) return '';
        const status = this.paymentInfo.status;
        
        // BUG: status values are not consistent — sometimes uppercase from API,
        // sometimes title case, sometimes from picklist that doesn't exist
        if (status === 'COMPLETED' || status === 'Completed') return 'slds-theme_success';
        if (status === 'FAILED' || status === 'Failed') return 'slds-theme_error';
        if (status === 'PENDING' || status === 'Pending') return 'slds-theme_warning';
        return '';
    }
    
    handleVerify() {
        this.isVerifying = true;
        this.errorMessage = undefined;
        
        // Call broken verifyPayment — no error handling in Apex
        verifyPayment({ caseId: this.recordId })
            .then(result => {
                this.isVerifying = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Payment Verified',
                    message: 'Status: ' + result,
                    variant: 'success'
                }));
            })
            .catch(error => {
                this.isVerifying = false;
                // BUG: Exposes raw error messages to users
                this.errorMessage = error.body?.message || 'Verification failed';
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: this.errorMessage,
                    variant: 'error'
                }));
            });
    }
    
    handleRefresh() {
        // TODO: Force re-wire
        window.location.reload();
    }
}
