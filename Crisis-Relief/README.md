# Humanitarian Aid Distribution Platform Contract

A transparent blockchain-based system for managing refugee assistance programs built on the Stacks blockchain using Clarity smart contracts.

## Overview

This platform enables secure beneficiary registration, donation tracking, resource inventory management, and equitable aid distribution with priority-based allocation. All transactions are recorded on-chain, ensuring transparency and accountability in humanitarian operations.

## Features

- Beneficiary registration and verification system
- Multi-category resource inventory management
- Transparent donation tracking
- Priority-based aid allocation
- Staff authorization and role management
- Platform pause capability for emergency control
- Comprehensive audit trail for all transactions

## Core Components

### Beneficiary Management

Beneficiaries can register with personal information including name, age, household size, location, and urgency level. All beneficiaries must be verified by authorized staff before receiving aid.

### Resource Categories

The platform supports five resource types:
- Food
- Shelter
- Medical supplies
- Education materials
- Clothing

### Donation System

Donors can contribute resources by specifying the resource type, quantity, and optional message. Donations are converted to STX based on the cost per unit for each resource category.

### Aid Distribution

Authorized staff can distribute aid to verified beneficiaries. The allocation amount is calculated using multipliers based on:
- Urgency level (priority 4-5 receives 2x multiplier)
- Household size (families over 3 members receive 2x multiplier)

## Constants and Limits

### Donation Parameters
- Minimum donation amount: 1,000,000 microSTX
- Maximum allocation per request: 10,000,000 units

### Validation Limits
- Age range: 1-120 years
- Family size: 1-50 members
- Name length: 1-50 characters
- Location length: 1-100 characters
- Role description: 1-20 characters
- Donation message: Up to 200 characters
- Request amount: 1-1,000,000 units

## Error Codes

- `u1001`: Unauthorized access
- `u1002`: Beneficiary not found
- `u1003`: Beneficiary already registered
- `u1004`: Invalid resource type
- `u1005`: Insufficient resources
- `u1006`: Invalid amount
- `u1007`: Donation failed
- `u1008`: Already verified
- `u1009`: Not verified
- `u1010`: Invalid priority level
- `u1011`: Resource limit exceeded
- `u1012`: Invalid input
- `u1013`: Invalid string length
- `u1014`: Invalid age
- `u1015`: Invalid family size

## Public Functions

### Administrative Functions

**add-staff-member**
```clarity
(add-staff-member (staff-wallet principal) (role-title (string-ascii 20)))
```
Adds a new staff member with authorization privileges. Only callable by contract admin.

**remove-staff-member**
```clarity
(remove-staff-member (staff-wallet principal))
```
Removes staff member authorization. Only callable by contract admin.

**create-resource-category**
```clarity
(create-resource-category (resource-name (string-ascii 9)) (unit-cost uint))
```
Initializes a new resource category with specified unit cost. Only callable by contract admin.

**toggle-pause**
```clarity
(toggle-pause)
```
Pauses or unpauses the platform. Only callable by contract admin.

### Beneficiary Functions

**enroll-beneficiary**
```clarity
(enroll-beneficiary 
  (name (string-ascii 50))
  (age uint)
  (family-size uint)
  (location (string-ascii 100))
  (priority uint))
```
Registers a new beneficiary in the aid program. Priority must be between 1-5.

**approve-beneficiary**
```clarity
(approve-beneficiary (beneficiary-id uint))
```
Marks a beneficiary as verified. Only callable by authorized staff.

### Donation Functions

**contribute-resources**
```clarity
(contribute-resources 
  (resource-type (string-ascii 9))
  (units uint)
  (note (optional (string-ascii 200))))
```
Processes a donation and adds resources to inventory. Transfers STX to contract.

### Distribution Functions

**distribute-aid**
```clarity
(distribute-aid 
  (beneficiary-id uint)
  (resource-type (string-ascii 9))
  (requested-amount uint))
```
Distributes aid resources to a verified beneficiary. Only callable by authorized staff.

**mark-delivered**
```clarity
(mark-delivered (beneficiary-id uint) (resource-type (string-ascii 9)))
```
Updates allocation status to "distributed". Only callable by authorized staff.

## Read-Only Functions

**fetch-profile**
```clarity
(fetch-profile (beneficiary-id uint))
```
Retrieves beneficiary profile information.

**fetch-stock-status**
```clarity
(fetch-stock-status (resource-type (string-ascii 9)))
```
Retrieves current inventory levels for a resource category.

**fetch-allocation**
```clarity
(fetch-allocation (beneficiary-id uint) (resource-type (string-ascii 9)))
```
Retrieves allocation record for a specific beneficiary and resource.

**fetch-donation**
```clarity
(fetch-donation (donation-id uint))
```
Retrieves donation transaction details.

**fetch-stats**
```clarity
(fetch-stats)
```
Returns platform-wide statistics including total donations, beneficiaries, and distributions.

**verify-staff-status**
```clarity
(verify-staff-status (staff-wallet principal))
```
Checks if an address has staff authorization.

**fetch-resource-types**
```clarity
(fetch-resource-types)
```
Returns list of all supported resource categories.

**fetch-pause-status**
```clarity
(fetch-pause-status)
```
Returns current platform pause status.

## Security Features

- Role-based access control for administrative and distribution functions
- Platform pause mechanism for emergency situations
- Comprehensive input validation for all parameters
- Prevention of duplicate registrations
- Verification requirement before aid distribution
- Protection against burn address interactions

## Deployment

The contract administrator is automatically set to the transaction sender at deployment. The admin should:

1. Initialize resource categories using `create-resource-category`
2. Add authorized staff members using `add-staff-member`
3. Configure monitoring for platform statistics

## Usage Workflow

1. Admin deploys contract and initializes resource categories
2. Admin authorizes staff members
3. Beneficiaries register using `enroll-beneficiary`
4. Staff verifies beneficiaries using `approve-beneficiary`
5. Donors contribute resources using `contribute-resources`
6. Staff distributes aid to verified beneficiaries using `distribute-aid`
7. Staff marks allocations as delivered using `mark-delivered`

## Transparency and Accountability

All operations are recorded on the Stacks blockchain, providing:
- Immutable audit trail of all donations
- Transparent tracking of resource allocation
- Verifiable beneficiary registration records
- Complete distribution history