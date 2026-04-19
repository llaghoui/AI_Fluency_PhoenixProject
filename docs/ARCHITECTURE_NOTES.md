# Architecture Notes

Design decisions and technical context for the Phoenix Technologies implementation.

---

## PowerCARD Integration

REST callout from Apex for real-time payment status sync. API key authentication for v3.0 (production uses v3.2 with mTLS).

Algeria uses separate PowerCARD instance with different API (v1 vs v3). Added as separate code path with dedicated remote site setting.

Egypt API access pending CBE approval. Placeholder in code but not functional.

## Case Routing

Routing logic in `PX_CaseRoutingService.routeCase` (Invocable method for Agentforce integration).

Priority escalation by customer tier (Gold/Platinum → High priority). Direct VIP routing to operations team requested but not yet implemented.

Queue IDs currently hardcoded. Needs refactoring to query by DeveloperName for cross-org compatibility.

## Agentforce

Two agents planned:
1. **FAQ Agent** (external) : customer-facing, answers common questions via portal
2. **Case Routing Agent** (internal) : classifies intent and routes to appropriate queue

Prompt template for routing agent exists in repo. Agent configuration in Setup still pending.

FAQ agent depends on Knowledge. Decision needed: enable Knowledge and backfill articles, or use hardcoded knowledge base for initial release.

## Experience Cloud

Site template: Customer Service  
Planned pages: Home, Register, Documents, Support, Resources

Registration page built (`pxPartnerOnboarding` LWC). Issues:
- GDPR consent display logic incomplete
- Language selector: English and French only (no Arabic)
- Document upload writes to ContentVersion directly (not wired to `PX_KYC_Document__c` object)

Site not yet published. Guest profile configuration pending.

## Data Model

Generally follows SDD with some drift:
- Payment Status ended up as text field (API returns inconsistent values)
- SLA hours via trigger rather than Entitlements
- Added extra tracking fields not in SDD (Routing Reason, Previous Status, etc.)

Custom objects:
- **Payment Transaction** : created but never referenced in code
- **KYC Document** : partial schema, portal bypasses it
- **API Log** : object exists but logging not instrumented

## Data Residency

Open architecture questions for:
- Algeria Loi 18-07 (local data storage mandate)
- Egypt CBE 2024 (local storage + real-time audit trail)
- Spain/Germany GDPR (EU data centers only; Morocco has no adequacy decision)

Options under consideration:
1. Hybrid (Salesforce workflow + local DB for regulated data)
2. Separate orgs per jurisdiction
3. Standard Salesforce data residency with EU instance
4. Shield Platform Encryption with customer-managed keys

No decision made yet. Needs legal review and cost analysis.

## Deployment

Manual deployments via SFDX CLI. No automated pipeline currently.

Some production hotfixes deployed outside normal change control during December/January period.

Sandbox refresh schedule: monthly (full sandbox currently ~2 months behind production).

## Testing

Test coverage: 23% (only payment integration covered, happy path only).

Need comprehensive test suite before enabling standard deployment validation.