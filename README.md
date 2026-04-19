# Phoenix Technologies — Salesforce Implementation

## Project: Service Cloud + Experience Cloud + Agentforce

**Lead Architect:** Marcus Webb  
**Last Updated:** January 14, 2026  
**Project Status:** Active Development

---

## Overview

Service Cloud implementation for Phoenix Technologies S.A., a fintech serving customers across North and West Africa.

**Scope:**
- Service Cloud : Case management across 6 markets
- Experience Cloud : Partner onboarding portal
- Agentforce : FAQ Agent + Case Routing Agent
- Payment Integration : PowerCARD API integration
- Data Residency : Multi-market compliance (in progress)

## Markets

Morocco, Tunisia, Algeria, Senegal, Côte d'Ivoire, Egypt

## Architecture

Service Cloud case management with multi-market routing. Experience Cloud portal for partner registration and KYC document submission. Agentforce integration for customer-facing FAQ and internal case classification.

Payment integration uses REST callouts to Phoenix PowerCARD API for real-time payment verification.

## Deployment

SFDX-based deployment. See `scripts/deploy.sh` for deployment instructions and `scripts/README.md` for post-deployment setup.

## Documentation

See `/docs` folder for:
- `TECHNICAL_DEBT.md` : Known issues and improvement backlog
- `ARCHITECTURE_NOTES.md` : Design decisions and technical context
- `PROD_SNAPSHOT.md` : Current production org status
- `GIT_LOG.md` : Deployment history

## Contact

Marcus Webb — m.webb@phoenixtech.com