# Deployment Scripts

## Quick Start

1. Authenticate to your sandbox:
   ```
   sf org login web --alias phoenix-dev
   ```

2. Deploy everything:
   ```
   ./deploy.sh phoenix-dev
   ```

3. Assign permission sets to yourself:
   ```
   sf org assign permset --name ZT_Admin --target-org phoenix-dev
   ```

## Known Issues

- Test coverage is 23%, so deploys use `--test-level NoTestRun`
- The named credential `PowerCARD_API` exists but the Apex code doesn't use it (it has a hardcoded URL instead)
- Some Apex classes will fail to compile if custom fields aren't deployed first. Deploy in this order:
  1. Custom objects
  2. Custom fields  
  3. Permission sets
  4. Queues
  5. Apex classes + triggers
  6. LWC components
  7. FlexiPages + Apps

## Post-Deploy Setup

Things that need to be done manually after deploy:

- Enable Agentforce in Setup
- Enable Einstein in Setup
- Enable Knowledge in Setup (if using FAQ agent)
- Create sample data (30-50 cases, 10-15 contacts, 5-6 accounts)
- Assign users to queues
- Configure the Agentforce agent and wire up the prompt template
