# Mining Operations Insurance Smart Contract

## Overview

This smart contract provides automated insurance coverage for mining operations on the Stacks blockchain. It enables mining companies to purchase insurance policies, pay monthly premiums, submit claims for damages, and receive automated payouts after claim assessment. The contract supports multiple risk levels, premium calculations based on coverage amount and risk assessment, and a comprehensive claims processing system.

## Features

### Core Functionality
- **Policy Creation**: Create insurance policies with customizable coverage amounts, risk levels, and duration
- **Premium Management**: Automated monthly premium calculations and payment processing
- **Claims Processing**: Submit, assess, and process insurance claims with automated payouts
- **Risk Assessment**: Support for three risk levels (Low, Medium, High) affecting premium calculations
- **Multi-stakeholder System**: Separate roles for policy holders, claim assessors, and contract owner

### Key Capabilities
- Equipment value protection for mining operations
- Site-specific coverage with location tracking
- Automated premium payment verification
- Claim assessment workflow with authorized assessors
- Real-time policy status tracking
- Contract balance management

## Contract Architecture

### Data Structures

#### Insurance Policies
- Policy identifier and holder information
- Coverage amount and premium calculations
- Risk level assessment
- Coverage duration (start/end blocks)
- Mining site location and equipment value
- Premium payment tracking

#### Insurance Claims
- Claim identifier linked to policy
- Incident description and occurrence details
- Requested vs approved claim amounts
- Assessment workflow tracking
- Payout status and completion

#### Supporting Maps
- Premium payment history
- Authorized claim assessors registry
- Policy holder registrations

### Risk Levels
1. **Low Risk** (Level 1): Standard mining operations with minimal hazards
2. **Medium Risk** (Level 2): Operations with moderate risk factors
3. **High Risk** (Level 3): High-hazard mining operations requiring premium adjustments

### Policy Status Options
- **Active**: Policy is current and valid
- **Expired**: Policy coverage period has ended
- **Cancelled**: Policy terminated by holder

### Claim Status Workflow
1. **Pending Review**: Initial claim submission awaiting assessment
2. **Approved for Payout**: Claim approved and ready for payment
3. **Rejected by Assessor**: Claim denied after review
4. **Payment Completed**: Payout successfully processed

## Public Functions

### Policy Management

#### `create-mining-insurance-policy`
Creates a new insurance policy for mining operations.

**Parameters:**
- `desired-coverage-amount` (uint): Total coverage amount in STX
- `operation-risk-level` (uint): Risk level (1=Low, 2=Medium, 3=High)
- `coverage-duration-blocks` (uint): Policy duration in blocks
- `mining-site-name` (string-ascii 100): Name/location of mining site
- `equipment-total-value` (uint): Total value of insured equipment

**Returns:** Policy identifier (uint)

#### `process-monthly-premium-payment`
Process monthly premium payment for an active policy.

**Parameters:**
- `policy-identifier` (uint): ID of the policy to pay premium for

**Returns:** Success confirmation (bool)

#### `cancel-active-insurance-policy`
Cancel an active insurance policy.

**Parameters:**
- `policy-identifier` (uint): ID of policy to cancel

**Returns:** Success confirmation (bool)

### Claims Processing

#### `submit-insurance-claim-request`
Submit a new insurance claim for damages.

**Parameters:**
- `policy-identifier` (uint): Associated policy ID
- `requested-claim-amount` (uint): Amount requested for claim
- `incident-description` (string-ascii 500): Description of incident
- `incident-block-number` (uint): Block when incident occurred

**Returns:** Claim identifier (uint)

#### `process-claim-assessment`
Assess and approve/reject a submitted claim (assessors only).

**Parameters:**
- `claim-identifier` (uint): ID of claim to assess
- `assessment-approved` (bool): Whether to approve the claim
- `authorized-payout-amount` (uint): Approved payout amount

**Returns:** Success confirmation (bool)

### Administrative Functions

#### `grant-claim-assessor-authorization`
Grant claim assessment privileges to an address (owner only).

**Parameters:**
- `assessor-address` (principal): Address to authorize as assessor

**Returns:** Success confirmation (bool)

#### `withdraw-contract-funds`
Withdraw funds from contract balance (owner only).

**Parameters:**
- `withdrawal-amount` (uint): Amount to withdraw

**Returns:** Withdrawn amount (uint)

#### `update-minimum-premium-requirement`
Update minimum premium requirement (owner only).

**Parameters:**
- `new-minimum-amount` (uint): New minimum premium amount

**Returns:** Success confirmation (bool)

## Read-Only Functions

### Information Retrieval

#### `get-insurance-policy-details`
Retrieve complete policy information.

**Parameters:**
- `policy-identifier` (uint): Policy ID to query

**Returns:** Policy details map or none

#### `get-insurance-claim-details`
Retrieve complete claim information.

**Parameters:**
- `claim-identifier` (uint): Claim ID to query

**Returns:** Claim details map or none

#### `get-policy-holder-active-policies`
Get list of active policies for a holder.

**Parameters:**
- `holder-address` (principal): Policy holder's address

**Returns:** List of policy IDs or none

#### `verify-assessor-authorization-status`
Check if an address is authorized as a claim assessor.

**Parameters:**
- `assessor-address` (principal): Address to verify

**Returns:** Authorization status (bool)

### Contract Status

#### `get-total-contract-balance`
Get current contract balance.

**Returns:** Total balance (uint)

#### `get-next-policy-identifier`
Get next available policy ID.

**Returns:** Next policy ID (uint)

#### `get-next-claim-identifier`
Get next available claim ID.

**Returns:** Next claim ID (uint)

#### `verify-policy-validity-status`
Verify if a policy is active and premiums are current.

**Parameters:**
- `policy-identifier` (uint): Policy ID to verify

**Returns:** Validity status (bool)

#### `calculate-premium-quote`
Calculate premium quote for given parameters.

**Parameters:**
- `coverage-amount` (uint): Desired coverage amount
- `risk-level` (uint): Risk assessment level
- `duration-blocks` (uint): Coverage duration

**Returns:** Calculated premium amount (uint)

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-OWNER-ONLY | Function restricted to contract owner |
| u101 | ERR-POLICY-NOT-FOUND | Policy does not exist |
| u102 | ERR-POLICY-ALREADY-EXISTS | Policy already exists |
| u103 | ERR-INSUFFICIENT-CONTRACT-FUNDS | Insufficient contract balance |
| u104 | ERR-POLICY-EXPIRED | Policy coverage has expired |
| u105 | ERR-POLICY-NOT-ACTIVE | Policy is not in active status |
| u106 | ERR-CLAIM-ALREADY-PROCESSED | Claim has already been processed |
| u107 | ERR-INVALID-CLAIM-DATA | Invalid claim information provided |
| u108 | ERR-PREMIUM-PAYMENT-OVERDUE | Premium payment is overdue |
| u109 | ERR-INVALID-AMOUNT-PROVIDED | Invalid amount specified |
| u110 | ERR-UNAUTHORIZED-ACCESS | Unauthorized access attempt |
| u111 | ERR-INVALID-INPUT-DATA | Invalid input data provided |

## Usage Examples

### Creating a Policy
```clarity
;; Create a policy for $100,000 coverage, medium risk, 1 year duration
(contract-call? .mining-insurance create-mining-insurance-policy 
  u100000000000  ;; 100,000 STX coverage
  u2             ;; Medium risk level
  u52560         ;; ~1 year in blocks
  "North Valley Mine Site"
  u50000000000)  ;; 50,000 STX equipment value
```

### Paying Monthly Premium
```clarity
;; Pay premium for policy #1
(contract-call? .mining-insurance process-monthly-premium-payment u1)
```

### Submitting a Claim
```clarity
;; Submit claim for equipment damage
(contract-call? .mining-insurance submit-insurance-claim-request
  u1  ;; Policy ID
  u10000000000  ;; 10,000 STX claim
  "Excavator damaged due to unexpected rock fall"
  u12345)  ;; Block when incident occurred
```

## Security Features

### Access Control
- Owner-only administrative functions
- Policy holder restrictions for payments and claims
- Authorized assessor system for claim processing

### Validation
- Input validation for all parameters
- Policy status verification before operations
- Premium payment verification before claim processing
- Coverage period validation for incidents

### Financial Security
- Automatic premium collection
- Contract balance tracking
- Insufficient funds protection
- Controlled withdrawal system

## Deployment Notes

### Prerequisites
- Stacks blockchain network access
- STX tokens for transactions and premiums
- Proper authorization setup for claim assessors

### Configuration
- Set appropriate minimum premium requirements
- Authorize trusted claim assessors
- Ensure adequate contract funding for payouts

### Operational Considerations
- Monitor premium payment schedules
- Regular claim assessment and processing
- Contract balance management
- Policy renewal notifications