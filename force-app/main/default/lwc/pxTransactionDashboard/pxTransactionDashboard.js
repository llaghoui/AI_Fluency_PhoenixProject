import { LightningElement, api } from 'lwc';
import getTransactionDashboard from '@salesforce/apex/PX_PaymentIntegrationService.getTransactionDashboard';

export default class PxTransactionDashboard extends LightningElement {
    dashboard;
    errorMessage;
    lastErrorObject;
    refreshCount = 0;
    requestHistory = [];
    isLoading = false;
    _recordId;

    @api
    get recordId() {
        return this._recordId;
    }

    set recordId(value) {
        this._recordId = value;

        if (value) {
            this.loadDashboard();
        }
    }

    get quote() {
        return this.dashboard?.quote;
    }

    get hasDashboard() {
        return Boolean(this.dashboard);
    }

    get statusClass() {
        const status = this.displayStatus;

        if (status === 'COMPLETED' || status === 'Completed') return 'slds-theme_success';
        if (status === 'FAILED' || status === 'Failed') return 'slds-theme_error';
        if (status === 'PENDING' || status === 'Pending') return 'slds-theme_warning';
        return '';
    }

    get displayPaymentReference() {
        return this.dashboard?.paymentReference || this.quote?.transactionId || '-';
    }

    get displayMarketProduct() {
        return [this.dashboard?.market, this.dashboard?.productCode].filter(Boolean).join(' - ') || '-';
    }

    get displayStatus() {
        return this.dashboard?.status || this.quote?.verificationStatus || '-';
    }

    get displayLastSync() {
        return this.dashboard?.lastSync || this.quote?.pricedAt || '-';
    }

    get displayCustomerTier() {
        return this.dashboard?.customerTier || '-';
    }

    get displayPricingTier() {
        return this.quote?.pricingTier || '-';
    }

    get displayVerificationStatus() {
        return this.quote?.verificationStatus || '-';
    }

    get displayTransactionId() {
        return this.quote?.transactionId || '-';
    }

    get displayPricedAt() {
        return this.quote?.pricedAt || '-';
    }

    get rawDashboardPayload() {
        if (!this.dashboard) {
            return '-';
        }

        return JSON.stringify(this.dashboard, null, 2);
    }

    get displayExchangeRate() {
        return this.quote?.exchangeRate ?? '-';
    }

    get formattedAmount() {
        return this.formatMoney(
            this.dashboard?.amount ?? this.quote?.amount,
            this.dashboard?.currencyCode || this.quote?.currencyCode
        );
    }

    get formattedBaseFee() {
        return this.formatMoney(this.quote?.baseFee, this.quote?.currencyCode);
    }

    get formattedTaxAmount() {
        return this.formatMoney(this.quote?.taxAmount, this.quote?.currencyCode);
    }

    get formattedDiscountAmount() {
        return this.formatMoney(this.quote?.discountAmount, this.quote?.currencyCode);
    }

    get formattedTotalAmount() {
        return this.formatMoney(this.quote?.totalAmount, this.quote?.currencyCode);
    }

    handleRefresh() {
        this.refreshCount += 1;
        this.loadDashboard();
    }

    loadDashboard() {
        if (!this.recordId) {
            return;
        }

        // TODO interview exercise: this grows during repeated refreshes and is never used for stale response protection.
        this.requestHistory.push({
            recordId: this.recordId,
            requestedAt: new Date().toISOString()
        });

        this.isLoading = true;
        getTransactionDashboard({ caseId: this.recordId })
            .then((data) => {
                this.dashboard = data;
                this.errorMessage = undefined;
                this.lastErrorObject = undefined;
            })
            .catch((error) => {
                this.dashboard = undefined;
                this.errorMessage = this.reduceError(error);
                this.lastErrorObject = JSON.stringify(error);
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    formatMoney(value, currencyCode) {
        if (value === null || value === undefined) {
            return '-';
        }

        return `${value} ${currencyCode || ''}`.trim();
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map((entry) => entry.message).join(', ');
        }

        return error?.body?.message || error?.message || 'Unable to load transaction dashboard';
    }
}
