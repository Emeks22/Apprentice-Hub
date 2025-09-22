# Decentralized Apprenticeship Platform Smart Contract

A blockchain-based mentorship platform that connects mentors and apprentices with automated payment processing, milestone tracking, and reputation management.

## Overview

This smart contract enables mentors to create structured learning programs and apprentices to enroll with secure, automated payments. The platform includes milestone-based progress tracking, escrow payments, and a review system for reputation building.

## Features

- **Program Management**: Mentors can create, manage, and update mentorship programs
- **Secure Enrollment**: Apprentices can enroll with automated payment processing
- **Milestone Tracking**: Progress-based learning with reward mechanisms
- **Escrow System**: Secure payment handling between parties
- **Review System**: Reputation building through peer reviews and ratings
- **Platform Fees**: Built-in revenue model with configurable platform fees
- **Emergency Controls**: Administrative functions for platform management

## Contract Architecture

### Core Data Structures

**Programs**
- Program details including mentor, pricing, capacity, and metadata
- Status tracking (Active, Paused, Completed, Cancelled)
- Rating and review aggregation

**Enrollments**
- Links apprentices to programs
- Payment and progress tracking
- Completion status management

**Milestones**
- Learning checkpoints with rewards
- Progress verification by mentors
- Automatic reward distribution

**Reviews**
- Peer feedback system
- Rating aggregation for reputation
- Mentor and apprentice perspectives

### Key Constants

- Platform Fee: 2% (200 basis points)
- Status Constants: Active (1), Paused (2), Completed (3), Cancelled (4)
- Enrollment Status: Pending (1), Active (2), Completed (3), Dropped (4)

## Core Functions

### Program Management

**create-program**
```clarity
(create-program title description duration-weeks max-apprentices price-per-week skills)
```
Creates a new mentorship program with specified parameters.

**update-program-status**
```clarity
(update-program-status program-id new-status)
```
Allows mentors to update their program status.

### Enrollment System

**enroll-in-program**
```clarity
(enroll-in-program program-id)
```
Enables apprentices to enroll in active programs with payment processing.

**complete-program**
```clarity
(complete-program program-id)
```
Marks program completion for apprentices.

### Milestone Management

**create-milestone**
```clarity
(create-milestone program-id title description week reward-amount)
```
Mentors create learning milestones with optional rewards.

**complete-milestone**
```clarity
(complete-milestone program-id milestone-id apprentice)
```
Mentors mark milestones as completed, triggering rewards.

### Review System

**leave-review**
```clarity
(leave-review program-id rating comment)
```
Enables users to leave reviews and ratings for completed programs.

## Read-Only Functions

- `get-program`: Retrieve program details by ID
- `get-enrollment`: Get enrollment details for specific apprentice and program
- `get-milestone`: Fetch milestone information
- `get-review`: Access review details
- `get-next-program-id`: Current program counter
- `get-total-programs`: Total programs created
- `get-platform-earnings`: Platform revenue tracking

## Administrative Functions

**withdraw-platform-earnings**
```clarity
(withdraw-platform-earnings)
```
Contract owner can withdraw accumulated platform fees.

**emergency-pause**
```clarity
(emergency-pause)
```
Emergency function to pause platform operations.

## Error Codes

- `ERR-NOT-AUTHORIZED` (401): Unauthorized access attempt
- `ERR-PROGRAM-NOT-FOUND` (404): Program doesn't exist
- `ERR-ALREADY-EXISTS` (409): Duplicate resource creation
- `ERR-INSUFFICIENT-PAYMENT` (402): Payment amount insufficient
- `ERR-PROGRAM-FULL` (429): Program at capacity
- `ERR-ENROLLMENT-NOT-FOUND` (404): Enrollment record missing
- `ERR-INVALID-STATUS` (400): Invalid status transition
- `ERR-MILESTONE-NOT-FOUND` (404): Milestone doesn't exist
- `ERR-MILESTONE-ALREADY-COMPLETED` (409): Milestone already finished
- `ERR-INVALID-DURATION` (400): Invalid time duration
- `ERR-INVALID-PAYMENT` (400): Invalid payment amount
- `ERR-PROGRAM-INACTIVE` (403): Program not active
- `ERR-UNAUTHORIZED-ACCESS` (403): Access denied
- `ERR-PROGRAM-ALREADY-COMPLETED` (409): Program already finished
- `ERR-INVALID-RATING` (400): Invalid rating value

## Payment Flow

1. **Enrollment**: Apprentice pays full program cost upfront
2. **Platform Fee**: 2% deducted for platform operations
3. **Mentor Payment**: Remaining 98% transferred to mentor immediately
4. **Milestone Rewards**: Additional payments for completed milestones
5. **Fee Withdrawal**: Platform owner can withdraw accumulated fees

## Security Features

- **Access Control**: Function-level authorization checks
- **Input Validation**: Parameter validation for all public functions
- **Status Verification**: State consistency enforcement
- **Escrow Protection**: Secure payment handling
- **Emergency Controls**: Administrative safety mechanisms

## Usage Examples

### Creating a Program
```clarity
(contract-call? .apprenticeship-platform create-program 
    "Web Development Bootcamp"
    "Learn full-stack web development with React and Node.js"
    u12
    u20
    u100
    (list "JavaScript" "React" "Node.js" "HTML" "CSS"))
```

### Enrolling in a Program
```clarity
(contract-call? .apprenticeship-platform enroll-in-program u1)
```

### Creating a Milestone
```clarity
(contract-call? .apprenticeship-platform create-milestone
    u1
    "Build First React Component"
    "Create a functional React component with props and state"
    u3
    u50)
```

### Leaving a Review
```clarity
(contract-call? .apprenticeship-platform leave-review
    u1
    u5
    "Excellent mentorship program with clear structure and helpful feedback")
```

## Deployment Requirements

- Stacks blockchain environment
- Clarity smart contract runtime
- STX tokens for payments and gas fees
- Contract owner wallet for administrative functions

## Development Setup

1. Deploy contract to Stacks testnet/mainnet
2. Set contract owner address
3. Configure platform fee parameters
4. Initialize global counters
5. Test core functionality with sample programs