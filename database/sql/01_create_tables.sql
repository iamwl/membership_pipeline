-- E-Commerce Database Schema
-- Database: ecommerce_db

-- ============================================================================
-- Table: members
-- Description: Stores information about registered members
-- ============================================================================
CREATE TABLE IF NOT EXISTS members (
    membership_id VARCHAR(100) PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    mobile VARCHAR(20) NOT NULL,
    date_of_birth DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_members_email ON members(email);
CREATE INDEX idx_members_created_at ON members(created_at);

-- ============================================================================
-- Table: manufacturers
-- Description: Stores manufacturer information
-- ============================================================================
CREATE TABLE IF NOT EXISTS manufacturers (
    manufacturer_id SERIAL PRIMARY KEY,
    manufacturer_name VARCHAR(255) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_manufacturers_name ON manufacturers(manufacturer_name);

-- ============================================================================
-- Table: items
-- Description: Stores items available for sale
-- ============================================================================
CREATE TABLE IF NOT EXISTS items (
    item_id SERIAL PRIMARY KEY,
    item_name VARCHAR(255) NOT NULL,
    manufacturer_id INTEGER NOT NULL REFERENCES manufacturers(manufacturer_id),
    cost DECIMAL(10, 2) NOT NULL CHECK (cost >= 0),
    weight_kg DECIMAL(10, 3) NOT NULL CHECK (weight_kg >= 0),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_item_manufacturer UNIQUE (item_name, manufacturer_id)
);

CREATE INDEX idx_items_name ON items(item_name);
CREATE INDEX idx_items_manufacturer ON items(manufacturer_id);
CREATE INDEX idx_items_cost ON items(cost);
CREATE INDEX idx_items_active ON items(is_active);

-- ============================================================================
-- Table: transactions
-- Description: Stores transaction headers
-- ============================================================================
CREATE TABLE IF NOT EXISTS transactions (
    transaction_id SERIAL PRIMARY KEY,
    membership_id VARCHAR(100) NOT NULL REFERENCES members(membership_id),
    transaction_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(12, 2) NOT NULL CHECK (total_amount >= 0),
    total_weight_kg DECIMAL(12, 3) NOT NULL CHECK (total_weight_kg >= 0),
    total_items INTEGER NOT NULL CHECK (total_items > 0),
    status VARCHAR(20) DEFAULT 'completed' CHECK (status IN ('pending', 'completed', 'cancelled', 'refunded')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_transactions_member ON transactions(membership_id);
CREATE INDEX idx_transactions_date ON transactions(transaction_date);
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE INDEX idx_transactions_amount ON transactions(total_amount);

-- ============================================================================
-- Table: transaction_items
-- Description: Stores individual items within each transaction (line items)
-- ============================================================================
CREATE TABLE IF NOT EXISTS transaction_items (
    transaction_item_id SERIAL PRIMARY KEY,
    transaction_id INTEGER NOT NULL REFERENCES transactions(transaction_id) ON DELETE CASCADE,
    item_id INTEGER NOT NULL REFERENCES items(item_id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price DECIMAL(10, 2) NOT NULL CHECK (unit_price >= 0),
    total_price DECIMAL(12, 2) NOT NULL CHECK (total_price >= 0),
    total_weight_kg DECIMAL(12, 3) NOT NULL CHECK (total_weight_kg >= 0),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_transaction_items_transaction ON transaction_items(transaction_id);
CREATE INDEX idx_transaction_items_item ON transaction_items(item_id);
CREATE INDEX idx_transaction_items_qty ON transaction_items(quantity);

-- ============================================================================
-- Comments for documentation
-- ============================================================================
COMMENT ON TABLE members IS 'Stores member information from successful membership applications';
COMMENT ON TABLE manufacturers IS 'Stores manufacturer information for items';
COMMENT ON TABLE items IS 'Stores items available for purchase on the platform';
COMMENT ON TABLE transactions IS 'Stores transaction header information';
COMMENT ON TABLE transaction_items IS 'Stores line items for each transaction';

COMMENT ON COLUMN members.membership_id IS 'Generated membership ID in format: <last_name>_<hash>';
COMMENT ON COLUMN transactions.total_amount IS 'Total transaction amount in dollars';
COMMENT ON COLUMN transactions.total_weight_kg IS 'Total weight of all items in the transaction';
COMMENT ON COLUMN transaction_items.unit_price IS 'Price per unit at time of purchase (may differ from current item cost)';
COMMENT ON COLUMN transaction_items.total_price IS 'quantity * unit_price';
COMMENT ON COLUMN transaction_items.total_weight_kg IS 'quantity * item_weight_kg';
