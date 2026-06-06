/**
 * PX_PaymentIntegrationServiceTest
 * Tests for payment integration service
 * 
 * @author Marcus Webb
 * @date 2025-11-22
 * @last-modified 2025-12-10
 */
@isTest
private class PX_PaymentIntegrationServiceTest {
    
    @isTest
    static void testSyncPaymentStatus_simple() {
        // Set up test data
        Case testCase = createPaymentCase();

        Test.setMock(HttpCalloutMock.class, new PaymentMockSuccess());

        Test.startTest();
        PX_PaymentIntegrationService.syncPaymentStatus(new List<Id>{testCase.Id});
        Test.stopTest();

        Case updatedCase = [SELECT PX_Payment_Status__c, PX_Payment_Amount__c, PX_Payment_Currency__c
                            FROM Case WHERE Id = :testCase.Id];
        System.assertEquals('COMPLETED', updatedCase.PX_Payment_Status__c);
        System.assertEquals(100.50, updatedCase.PX_Payment_Amount__c);
        System.assertEquals('MAD', updatedCase.PX_Payment_Currency__c);
    }

    @isTest
    static void testVerifyPayment_sendsPricingPayload() {
        Case testCase = createPaymentCase();

        Test.setMock(HttpCalloutMock.class, new PaymentMockSuccess());

        Test.startTest();
        String status = PX_PaymentIntegrationService.verifyPayment(testCase.Id);
        Test.stopTest();

        System.assertEquals('COMPLETED', status);
    }

    @isTest
    static void testGetPricingQuote_returnsPricingResponse() {
        Case testCase = createPaymentCase();

        Test.setMock(HttpCalloutMock.class, new PaymentMockSuccess());

        Test.startTest();
        PX_PaymentIntegrationService.PricingQuoteResponse quote = PX_PaymentIntegrationService.getPricingQuote(testCase.Id);
        Test.stopTest();

        System.assertEquals('TXN-20260515-001', quote.transactionId);
        System.assertEquals(102.00, quote.totalAmount);
        System.assertEquals('Gold', quote.pricingTier);
    }

    @isTest
    static void testGetTransactionDashboard_returnsLiveMockSummary() {
        Case testCase = createPaymentCase();

        Test.setMock(HttpCalloutMock.class, new PaymentMockSuccess());

        Test.startTest();
        PX_PaymentIntegrationService.TransactionDashboard dashboard = PX_PaymentIntegrationService.getTransactionDashboard(testCase.Id);
        Test.stopTest();

        System.assertEquals('PAY001', dashboard.paymentReference);
        System.assertEquals('Gold', dashboard.customerTier);
        System.assertNotEquals(null, dashboard.quote);
        System.assertEquals('TXN-20260515-001', dashboard.quote.transactionId);
        System.assert(dashboard.improvementNote.contains('Phoenix Pricing Mock API'));
    }

    @isTest
    static void testGetPricingQuote_providerErrorSurfacesAuraMessage() {
        Case testCase = createPaymentCase();

        Test.setMock(HttpCalloutMock.class, new PaymentMockProviderError());

        Test.startTest();
        try {
            PX_PaymentIntegrationService.getPricingQuote(testCase.Id);
            System.assert(false, 'Expected provider errors to surface as AuraHandledException');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Unable to retrieve pricing quote'));
            System.assert(e.getMessage().contains('HTTP 502'));
            System.assert(e.getMessage().contains('PROVIDER_ERROR'));
        }
        Test.stopTest();
    }

    // TODO interview exercise: Add tests for bulk sync limits, raw API log redaction,
    // bad JSON, missing payment reference, Algeria/Egypt endpoint routing, and LWC error states.

    private static Case createPaymentCase() {
        Contact c = new Contact(
            FirstName = 'Test',
            LastName = 'Customer',
            PX_Customer_ID__c = 'CUST001',
            PX_Customer_Tier__c = 'Gold'
        );
        insert c;

        Case testCase = new Case(
            Subject = 'Test payment case',
            ContactId = c.Id,
            PX_Payment_Reference__c = 'PAY001',
            PX_Market__c = 'Morocco',
            PX_Product_Category__c = 'Mobile Payment',
            PX_Payment_Amount__c = 100.50,
            PX_Payment_Currency__c = 'MAD'
        );
        insert testCase;

        return testCase;
    }

    private class PaymentMockSuccess implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            System.assert(req.getEndpoint().startsWith('callout:Phoenix_Pricing_Mock'));
            System.assertEquals('application/json', req.getHeader('Content-Type'));

            if (req.getMethod() == 'POST') {
                System.assert(
                    req.getEndpoint() == 'callout:Phoenix_Pricing_Mock/payments/verify' ||
                    req.getEndpoint() == 'callout:Phoenix_Pricing_Mock/pricing/quote',
                    'Unexpected POST endpoint: ' + req.getEndpoint()
                );
                System.assert(req.getBody().contains('"pricing_context"'), 'Pricing context should be included');
                System.assert(req.getBody().contains('"customer_tier":"Gold"'), 'Customer tier should be included');
            } else {
                System.assertEquals('GET', req.getMethod());
                System.assertEquals('callout:Phoenix_Pricing_Mock/payments/status/PAY001', req.getEndpoint());
            }

            res.setBody('{"status":"COMPLETED","verification_status":"COMPLETED","transaction_id":"TXN-20260515-001","amount":100.50,"currency":"MAD","base_fee":2.50,"tax_amount":0.50,"discount_amount":1.00,"total_amount":102.00,"exchange_rate":1.0,"pricing_tier":"Gold","priced_at":"2026-05-15T21:35:00Z"}');
            return res;
        }
    }

    private class PaymentMockProviderError implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            System.assertEquals('callout:Phoenix_Pricing_Mock/pricing/quote', req.getEndpoint());

            HttpResponse res = new HttpResponse();
            res.setStatusCode(502);
            res.setBody('{"error":"PROVIDER_ERROR","message":"Provider unavailable"}');
            return res;
        }
    }
}