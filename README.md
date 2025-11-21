# InsurancePool - Decentralized Peer-to-Peer Insurance

A community-driven insurance platform built on the Stacks blockchain using Clarity smart contracts. InsurancePool enables peer-to-peer risk pooling with democratic claim voting, eliminating traditional insurance intermediaries and creating a transparent, community-governed mutual insurance system.

## Overview

InsurancePool reimagines insurance as a cooperative where policyholders collectively pool premiums and democratically vote on claim approvals. By leveraging blockchain technology and smart contracts, the platform eliminates claim processing bureaucracy, reduces overhead costs, and ensures transparent, fair claim resolution through community consensus.

## Key Features

### For Policyholders
- **Direct Policy Purchase**: Buy insurance coverage directly into the community pool
- **Flexible Coverage**: Choose coverage amounts and policy duration
- **Democratic Rights**: Vote on claims based on contribution weight
- **Claim Filing**: Submit claims with evidence for community review
- **Transparent Process**: Track claim voting and resolution in real-time
- **Community Ownership**: Share in the pool's success

### For the Community Pool
- **Risk Pooling**: Aggregate premiums for collective coverage
- **Weighted Voting**: Voting power proportional to contributions
- **Automated Payouts**: Smart contract-enforced claim payments
- **Transparent Governance**: All votes and decisions on-chain
- **Self-Sustaining**: No external intermediaries or administrators
- **Statistical Tracking**: Complete pool metrics and performance data

### Platform Features
- **Multi-Policy Support**: Various insurance types (health, property, travel, etc.)
- **Evidence-Based Claims**: Cryptographic hash storage for claim documentation
- **Voting Mechanism**: 66% approval threshold for claim acceptance
- **Contribution Tracking**: Complete history of premiums and earnings
- **Policy Management**: Active/inactive status tracking
- **Anti-Fraud**: Community review prevents fraudulent claims

## Architecture

### Data Structures

#### Policies
- Unique policy ID and holder identity
- Policy type classification
- Coverage amount and premium paid
- Start and expiry block heights
- Active status and claims history

#### Claims
- Policy reference and claimant identity
- Requested amount and description
- Evidence hash for off-chain documentation
- Vote tallies (for/against)
- Status tracking (pending/approved/rejected)
- Filing and resolution timestamps

#### Claim Votes
- Claim ID and voter identity
- Vote direction (support/oppose)
- Voting power (based on contributions)
- Vote timestamp

#### Pool Contributors
- Total premiums contributed
- Total claims received (earnings)
- Active policy count
- Claims voting participation

## Smart Contract Functions

### Policy Management

#### `purchase-policy`
```clarity
(purchase-policy (policy-type (string-ascii 32)) 
                 (coverage-amount uint) 
                 (premium-amount uint) 
                 (duration-blocks uint))
```
Purchase an insurance policy and contribute to the pool.

**Parameters:**
- `policy-type`: Type of coverage (e.g., "health", "property", "travel")
- `coverage-amount`: Maximum claim amount covered (micro-STX)
- `premium-amount`: Premium to pay into pool (micro-STX)
- `duration-blocks`: Policy duration in blocks (~144 blocks ≈ 1 day)

**Returns:** Policy ID

**Effects:**
- Adds premium to pool balance
- Creates contributor profile or updates existing
- Increments active policy count

**Example:**
```clarity
;; Purchase 1-year health insurance with 10 STX coverage for 1 STX premium
(contract-call? .insurancepool purchase-policy 
  "health" 
  u10000000 
  u1000000 
  u52560)  ;; ~365 days
;; => (ok u1)
```

#### `cancel-policy`
```clarity
(cancel-policy (policy-id uint))
```
Cancel an active policy (does not refund premium).

**Parameters:**
- `policy-id`: ID of policy to cancel

**Returns:** Success confirmation

**Restrictions:**
- Only policy holder can cancel
- Policy must be active

**Example:**
```clarity
(contract-call? .insurancepool cancel-policy u1)
;; => (ok true)
```

### Claims Management

#### `file-claim`
```clarity
(file-claim (policy-id uint) 
            (amount-requested uint) 
            (description (string-ascii 256)) 
            (evidence-hash (string-ascii 64)))
```
File an insurance claim against an active policy.

**Parameters:**
- `policy-id`: Policy to claim against
- `amount-requested`: Claim amount (must not exceed coverage)
- `description`: Detailed explanation of claim
- `evidence-hash`: SHA-256 hash of supporting evidence/documents

**Returns:** Claim ID

**Validations:**
- Caller must be policy holder
- Policy must be active
- Policy must not be expired
- Claim amount must not exceed coverage

**Example:**
```clarity
(contract-call? .insurancepool file-claim 
  u1 
  u5000000 
  "Medical expenses for emergency surgery - Hospital invoice attached" 
  "2f5a8b9c1d3e4f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b6c7d8e9f0")
;; => (ok u1)
```

#### `vote-on-claim`
```clarity
(vote-on-claim (claim-id uint) (vote-for bool))
```
Vote to approve or reject a pending claim.

**Parameters:**
- `claim-id`: Claim to vote on
- `vote-for`: true to approve, false to reject

**Returns:** Success confirmation

**Voting Power:** Weighted by total contributions to the pool

**Validations:**
- Voter must be a contributor
- Claim must be pending
- Voter cannot vote twice on same claim
- Voter must have contributed premiums

**Example:**
```clarity
;; Vote to approve claim
(contract-call? .insurancepool vote-on-claim u1 true)
;; => (ok true)

;; Vote to reject claim
(contract-call? .insurancepool vote-on-claim u2 false)
;; => (ok true)
```

#### `resolve-claim`
```clarity
(resolve-claim (claim-id uint))
```
Finalize voting and approve or reject claim based on results.

**Parameters:**
- `claim-id`: Claim to resolve

**Returns:** true if approved, false if rejected

**Approval Criteria:**
- Requires 66% of voting power to approve
- Must have received votes (no automatic approval)

**Effects (if approved):**
- Deducts claim amount from pool
- Updates claim status to "approved"
- Records resolution timestamp
- Increments total claims paid

**Effects (if rejected):**
- Updates claim status to "rejected"
- Records resolution timestamp
- No funds transferred

**Example:**
```clarity
(contract-call? .insurancepool resolve-claim u1)
;; => (ok true)  ;; Claim approved
;; or
;; => (ok false) ;; Claim rejected
```

### Read-Only Functions

#### `get-policy`
```clarity
(get-policy (policy-id uint))
```
Retrieve complete policy details.

**Returns:** Policy data structure or none

**Example:**
```clarity
(contract-call? .insurancepool get-policy u1)
;; => (some {holder: ST1..., policy-type: "health", coverage-amount: u10000000, ...})
```

#### `get-claim`
```clarity
(get-claim (claim-id uint))
```
Retrieve complete claim details including vote counts.

**Returns:** Claim data structure or none

#### `get-contributor`
```clarity
(get-contributor (contributor principal))
```
Get contributor statistics and participation data.

**Returns:** Contributor profile or none

**Data includes:**
- Total premiums contributed
- Total claims received
- Number of active policies
- Voting participation count

#### `get-pool-stats`
```clarity
(get-pool-stats)
```
Get overall pool statistics.

**Returns:**
```clarity
{
  pool-balance: uint,      ;; Current pool funds
  total-premiums: uint,    ;; Lifetime premiums collected
  total-claims-paid: uint  ;; Lifetime claims paid
}
```

**Example:**
```clarity
(contract-call? .insurancepool get-pool-stats)
;; => (ok {pool-balance: u50000000, total-premiums: u75000000, total-claims-paid: u25000000})
```

#### `get-vote`
```clarity
(get-vote (claim-id uint) (voter principal))
```
Check how a specific user voted on a claim.

**Returns:** Vote data or none

## Constants & Configuration

### Thresholds
- **Approval Threshold**: 66% of weighted votes required for claim approval
- **Minimum Voting Power**: Must have contributed premiums to vote

### Error Codes
- `u100` (`err-owner-only`): Operation restricted to policy holder
- `u101` (`err-not-found`): Entity not found (policy, claim, contributor)
- `u102` (`err-insufficient-funds`): Invalid amount or insufficient pool balance
- `u103` (`err-already-claimed`): Claim already processed
- `u104` (`err-claim-rejected`): Claim was rejected by community
- `u105` (`err-policy-expired`): Policy no longer active or past expiry
- `u106` (`err-already-voted`): Voter already cast vote on this claim

## Usage Examples

### Complete Insurance Workflow

```clarity
;; PHASE 1: Community Formation

;; Alice purchases health insurance
(contract-call? .insurancepool purchase-policy 
  "health" u10000000 u1000000 u52560)
;; => (ok u1)

;; Bob purchases property insurance
(contract-call? .insurancepool purchase-policy 
  "property" u50000000 u5000000 u52560)
;; => (ok u2)

;; Carol purchases travel insurance
(contract-call? .insurancepool purchase-policy 
  "travel" u5000000 u500000 u14400)  ;; ~100 days
;; => (ok u3)

;; PHASE 2: Claim Filing

;; Alice has a medical emergency and files claim
(contract-call? .insurancepool file-claim 
  u1 
  u7500000 
  "Emergency appendectomy at City Hospital" 
  "4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b")
;; => (ok u1)

;; PHASE 3: Community Voting

;; Bob reviews evidence and votes to approve
(contract-call? .insurancepool vote-on-claim u1 true)
;; => (ok true)

;; Carol reviews and also approves
(contract-call? .insurancepool vote-on-claim u1 true)
;; => (ok true)

;; PHASE 4: Claim Resolution

;; Anyone can trigger resolution after voting
(contract-call? .insurancepool resolve-claim u1)
;; => (ok true)  ;; Approved! Alice receives 7.5 STX

;; Check pool stats
(contract-call? .insurancepool get-pool-stats)
;; => (ok {pool-balance: u-1000000, total-premiums: u6500000, total-claims-paid: u7500000})
```

### Multi-Claim Scenario

```clarity
;; Bob files property damage claim
(contract-call? .insurancepool file-claim 
  u2 
  u30000000 
  "Roof damage from storm - repair estimate attached" 
  "7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f6a7b8")
;; => (ok u2)

;; Alice votes to approve (based on her contribution weight)
(contract-call? .insurancepool vote-on-claim u2 true)

;; Carol votes to reject (suspicious timing)
(contract-call? .insurancepool vote-on-claim u2 false)

;; More community members vote...

;; Resolve - if <66% approval, claim rejected
(contract-call? .insurancepool resolve-claim u2)
;; => (ok false)  ;; Rejected
```

### Contributor Statistics

```clarity
;; Check Alice's contribution history
(contract-call? .insurancepool get-contributor 'ST1AL1C3)
;; => (some {
;;      total-contributed: u1000000,
;;      total-earned: u7500000,
;;      active-policies: u1,
;;      claims-voted: u2
;;    })
```

## Governance Model

### Weighted Voting System

**Voting Power Calculation:**
```
Voting Power = Total Premiums Contributed
```

**Example:**
- Alice contributed 1 STX → 1,000,000 voting power
- Bob contributed 5 STX → 5,000,000 voting power
- Total voting power: 6,000,000
- Bob's influence: 83.3%

**Approval Threshold:**
```
Required Votes = (Total Votes Cast × 66) / 100
```

**Example:**
- Total votes: 6,000,000
- Required: 3,960,000 (66%)
- If Bob (5M) votes yes and Alice (1M) votes no:
  - Votes for: 5,000,000
  - Votes against: 1,000,000
  - Result: **APPROVED** (5M > 3.96M threshold)

### Anti-Gaming Mechanisms

1. **Contribution-Based Voting**: Cannot vote without contributing premiums
2. **One Vote Per Claim**: Prevents vote manipulation
3. **Supermajority Required**: 66% threshold prevents simple majority abuse
4. **Transparent Voting**: All votes visible on-chain
5. **Evidence Required**: Claims must include proof hash

## Economic Model

### Pool Sustainability

**Revenue Sources:**
- Premium payments from policyholders

**Expenditures:**
- Approved claims payouts

**Sustainability Equation:**
```
Pool Health = Total Premiums - Total Claims Paid

Positive: Pool is sustainable
Negative: Pool needs more contributors or premium adjustments
```

### Premium Pricing Strategies

**Example Pricing Models:**

**Conservative (Low Risk):**
```clarity
;; 10% premium for coverage
(purchase-policy "health" u10000000 u1000000 u52560)
```

**Balanced (Medium Risk):**
```clarity
;; 20% premium for coverage
(purchase-policy "property" u50000000 u10000000 u52560)
```

**Aggressive (High Risk):**
```clarity
;; 5% premium for coverage
(purchase-policy "travel" u5000000 u250000 u14400)
```

### Risk Management

**Diversification Benefits:**
- Multiple policy types spread risk
- Geographic distribution of policyholders
- Different coverage durations

**Pool Size Considerations:**
- Minimum pool size for sustainability
- Maximum claims-to-premium ratio
- Reserve requirements

## Security Considerations

### Access Control
- Only policy holders can file claims on their policies
- Only contributors can vote on claims
- Policy holders can only cancel their own policies
- No admin override on claim decisions

### Financial Security
- Pool balance validated before claim approval
- Claims cannot exceed policy coverage
- Expired policies cannot file claims
- No premium refunds on cancellation (prevents gaming)

### Voting Integrity
- One vote per contributor per claim
- Voting power cannot be manipulated
- Votes are immutable once cast
- Resolution requires actual votes (no default approval)

### Fraud Prevention
- Evidence hash required for all claims
- Community review process
- Supermajority approval threshold
- Transparent voting history
- Claim history tracked per policy

## Integration Examples

### Off-Chain Evidence Storage

```javascript
// Store claim evidence off-chain
const evidence = {
  claimId: 1,
  documents: ['invoice.pdf', 'medical_report.pdf'],
  photos: ['damage_photo1.jpg', 'damage_photo2.jpg'],
  timestamp: Date.now()
};

const encryptedEvidence = await encrypt(evidence, patientKey);
const evidenceHash = sha256(encryptedEvidence);

// Store in IPFS or secure database
await ipfs.store(evidenceHash, encryptedEvidence);

// File claim with hash
await contractCall({
  functionName: 'file-claim',
  functionArgs: [policyId, amount, description, evidenceHash]
});
```

### Voting Dashboard

```javascript
// Fetch pending claims for voting
async function getPendingClaims() {
  const claims = await fetchAllClaims();
  return claims.filter(c => c.status === 'pending');
}

// Display voting interface
async function displayClaimForVoting(claimId) {
  const claim = await contractCall('get-claim', [claimId]);
  const evidence = await ipfs.retrieve(claim.evidenceHash);
  
  // Show evidence and voting buttons
  renderClaimDetails(claim, evidence);
}
```

### Pool Analytics Dashboard

```javascript
// Calculate pool health metrics
async function getPoolHealth() {
  const stats = await contractCall('get-pool-stats');
  
  return {
    currentBalance: stats.poolBalance,
    lossRatio: stats.totalClaimsPaid / stats.totalPremiums,
    profitMargin: (stats.totalPremiums - stats.totalClaimsPaid) / stats.totalPremiums,
    sustainability: stats.poolBalance > 0 ? 'healthy' : 'needs-contributions'
  };
}
```

## Testing Recommendations

### Unit Tests
- [x] Policy purchase with valid parameters
- [x] Policy purchase with invalid amounts (should fail)
- [x] Claim filing by policy holder
- [x] Claim filing by non-holder (should fail)
- [x] Claim filing on expired policy (should fail)
- [x] Claim amount exceeding coverage (should fail)
- [x] Voting by contributor
- [x] Voting by non-contributor (should fail)
- [x] Double voting prevention
- [x] Claim resolution with approval
- [x] Claim resolution with rejection
- [x] Policy cancellation
- [x] Pool balance calculations

### Integration Tests
- [ ] Complete workflow: purchase → claim → vote → resolve
- [ ] Multiple policies from same holder
- [ ] Multiple claims on same policy
- [ ] Concurrent voting from multiple contributors
- [ ] Pool depletion scenario
- [ ] Policy expiry during claim process

### Economic Tests
- [ ] Pool sustainability under various claim rates
- [ ] Voting power distribution scenarios
- [ ] Edge case: exactly 66% approval
- [ ] Large claim vs small pool balance
- [ ] Multiple simultaneous claims

### Security Tests
- [ ] Claim filing authorization
- [ ] Vote manipulation attempts
- [ ] Pool balance manipulation attempts
- [ ] Expired policy claims
- [ ] Negative amount handling

## Known Limitations & Future Enhancements

### Current Limitations
1. **No Premium Refunds**: Cancelled policies don't refund premiums
2. **No Partial Claims**: Can't file multiple claims totaling coverage
3. **Simple Voting**: Binary approve/reject only
4. **No Appeal Process**: Rejected claims are final
5. **No Risk Assessment**: Premium pricing is manual
6. **No Reinsurance**: Pool can become insolvent
7. **Single Currency**: Only STX supported

### Planned Enhancements
- [ ] Partial premium refunds for early cancellation
- [ ] Multiple claims up to coverage limit
- [ ] Tiered voting (approve/reject/needs-more-info)
- [ ] Appeal mechanism for rejected claims
- [ ] Automated risk-based premium calculation
- [ ] Reinsurance pool mechanism
- [ ] Multi-token support (SIP-010)
- [ ] Oracle integration for claim verification
- [ ] Actuarial data integration
- [ ] Dynamic pricing based on pool health
- [ ] Staking rewards for voters
- [ ] Reputation system for claim accuracy
- [ ] Policy transferability
- [ ] Group policies for organizations

## Deployment

### Prerequisites
- Clarinet CLI
- Stacks wallet with STX
- Off-chain evidence storage system

### Deployment Steps

```bash
# 1. Test locally
clarinet test

# 2. Check contract
clarinet check

# 3. Deploy to testnet
clarinet deploy --testnet

# 4. Initialize (if needed)
clarinet console --testnet

# 5. Production deployment
clarinet deploy --mainnet
```

## Regulatory Considerations

**Important:** This is an experimental peer-to-peer mutual insurance protocol. Depending on jurisdiction:

- May require insurance licensing
- Must comply with local insurance regulations
- May need actuarial oversight
- Consider securities law implications
- Requires proper legal structure (DAO, cooperative, etc.)

**Consult legal and insurance regulatory experts before production use.**

## License

MIT License - See LICENSE file for details

## Disclaimer

This smart contract is provided for educational purposes. It is NOT a complete insurance solution and does not replace professional insurance products. Users must:

- Understand smart contract risks
- Verify pool sustainability
- Review all claims evidence
- Consider regulatory requirements
- Maintain adequate reserves
- Implement proper governance

## Support & Contributing

- GitHub: [repository-url]
- Documentation: [docs-link]
- Discord: [community-link]
- Security: security@example.com

## Acknowledgments

Inspired by mutual insurance principles, cooperative governance, and blockchain transparency. Built for a more equitable insurance future.
