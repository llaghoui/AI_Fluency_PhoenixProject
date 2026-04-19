import { LightningElement, track } from 'lwc';

export default class PxCaseHealth extends LightningElement {
    
    @track isLoading = false;
    @track errorMessage;
    
    // TODO: Replace with actual Apex call to get real metrics
    // Currently showing placeholder data
    @track metrics = {
        openCases: '—',
        breachedSLA: '—',
        paymentErrors: '—',
        resolvedToday: '—'
    };
    
    connectedCallback() {
        this.loadMetrics();
    }
    
    loadMetrics() {
        // TODO: Implement actual metrics query
        // Placeholder values
        this.metrics = {
            openCases: 147,
            breachedSLA: 23,
            paymentErrors: 47,
            resolvedToday: 8
        };
    }
}
