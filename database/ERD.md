# Entity-Relationship Diagram (ERD)

## E-Commerce Database Schema

### Diagram

```mermaid
erDiagram
    MEMBERS ||--o{ TRANSACTIONS : places
    TRANSACTIONS ||--|{ TRANSACTION_ITEMS : contains
    ITEMS ||--o{ TRANSACTION_ITEMS : "ordered in"
    MANUFACTURERS ||--|{ ITEMS : manufactures

    MEMBERS {
        varchar membership_id PK "Generated ID: lastname_hash"
        varchar first_name "Member first name"
        varchar last_name "Member last name"
        varchar email UK "Unique email address"
        varchar mobile "Contact number"
        date date_of_birth "Birth date"
        timestamp created_at "Account creation"
        timestamp updated_at "Last update"
    }

    MANUFACTURERS {
        serial manufacturer_id PK "Auto-increment ID"
        varchar manufacturer_name UK "Unique manufacturer name"
        timestamp created_at "Record creation"
    }

    ITEMS {
        serial item_id PK "Auto-increment ID"
        varchar item_name "Product name"
        int manufacturer_id FK "Reference to manufacturer"
        decimal cost "Item price"
        decimal weight_kg "Weight in kilograms"
        boolean is_active "Active status"
        timestamp created_at "Record creation"
        timestamp updated_at "Last update"
    }

    TRANSACTIONS {
        serial transaction_id PK "Auto-increment ID"
        varchar membership_id FK "Reference to member"
        timestamp transaction_date "Purchase timestamp"
        decimal total_amount "Total transaction value"
        decimal total_weight_kg "Total weight"
        int total_items "Number of items"
        varchar status "Transaction status"
        timestamp created_at "Record creation"
        timestamp updated_at "Last update"
    }

    TRANSACTION_ITEMS {
        serial transaction_item_id PK "Auto-increment ID"
        int transaction_id FK "Reference to transaction"
        int item_id FK "Reference to item"
        int quantity "Quantity purchased"
        decimal unit_price "Price per unit"
        decimal total_price "quantity * unit_price"
        decimal total_weight_kg "quantity * weight"
        timestamp created_at "Record creation"
    }
```

## Visual Representation

```
┌─────────────────┐
│    MEMBERS      │
├─────────────────┤
│ membership_id PK│
│ first_name      │
│ last_name       │
│ email (UK)      │
│ mobile          │
│ date_of_birth   │
│ created_at      │
│ updated_at      │
└────────┬────────┘
         │
         │ 1:N (places)
         │
         ▼
┌─────────────────────┐
│   TRANSACTIONS      │
├─────────────────────┤
│ transaction_id PK   │
│ membership_id FK    │◄───────────┐
│ transaction_date    │            │
│ total_amount        │            │
│ total_weight_kg     │            │
│ total_items         │            │
│ status              │            │
│ created_at          │            │
│ updated_at          │            │
└──────────┬──────────┘            │
           │                       │
           │ 1:N (contains)        │
           │                       │
           ▼                       │
┌───────────────────────┐          │
│ TRANSACTION_ITEMS     │          │
├───────────────────────┤          │
│ transaction_item_id PK│          │
│ transaction_id FK     ├──────────┘
│ item_id FK            ├─────────┐
│ quantity              │         │
│ unit_price            │         │
│ total_price           │         │
│ total_weight_kg       │         │
│ created_at            │         │
└───────────────────────┘         │
                                  │
                                  │ N:1 (ordered in)
                                  │
                                  ▼
┌─────────────────┐      ┌─────────────────┐
│ MANUFACTURERS   │      │     ITEMS       │
├─────────────────┤      ├─────────────────┤
│manufacturer_id PK◄─────┤ item_id PK      │
│manufacturer_name│ 1:N  │ item_name       │
│ created_at      │(mfg) │ manufacturer_id │
└─────────────────┘      │ cost            │
                         │ weight_kg       │
                         │ is_active       │
                         │ created_at      │
                         │ updated_at      │
                         └─────────────────┘
```

## Relationships

### 1. MEMBERS → TRANSACTIONS (1:N)
- **Relationship**: One member can place many transactions
- **Foreign Key**: `transactions.membership_id` references `members.membership_id`
- **Business Logic**: A member can make multiple purchases over time

### 2. TRANSACTIONS → TRANSACTION_ITEMS (1:N)
- **Relationship**: One transaction contains many transaction items (line items)
- **Foreign Key**: `transaction_items.transaction_id` references `transactions.transaction_id`
- **Cascade**: ON DELETE CASCADE (if transaction deleted, all line items deleted)
- **Business Logic**: Each purchase order consists of multiple items

### 3. ITEMS → TRANSACTION_ITEMS (1:N)
- **Relationship**: One item can appear in many transaction items
- **Foreign Key**: `transaction_items.item_id` references `items.item_id`
- **Business Logic**: The same product can be purchased multiple times by different customers

### 4. MANUFACTURERS → ITEMS (1:N)
- **Relationship**: One manufacturer produces many items
- **Foreign Key**: `items.manufacturer_id` references `manufacturers.manufacturer_id`
- **Business Logic**: Each product is made by one manufacturer

## Cardinality Summary

```
MEMBERS (1) ──────< TRANSACTIONS (N)
TRANSACTIONS (1) ──────< TRANSACTION_ITEMS (N)
ITEMS (1) ──────< TRANSACTION_ITEMS (N)
MANUFACTURERS (1) ──────< ITEMS (N)
```

## Key Design Decisions

### 1. **Normalization (3NF)**
- Separated manufacturers into their own table to avoid redundancy
- Transaction items split from transactions to allow multiple items per order
- Member information stored once, referenced by transactions

### 2. **Historical Price Tracking**
- `transaction_items.unit_price` stores the price at time of purchase
- `items.cost` stores the current price
- This allows price changes without affecting historical data

### 3. **Denormalization for Performance**
- `transactions.total_amount`, `total_weight_kg`, `total_items` are stored
- These could be calculated from `transaction_items`, but storing them:
  - Improves query performance
  - Preserves transaction totals even if line items are modified
  - Simplifies common analytics queries

### 4. **Cascading Deletes**
- Transaction items cascade delete with transactions
- This maintains referential integrity when orders are removed

### 5. **Indexes**
- Foreign keys indexed for JOIN performance
- Date columns indexed for time-based queries
- Email indexed for login/lookup operations

## Data Integrity Constraints

### Check Constraints
- `cost >= 0`: Items cannot have negative prices
- `weight_kg >= 0`: Items cannot have negative weight
- `total_amount >= 0`: Transactions must be non-negative
- `quantity > 0`: Must purchase at least 1 item
- `status IN (...)`: Transaction status must be valid

### Unique Constraints
- `members.email`: Each email can only be used once
- `manufacturers.manufacturer_name`: Manufacturer names must be unique
- `items(item_name, manufacturer_id)`: Same item name allowed only if different manufacturer

### Foreign Key Constraints
- All relationships enforced with foreign keys
- Referential integrity maintained by PostgreSQL

## Scalability Considerations

### Current Design Supports:
- ✅ Millions of members
- ✅ Billions of transactions (with partitioning)
- ✅ Thousands of items
- ✅ Complex analytics queries

### Future Enhancements:
1. **Partitioning**: Partition `transactions` by date for better performance
2. **Sharding**: Distribute data across multiple databases if needed
3. **Read Replicas**: Add read replicas for analytics workloads
4. **Archival**: Move old transactions to archive tables

## Query Optimization Features

### Indexes Created:
- Primary keys (automatic B-tree indexes)
- Foreign keys (for JOIN operations)
- Email lookup (for authentication)
- Transaction dates (for reporting)
- Item status (for product catalog)

### Materialized Views (Future):
- Pre-computed member spending totals
- Item popularity rankings
- Monthly/yearly sales summaries

---

**Database Version**: PostgreSQL 16  
**Normalization**: Third Normal Form (3NF)  
**Last Updated**: 2026-06-27
