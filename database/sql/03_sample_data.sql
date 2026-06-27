-- ============================================================================
-- Sample Data for E-Commerce Database
-- ============================================================================

-- Insert sample manufacturers
INSERT INTO manufacturers (manufacturer_name) VALUES
('Apple Inc.'),
('Samsung Electronics'),
('Sony Corporation'),
('Nike Inc.'),
('Adidas AG'),
('Microsoft Corporation'),
('Dell Technologies'),
('HP Inc.'),
('Logitech International'),
('Canon Inc.');

-- Insert sample items
INSERT INTO items (item_name, manufacturer_id, cost, weight_kg) VALUES
-- Electronics
('iPhone 14 Pro', 1, 999.00, 0.206),
('MacBook Pro 14"', 1, 1999.00, 1.600),
('AirPods Pro', 1, 249.00, 0.056),
('Galaxy S23 Ultra', 2, 1199.00, 0.234),
('Galaxy Watch 5', 2, 279.00, 0.033),
('PlayStation 5', 3, 499.00, 4.500),
('Sony WH-1000XM5 Headphones', 3, 399.00, 0.250),
('Xbox Series X', 6, 499.00, 4.450),
('Surface Laptop 5', 6, 1299.00, 1.290),
('Dell XPS 13', 7, 1399.00, 1.270),

-- Apparel
('Air Max 270', 4, 150.00, 0.600),
('Air Jordan 1', 4, 170.00, 0.650),
('Nike Pro Training Shirt', 4, 35.00, 0.200),
('Ultraboost 22', 5, 180.00, 0.580),
('Stan Smith Shoes', 5, 85.00, 0.500),
('Adidas Track Jacket', 5, 70.00, 0.350),

-- Accessories
('MX Master 3S Mouse', 9, 99.00, 0.141),
('K380 Keyboard', 9, 39.00, 0.423),
('EOS R6 Camera', 10, 2499.00, 0.680),
('HP LaserJet Pro', 8, 299.00, 7.800);

-- Insert sample members (using data from our successful applications)
INSERT INTO members (membership_id, first_name, last_name, email, mobile, date_of_birth) VALUES
('Doe_53058', 'John', 'Doe', 'john@emailprovider.com', '98765432', '1990-05-15'),
('Johnson_9ffcf', 'Bob', 'Johnson', 'bob@emailprovider.com', '12345678', '1985-03-20'),
('Wilson_42d02', 'Charlie', 'Wilson', 'charlie@emailprovider.net', '98765432', '1995-08-10'),
('Miller_6cc46', 'Frank', 'Miller', 'frank@emailprovider.com', '98765432', '1980-07-18'),
('Anderson_8d7b1', 'Henry', 'Anderson', 'henry@emailprovider.com', '98765432', '2003-12-31'),
('Robinson_4fd0b', 'Jack', 'Robinson', 'jack.robinson@emailprovider.com', '98765432', '1998-09-22'),
('White_4b80b', 'Kate', 'White', 'kate@emailprovider.net', '98765432', '1993-04-14'),
('Harris_45843', 'Leo', 'Harris', 'leo@emailprovider.com', '98765432', '1987-10-29'),
('Smith_a1b2c', 'Alice', 'Smith', 'alice@emailprovider.com', '87654321', '1992-01-15'),
('Brown_d3e4f', 'David', 'Brown', 'david@emailprovider.net', '76543210', '1988-11-30');

-- Insert sample transactions
-- Transaction 1: John Doe - High value electronics
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Doe_53058', '2024-01-15 10:30:00', 2997.00, 1.806, 3, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(1, 1, 1, 999.00, 999.00, 0.206),   -- iPhone 14 Pro
(1, 2, 1, 1999.00, 1999.00, 1.600),  -- MacBook Pro
(1, 3, 1, 249.00, 249.00, 0.056);    -- AirPods Pro

-- Transaction 2: Bob Johnson - Gaming
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Johnson_9ffcf', '2024-01-20 14:15:00', 1097.00, 4.750, 2, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(2, 6, 1, 499.00, 499.00, 4.500),   -- PlayStation 5
(2, 7, 1, 399.00, 399.00, 0.250);    -- Sony Headphones

-- Transaction 3: Charlie Wilson - Sports wear
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Wilson_42d02', '2024-02-01 09:20:00', 405.00, 1.450, 3, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(3, 11, 1, 150.00, 150.00, 0.600),  -- Air Max 270
(3, 12, 1, 170.00, 170.00, 0.650),  -- Air Jordan 1
(3, 14, 1, 180.00, 180.00, 0.580);  -- Ultraboost 22

-- Transaction 4: John Doe - Second purchase
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Doe_53058', '2024-02-10 16:45:00', 138.00, 0.564, 2, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(4, 17, 1, 99.00, 99.00, 0.141),    -- Logitech Mouse
(4, 18, 1, 39.00, 39.00, 0.423);     -- Logitech Keyboard

-- Transaction 5: Frank Miller - Camera equipment
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Miller_6cc46', '2024-02-15 11:00:00', 2499.00, 0.680, 1, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(5, 19, 1, 2499.00, 2499.00, 0.680); -- Canon Camera

-- Transaction 6: Kate White - Multiple small items
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('White_4b80b', '2024-02-20 13:30:00', 394.00, 0.956, 4, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(6, 13, 2, 35.00, 70.00, 0.400),    -- Nike Training Shirt x2
(6, 16, 1, 70.00, 70.00, 0.350),    -- Adidas Jacket
(6, 17, 1, 99.00, 99.00, 0.141),    -- Logitech Mouse
(6, 18, 1, 39.00, 39.00, 0.423);    -- Logitech Keyboard

-- Transaction 7: Leo Harris - Electronics
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Harris_45843', '2024-03-01 10:15:00', 1698.00, 0.490, 3, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(7, 1, 1, 999.00, 999.00, 0.206),   -- iPhone 14 Pro
(7, 3, 2, 249.00, 498.00, 0.112),   -- AirPods Pro x2
(7, 5, 1, 279.00, 279.00, 0.033);   -- Galaxy Watch

-- Transaction 8: Alice Smith - Footwear
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Smith_a1b2c', '2024-03-05 15:00:00', 415.00, 1.750, 3, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(8, 11, 1, 150.00, 150.00, 0.600),  -- Air Max 270
(8, 14, 1, 180.00, 180.00, 0.580),  -- Ultraboost 22
(8, 15, 1, 85.00, 85.00, 0.500);    -- Stan Smith

-- Transaction 9: John Doe - Third purchase (VIP customer)
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Doe_53058', '2024-03-10 12:00:00', 1698.00, 4.950, 2, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(9, 4, 1, 1199.00, 1199.00, 0.234), -- Galaxy S23 Ultra
(9, 8, 1, 499.00, 499.00, 4.450);   -- Xbox Series X

-- Transaction 10: David Brown - Office equipment
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Brown_d3e4f', '2024-03-15 09:30:00', 437.00, 8.364, 2, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(10, 17, 1, 99.00, 99.00, 0.141),   -- Logitech Mouse
(10, 20, 1, 299.00, 299.00, 7.800); -- HP Printer

-- Additional transactions to demonstrate patterns
-- Transaction 11: Bob Johnson - Second purchase
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Johnson_9ffcf', '2024-03-18 14:00:00', 998.00, 0.206, 1, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(11, 1, 1, 999.00, 999.00, 0.206);  -- iPhone 14 Pro (popular item)

-- Transaction 12: Henry Anderson - Electronics bundle
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Anderson_8d7b1', '2024-03-20 11:30:00', 1546.00, 0.453, 4, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(12, 1, 1, 999.00, 999.00, 0.206),  -- iPhone 14 Pro
(12, 3, 1, 249.00, 249.00, 0.056),  -- AirPods Pro
(12, 5, 1, 279.00, 279.00, 0.033),  -- Galaxy Watch
(12, 17, 1, 99.00, 99.00, 0.141);   -- Logitech Mouse

-- Transaction 13: Jack Robinson - Sports equipment
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Robinson_4fd0b', '2024-03-22 10:00:00', 490.00, 1.650, 4, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(13, 13, 2, 35.00, 70.00, 0.400),   -- Nike Training Shirt x2
(13, 14, 1, 180.00, 180.00, 0.580), -- Ultraboost 22
(13, 15, 1, 85.00, 85.00, 0.500),   -- Stan Smith
(13, 16, 1, 70.00, 70.00, 0.350);   -- Adidas Jacket

-- Transaction 14: Charlie Wilson - Second purchase
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('Wilson_42d02', '2024-03-25 16:00:00', 548.00, 0.397, 3, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(14, 3, 1, 249.00, 249.00, 0.056),  -- AirPods Pro (popular)
(14, 17, 1, 99.00, 99.00, 0.141),   -- Logitech Mouse (popular)
(14, 5, 1, 279.00, 279.00, 0.033);  -- Galaxy Watch

-- Transaction 15: Kate White - Second purchase
INSERT INTO transactions (membership_id, transaction_date, total_amount, total_weight_kg, total_items, status)
VALUES ('White_4b80b', '2024-03-28 13:00:00', 335.00, 1.180, 2, 'completed');

INSERT INTO transaction_items (transaction_id, item_id, quantity, unit_price, total_price, total_weight_kg)
VALUES
(15, 11, 1, 150.00, 150.00, 0.600), -- Air Max 270
(15, 14, 1, 180.00, 180.00, 0.580); -- Ultraboost 22
