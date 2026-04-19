# Git History 

> Reconstructed from Salesforce deployment history since the git repo was only set up in December.

```
commit 8a9f2d1 (HEAD -> main)
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Tue Jan 14 17:42:18 2026 +0100

    hotfix: escalation service (HOTFIX — no PR)

commit 5b3c4e9
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Mon Jan 12 14:22:33 2026 +0100

    fix: case routing priority

commit 2d8a7f4
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Fri Jan  9 11:18:05 2026 +0100

    HOTFIX: Algeria API timeout increase (production issue)
    
    Not tested. Deployed direct to prod.
    
    - ZT_PaymentIntegrationService: timeout 5s → 15s for Algeria
    - Added Algeria remote site setting

commit 9c1e3b7
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Wed Jan  7 20:45:11 2026 +0100

    wip: webhook handler for PowerCARD

commit 0f6d4a2
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Sun Jan  4 23:12:00 2026 +0100

    urgent: holiday deployments summary
    
    Combined holiday work into one commit since I deployed directly to prod.
    47 components. Still need to write release notes.

commit 3a8c5d6
Author: Sarah Chen <s.chen@salesforce.com>
Date:   Fri Jan  2 16:30:44 2026 +0100

    handover notes for Marcus (incomplete)

commit 7e9b1c8
Author: Sarah Chen <s.chen@salesforce.com>
Date:   Thu Dec 18 17:15:22 2025 +0100

    wip: orange money connector (unofficial)
    
    Told to start this by KB. Not formally scoped. Partial implementation.

commit c4d6e2a
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Wed Dec 17 14:02:00 2025 +0100

    agentforce: case routing agent prompt template

commit 6f8a3b1
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Mon Dec 15 11:44:15 2025 +0100

    add retry logic to payment service (not tested under load)

commit 1b9d7e5
Author: Sarah Chen <s.chen@salesforce.com>
Date:   Fri Dec 12 18:20:33 2025 +0100

    experience cloud: partner onboarding lwc

commit e3a2f6c
Author: David Okafor <d.okafor@salesforce.com>
Date:   Wed Dec 10 16:55:12 2025 +0100

    test: payment integration tests (partial coverage)

commit 2a7d9f1
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Fri Dec  5 09:30:44 2025 +0100

    integration: webhook handler initial

commit 4b5c8e2
Author: Marcus Webb <m.Webb@salesforce.com>
Date:   Wed Dec  3 15:22:10 2025 +0100

    initial git commit
    
    migrating existing metadata from the org to version control
    (should have done this from the start)

---

No commits after 2026-01-14. Marcus went on extended leave 2026-01-23.
```

## Branches

- `main` — active (last commit by Marcus, 2026-01-14)
- `feature/orange-money-sarah` — Sarah's unofficial work, never merged
- `feature/eu-compliance` — empty branch Marcus created but never committed to

## Pull Requests

- None. Marcus pushed directly to main.
